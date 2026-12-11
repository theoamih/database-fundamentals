-- The Hub Coworking
-- Constraint and permission tests (2.6, 2.7, 2.10, 2.14, 2.16)
--
-- Run after DatabaseInitializer, as the database owner, from the project root:
--   psql -h localhost -U postgres -d thehub -f src/test/sql/constraint_tests.sql
--
-- Each test prints PASS or stops the script with an error.
-- The script ends with ROLLBACK, so nothing is kept.

\set ON_ERROR_STOP on

BEGIN;

SET LOCAL thehub.actor = 'constraint tests';


-- 1. Booking 45 is refused: Room A at 2025-02-20 11:00 already belongs to booking 44.

DO $$
BEGIN
    INSERT INTO booking (member_id, resource_id, hour_starting)
    SELECT member.member_id, resource.resource_id, TIMESTAMP '2025-02-20 11:00'
    FROM member, resource
    WHERE member.email = 'zainab@sahelfoods.com'
        AND resource.name = 'Room A';

    ASSERT FALSE, 'booking 45 was accepted';
EXCEPTION
    WHEN unique_violation THEN
        RAISE NOTICE 'PASS 1 double booking refused: %', SQLERRM;
END;
$$;


-- 2. Moving an existing booking onto a taken hour is refused as well.

DO $$
BEGIN
    UPDATE booking
    SET resource_id = (SELECT resource_id FROM resource WHERE name = 'Room A'),
        hour_starting = TIMESTAMP '2025-02-20 11:00'
    WHERE booking_id = 7;

    ASSERT FALSE, 'booking 7 was moved onto a taken hour';
EXCEPTION
    WHEN unique_violation THEN
        RAISE NOTICE 'PASS 2 double booking by update refused';
END;
$$;


-- 3. Bookings must start on a whole hour (2.7).

DO $$
BEGIN
    INSERT INTO booking (member_id, resource_id, hour_starting)
    SELECT member.member_id, resource.resource_id, TIMESTAMP '2025-03-03 09:30'
    FROM member, resource
    WHERE member.email = 'zainab@sahelfoods.com'
        AND resource.name = 'Room A';

    ASSERT FALSE, 'booking at 09:30 was accepted';
EXCEPTION
    WHEN check_violation THEN
        RAISE NOTICE 'PASS 3 non-whole-hour booking refused';
END;
$$;


-- 4. A member cannot hold two plans at once (2.10).
-- Bright has been on STUDIO since 2025-01-15 with no end date.

DO $$
BEGIN
    INSERT INTO membership (member_id, plan_id, valid_from, start_source, plan_source)
    SELECT member.member_id, membership_plan.plan_id, DATE '2025-02-01', 'RECORDED', 'RECORDED'
    FROM member, membership_plan
    WHERE member.email = 'bright@voltalabs.com'
        AND membership_plan.name = 'FLEX';

    ASSERT FALSE, 'overlapping membership was accepted';
EXCEPTION
    WHEN exclusion_violation THEN
        RAISE NOTICE 'PASS 4 overlapping membership refused';
END;
$$;


-- 5. Emails are stored in lowercase (2.2).

DO $$
BEGIN
    INSERT INTO member (email) VALUES ('LINDA@owusuco.com');

    ASSERT FALSE, 'uppercase email was accepted';
EXCEPTION
    WHEN check_violation THEN
        RAISE NOTICE 'PASS 5 uppercase email refused';
END;
$$;


-- 6. An UNKNOWN invoice cannot point at plan terms (2.15).

DO $$
BEGIN
    UPDATE invoice
    SET terms_id = (SELECT MIN(terms_id) FROM plan_terms)
    WHERE invoice_no = 'INV-009';

    ASSERT FALSE, 'INV-009 was linked to terms while UNKNOWN';
EXCEPTION
    WHEN check_violation THEN
        RAISE NOTICE 'PASS 6 UNKNOWN invoice with terms refused';
END;
$$;


-- 7. Plan terms are append-only (2.14).

DO $$
BEGIN
    UPDATE plan_terms SET monthly_fee_ghs = 0;

    ASSERT FALSE, 'plan_terms was updated';
EXCEPTION
    WHEN raise_exception THEN
        RAISE NOTICE 'PASS 7 %', SQLERRM;
END;
$$;


-- 8. A booking change without an actor is refused (2.16).

DO $$
BEGIN
    PERFORM SET_CONFIG('thehub.actor', '', TRUE);

    DELETE FROM booking WHERE booking_id = 1;

    ASSERT FALSE, 'booking deleted without an actor';
EXCEPTION
    WHEN raise_exception THEN
        RAISE NOTICE 'PASS 8 %', SQLERRM;
END;
$$;


-- 9. A new price version records who added it and when (2.14).

DO $$
DECLARE
    added plan_terms;
BEGIN
    INSERT INTO plan_terms (
        plan_id, monthly_fee_ghs, included_room_hours, extra_room_hour_fee_ghs,
        valid_from, start_source, recorded_by
    )
    SELECT plan_id, 350, 4, 60, DATE '2025-04-01', 'RECORDED', 'someone else'
    FROM membership_plan
    WHERE name = 'FLEX'
    RETURNING * INTO added;

    ASSERT added.recorded_by = 'constraint tests', 'recorded_by was not taken from the actor';
    ASSERT added.recorded_at IS NOT NULL, 'recorded_at was not set';

    RAISE NOTICE 'PASS 9 price change recorded by %', added.recorded_by;
END;
$$;


-- 10 to 13 run as the application role (05_roles.sql).

SET LOCAL ROLE hub_app;


-- 10. hub_app can book, and the trigger writes the audit row for it.

DO $$
DECLARE
    new_id BIGINT;
BEGIN
    INSERT INTO booking (member_id, resource_id, hour_starting)
    SELECT member.member_id, resource.resource_id, TIMESTAMP '2025-03-03 10:00'
    FROM member, resource
    WHERE member.email = 'zainab@sahelfoods.com'
        AND resource.name = 'Room A'
    RETURNING booking_id INTO new_id;

    ASSERT EXISTS (
        SELECT 1
        FROM booking_audit
        WHERE booking_id = new_id
            AND operation = 'INSERT'
            AND changed_by = 'constraint tests'
    ), 'no audit row for the new booking';

    RAISE NOTICE 'PASS 10 booking % audited', new_id;
END;
$$;


-- 11. hub_app cannot write audit rows itself.

DO $$
BEGIN
    INSERT INTO booking_audit (booking_id, operation, new_values, changed_by)
    VALUES (999, 'INSERT', '{}', 'forged');

    ASSERT FALSE, 'hub_app inserted an audit row';
EXCEPTION
    WHEN insufficient_privilege THEN
        RAISE NOTICE 'PASS 11 direct audit insert refused';
END;
$$;


-- 12. hub_app cannot truncate the audit table.

DO $$
BEGIN
    TRUNCATE booking_audit;

    ASSERT FALSE, 'hub_app truncated booking_audit';
EXCEPTION
    WHEN insufficient_privilege THEN
        RAISE NOTICE 'PASS 12 truncate refused';
END;
$$;


-- 13. hub_app cannot disable the audit trigger.

DO $$
BEGIN
    ALTER TABLE booking DISABLE TRIGGER trg_booking_audit;

    ASSERT FALSE, 'hub_app disabled the audit trigger';
EXCEPTION
    WHEN insufficient_privilege THEN
        RAISE NOTICE 'PASS 13 disabling the trigger refused';
END;
$$;


RESET ROLE;

ROLLBACK;
