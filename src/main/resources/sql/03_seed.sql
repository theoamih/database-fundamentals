-- The Hub Coworking
-- Initial Data Population

-- BEGIN and COMMIT let this file run on its own in psql.
-- DatabaseInitializer runs it last inside its own transaction: there BEGIN only
-- raises a warning, and COMMIT commits the whole initialization. Keep it last.

BEGIN;


-- 1. Companies
-- Freelance is not treated as a company.

INSERT INTO company (name)
VALUES
    ('Volta Labs'),
    ('Owusu & Co'),
    ('Armah Digital'),
    ('Sahel Foods'),
    ('Bello Logistics');


-- 2. Resources

INSERT INTO resource (name, resource_type)
VALUES
    ('Room A', 'ROOM'),
    ('Room B', 'ROOM'),
    ('Desk 1', 'DESK'),
    ('Desk 2', 'DESK'),
    ('Desk 3', 'DESK');


-- 3. Membership Plans

INSERT INTO membership_plan (name, membership_type)
VALUES
    ('FLEX', 'PHYSICAL'),
    ('RESIDENT', 'PHYSICAL'),
    ('STUDIO', 'PHYSICAL');


-- 4. Members
-- Linda's two email variants are treated as one member.
-- Efua's unknown name and company remain NULL.

INSERT INTO member (name, email, company_id, notes)
SELECT
    data.name,
    data.email,
    company.company_id,
    data.notes
FROM (
    VALUES
        (
            'Bright Asare',
            'bright@voltalabs.com',
            'Volta Labs',
            NULL
        ),
        (
            'Kojo Anane',
            'kojo.anane@example.com',
            NULL,
            'Brings a dog on Fridays (approved)'
        ),
        (
            'Linda Owusu',
            'linda@owusuco.com',
            'Owusu & Co',
            'Invoice to the company, attention accounts'
        ),
        (
            'Naa Dedei',
            'naa.dedei@example.com',
            NULL,
            'Prefers the window desk'
        ),
        (
            'Nii Armah',
            'nii@armahdigital.com',
            'Armah Digital',
            'Needs a quiet room for client calls'
        ),
        (
            'Zainab Musah',
            'zainab@sahelfoods.com',
            'Sahel Foods',
            NULL
        ),
        (
            'Tunde Bello',
            'tunde@bellologistics.com',
            'Bello Logistics',
            'Team of four, books Room B weekly'
        ),
        (
            NULL,
            'efua@greenghana.org',
            NULL,
            NULL
        )
) AS data (name, email, company_name, notes)
LEFT JOIN company
    ON company.name = data.company_name;


-- 5. Plan Terms
-- Original effective dates, actors and recording times
-- are unavailable.

ALTER TABLE plan_terms
    DISABLE TRIGGER trg_plan_terms_record_change;

INSERT INTO plan_terms (
    plan_id,
    monthly_fee_ghs,
    included_room_hours,
    extra_room_hour_fee_ghs,
    valid_from,
    start_source
)
SELECT
    membership_plan.plan_id,
    data.monthly_fee_ghs,
    data.included_room_hours,
    data.extra_room_hour_fee_ghs,
    DATE '2025-01-01',
    'ESTIMATED'
FROM (
    VALUES
        ('FLEX', 300, 4, 60),
        ('RESIDENT', 900, 10, 50),
        ('STUDIO', 2000, 30, 40)
) AS data (
    plan_name,
    monthly_fee_ghs,
    included_room_hours,
    extra_room_hour_fee_ghs
)
JOIN membership_plan
    ON membership_plan.name = data.plan_name;

ALTER TABLE plan_terms
    ENABLE TRIGGER trg_plan_terms_record_change;


-- 6. Membership History
-- Unknown initial starting dates are estimated.
-- Recorded transitions retain their actual change dates.

INSERT INTO membership (
    member_id,
    plan_id,
    valid_from,
    valid_to,
    start_source,
    plan_source,
    recorded_by
)
SELECT
    member.member_id,
    membership_plan.plan_id,
    CAST(data.valid_from AS DATE),
    CAST(data.valid_to AS DATE),
    data.start_source,
    data.plan_source,
    data.recorded_by
FROM (
    VALUES
        (
            'bright@voltalabs.com',
            'RESIDENT',
            '2025-01-01',
            '2025-01-15',
            'ESTIMATED',
            'RECORDED',
            NULL
        ),
        (
            'bright@voltalabs.com',
            'STUDIO',
            '2025-01-15',
            NULL,
            'RECORDED',
            'RECORDED',
            'Manager'
        ),
        (
            'zainab@sahelfoods.com',
            'RESIDENT',
            '2025-01-01',
            '2025-02-01',
            'ESTIMATED',
            'RECORDED',
            NULL
        ),
        (
            'zainab@sahelfoods.com',
            'FLEX',
            '2025-02-01',
            NULL,
            'RECORDED',
            'RECORDED',
            'Manager'
        ),
        (
            'nii@armahdigital.com',
            'RESIDENT',
            '2025-01-01',
            NULL,
            'ESTIMATED',
            'INFERRED',
            NULL
        ),
        (
            'linda@owusuco.com',
            'RESIDENT',
            '2025-01-01',
            NULL,
            'ESTIMATED',
            'INFERRED',
            NULL
        ),
        (
            'kojo.anane@example.com',
            'FLEX',
            '2025-01-01',
            NULL,
            'ESTIMATED',
            'INFERRED',
            NULL
        ),
        (
            'naa.dedei@example.com',
            'FLEX',
            '2025-01-01',
            NULL,
            'ESTIMATED',
            'INFERRED',
            NULL
        ),
        (
            'tunde@bellologistics.com',
            'RESIDENT',
            '2025-01-01',
            NULL,
            'ESTIMATED',
            'INFERRED',
            NULL
        ),
        (
            'efua@greenghana.org',
            'STUDIO',
            '2025-01-01',
            NULL,
            'ESTIMATED',
            'INFERRED',
            NULL
        )
) AS data (
    email,
    plan_name,
    valid_from,
    valid_to,
    start_source,
    plan_source,
    recorded_by
)
JOIN member
    ON member.email = data.email
JOIN membership_plan
    ON membership_plan.name = data.plan_name;


-- 7. Bookings
-- Preserve original booking IDs.
-- Booking 45 is excluded because it conflicts with booking 44.
-- Booking 46 belongs to the existing Linda Owusu record.
-- Audit records represent import events, not original creation events.

SET LOCAL thehub.actor = 'legacy import';

INSERT INTO booking (
    booking_id,
    member_id,
    resource_id,
    hour_starting
)
SELECT
    data.booking_id,
    member.member_id,
    resource.resource_id,
    CAST(data.hour_starting AS TIMESTAMP)
FROM (
    VALUES
        (1, 'bright@voltalabs.com', 'Room B', '2025-02-03 09:00'),
        (2, 'bright@voltalabs.com', 'Room B', '2025-02-03 13:00'),
        (3, 'kojo.anane@example.com', 'Desk 1', '2025-02-04 13:00'),
        (4, 'bright@voltalabs.com', 'Room B', '2025-02-04 14:00'),
        (5, 'linda@owusuco.com', 'Room B', '2025-02-04 15:00'),
        (6, 'linda@owusuco.com', 'Desk 1', '2025-02-05 12:00'),
        (7, 'naa.dedei@example.com', 'Room A', '2025-02-05 16:00'),
        (8, 'naa.dedei@example.com', 'Desk 1', '2025-02-06 14:00'),
        (9, 'kojo.anane@example.com', 'Desk 1', '2025-02-06 15:00'),
        (10, 'naa.dedei@example.com', 'Room A', '2025-02-07 11:00'),
        (11, 'naa.dedei@example.com', 'Desk 1', '2025-02-07 16:00'),
        (12, 'kojo.anane@example.com', 'Desk 3', '2025-02-10 10:00'),
        (13, 'linda@owusuco.com', 'Room A', '2025-02-10 12:00'),
        (14, 'nii@armahdigital.com', 'Desk 3', '2025-02-10 13:00'),
        (15, 'naa.dedei@example.com', 'Desk 1', '2025-02-10 14:00'),
        (16, 'naa.dedei@example.com', 'Room B', '2025-02-10 15:00'),
        (17, 'zainab@sahelfoods.com', 'Desk 1', '2025-02-10 16:00'),
        (18, 'zainab@sahelfoods.com', 'Desk 2', '2025-02-11 09:00'),
        (19, 'zainab@sahelfoods.com', 'Room B', '2025-02-11 12:00'),
        (20, 'linda@owusuco.com', 'Room A', '2025-02-11 14:00'),
        (21, 'zainab@sahelfoods.com', 'Desk 1', '2025-02-11 16:00'),
        (22, 'zainab@sahelfoods.com', 'Desk 1', '2025-02-12 14:00'),
        (23, 'nii@armahdigital.com', 'Desk 1', '2025-02-12 15:00'),
        (24, 'linda@owusuco.com', 'Room B', '2025-02-13 11:00'),
        (25, 'naa.dedei@example.com', 'Room B', '2025-02-14 09:00'),
        (26, 'nii@armahdigital.com', 'Desk 1', '2025-02-14 12:00'),
        (27, 'kojo.anane@example.com', 'Room B', '2025-02-14 13:00'),
        (28, 'bright@voltalabs.com', 'Desk 2', '2025-02-17 14:00'),
        (29, 'kojo.anane@example.com', 'Room B', '2025-02-19 11:00'),
        (30, 'zainab@sahelfoods.com', 'Desk 3', '2025-02-19 15:00'),
        (31, 'naa.dedei@example.com', 'Desk 2', '2025-02-20 11:00'),
        (32, 'naa.dedei@example.com', 'Desk 3', '2025-02-20 12:00'),
        (33, 'nii@armahdigital.com', 'Room B', '2025-02-20 14:00'),
        (34, 'nii@armahdigital.com', 'Desk 3', '2025-02-21 11:00'),
        (35, 'nii@armahdigital.com', 'Room B', '2025-02-21 13:00'),
        (36, 'nii@armahdigital.com', 'Desk 2', '2025-02-21 16:00'),
        (37, 'naa.dedei@example.com', 'Desk 2', '2025-02-24 09:00'),
        (38, 'nii@armahdigital.com', 'Desk 2', '2025-02-24 15:00'),
        (39, 'linda@owusuco.com', 'Room A', '2025-02-26 13:00'),
        (40, 'bright@voltalabs.com', 'Room B', '2025-02-26 16:00'),
        (41, 'bright@voltalabs.com', 'Desk 3', '2025-02-27 11:00'),
        (42, 'naa.dedei@example.com', 'Desk 1', '2025-02-27 15:00'),
        (43, 'tunde@bellologistics.com', 'Room B', '2025-02-05 10:00'),
        (44, 'nii@armahdigital.com', 'Room A', '2025-02-20 11:00'),
        (46, 'linda@owusuco.com', 'Desk 2', '2025-02-26 09:00')
) AS data (booking_id, email, resource_name, hour_starting)
JOIN member
    ON member.email = data.email
JOIN resource
    ON resource.name = data.resource_name;


-- 8. Invoices
-- Preserve original amounts and statuses.
-- Actual issue dates are unknown.
-- Resolve applicable terms on the first day of the billing month.
-- Link the terms only when the applicable fee matches the invoice amount.

INSERT INTO invoice (
    invoice_no,
    member_id,
    terms_id,
    billing_month,
    amount_ghs,
    status,
    terms_source
)
SELECT
    data.invoice_no,
    member.member_id,
    matched.terms_id,
    data.billing_month,
    data.amount_ghs,
    data.status,
    CASE
        WHEN matched.terms_id IS NULL THEN 'UNKNOWN'
        ELSE 'INFERRED'
    END
FROM (
    VALUES
        ('INV-001', 'nii@armahdigital.com',     DATE '2025-01-01',  900, 'PAID'),
        ('INV-002', 'nii@armahdigital.com',     DATE '2025-02-01',  900, 'ISSUED'),

        ('INV-003', 'zainab@sahelfoods.com',    DATE '2025-01-01',  900, 'PAID'),
        ('INV-004', 'zainab@sahelfoods.com',    DATE '2025-02-01',  300, 'ISSUED'),

        ('INV-005', 'kojo.anane@example.com',   DATE '2025-01-01',  300, 'PAID'),
        ('INV-006', 'kojo.anane@example.com',   DATE '2025-02-01',  300, 'ISSUED'),

        ('INV-007', 'linda@owusuco.com',        DATE '2025-01-01',  900, 'PAID'),
        ('INV-008', 'linda@owusuco.com',        DATE '2025-02-01',  900, 'ISSUED'),

        ('INV-009', 'bright@voltalabs.com',     DATE '2025-01-01', 2000, 'PAID'),
        ('INV-010', 'bright@voltalabs.com',     DATE '2025-02-01', 2000, 'ISSUED'),

        ('INV-011', 'naa.dedei@example.com',    DATE '2025-01-01',  300, 'PAID'),
        ('INV-012', 'naa.dedei@example.com',    DATE '2025-02-01',  300, 'ISSUED'),

        ('INV-013', 'tunde@bellologistics.com', DATE '2025-01-01',  900, 'PAID'),
        ('INV-014', 'tunde@bellologistics.com', DATE '2025-02-01',  900, 'ISSUED'),

        ('INV-015', 'efua@greenghana.org',      DATE '2025-01-01', 2000, 'PAID'),
        ('INV-016', 'efua@greenghana.org',      DATE '2025-02-01', 2000, 'ISSUED')
) AS data (
    invoice_no,
    email,
    billing_month,
    amount_ghs,
    status
)
JOIN member
    ON member.email = data.email
LEFT JOIN LATERAL (
    SELECT
        plan_terms.terms_id,
        plan_terms.monthly_fee_ghs
    FROM membership
    JOIN plan_terms
        ON plan_terms.plan_id = membership.plan_id
    WHERE membership.member_id = member.member_id
        AND membership.valid_from <= data.billing_month
        AND (
            membership.valid_to IS NULL
            OR data.billing_month < membership.valid_to
        )
        AND plan_terms.valid_from <= data.billing_month
    ORDER BY plan_terms.valid_from DESC
    LIMIT 1
) AS matched
    ON matched.monthly_fee_ghs = data.amount_ghs;


-- 9. Synchronize the booking identity sequence.
-- The next automatically generated booking ID will be 47.

SELECT SETVAL(
    PG_GET_SERIAL_SEQUENCE('booking', 'booking_id'),
    (SELECT MAX(booking_id) FROM booking)
);

COMMIT;
