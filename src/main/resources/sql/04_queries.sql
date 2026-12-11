-- The Hub Coworking
-- SQL answers to BUSINESS_QUESTIONS.md
-- Reporting date: 2025-02-28


-- Q1: Calculate February room utilization, including rooms
-- without bookings, during weekdays from 09:00 to 17:00.

WITH availability AS (
    SELECT COUNT(*) * 8 AS available_hours

    FROM GENERATE_SERIES(
        TIMESTAMP '2025-02-01',
        TIMESTAMP '2025-02-28',
        INTERVAL '1 day'
    ) AS days(day)

    WHERE EXTRACT(ISODOW FROM day) BETWEEN 1 AND 5
)

SELECT
    resource.name AS room,
    COUNT(booking.booking_id) AS booked_hours,
    availability.available_hours,

    ROUND(
        COUNT(booking.booking_id) * 100.0
        / availability.available_hours,
        2
    ) AS utilization_percentage

FROM resource

CROSS JOIN availability

LEFT JOIN booking
    ON booking.resource_id = resource.resource_id
    AND booking.hour_starting >= DATE '2025-02-01'
    AND booking.hour_starting < DATE '2025-03-01'
    AND EXTRACT(ISODOW FROM booking.hour_starting) BETWEEN 1 AND 5
    AND EXTRACT(HOUR FROM booking.hour_starting) BETWEEN 9 AND 16

WHERE resource.resource_type = 'ROOM'

GROUP BY
    resource.resource_id,
    resource.name,
    availability.available_hours

ORDER BY resource.name;



-- Q2: Calculate January and February invoiced revenue
-- for every member, including members without invoices.

SELECT
    COALESCE(member.name, '(name unknown)') AS member,
    member.email,

    COALESCE(
        SUM(invoice.amount_ghs)
            FILTER (WHERE invoice.billing_month = DATE '2025-01-01'),
        0
    ) AS january_revenue_ghs,

    COALESCE(
        SUM(invoice.amount_ghs)
            FILTER (WHERE invoice.billing_month = DATE '2025-02-01'),
        0
    ) AS february_revenue_ghs,

    COALESCE(
        SUM(invoice.amount_ghs),
        0
    ) AS total_revenue_ghs

FROM member

LEFT JOIN invoice
    ON invoice.member_id = member.member_id
    AND invoice.billing_month IN (
        DATE '2025-01-01',
        DATE '2025-02-01'
    )

GROUP BY
    member.member_id,
    member.name,
    member.email

ORDER BY
    total_revenue_ghs DESC,
    member.email;



-- Q3: Identify members who booked strictly fewer room hours
-- in February than their applicable plan includes.
-- Use terms effective on 28 February 2025 (section 2.20).
-- Members with unresolved terms are marked as UNDETERMINED.

WITH room_usage AS (
    SELECT
        booking.member_id,
        COUNT(*) AS booked_hours

    FROM booking

    JOIN resource
        ON resource.resource_id = booking.resource_id

    WHERE resource.resource_type = 'ROOM'
        AND booking.hour_starting >= DATE '2025-02-01'
        AND booking.hour_starting < DATE '2025-03-01'

    GROUP BY booking.member_id
)

SELECT
    COALESCE(member.name, '(name unknown)') AS member,
    member.email,
    membership_plan.name AS plan,
    membership.plan_source,

    COALESCE(room_usage.booked_hours, 0) AS booked_hours,

    terms.included_room_hours,

    terms.included_room_hours
        - COALESCE(room_usage.booked_hours, 0) AS unused_hours,

    CASE
        WHEN terms.terms_id IS NULL THEN 'UNDETERMINED'
        ELSE 'UNDERUTILIZED'
    END AS usage_status

FROM member

LEFT JOIN room_usage
    ON room_usage.member_id = member.member_id

LEFT JOIN membership
    ON membership.member_id = member.member_id
    AND membership.valid_from <= DATE '2025-02-28'
    AND (
        membership.valid_to IS NULL
        OR membership.valid_to > DATE '2025-02-28'
    )

LEFT JOIN membership_plan
    ON membership_plan.plan_id = membership.plan_id

LEFT JOIN LATERAL (
    SELECT
        plan_terms.terms_id,
        plan_terms.included_room_hours

    FROM plan_terms

    WHERE plan_terms.plan_id = membership.plan_id
        AND plan_terms.valid_from <= DATE '2025-02-28'

    ORDER BY plan_terms.valid_from DESC

    LIMIT 1

) AS terms ON TRUE

WHERE terms.terms_id IS NULL
    OR COALESCE(room_usage.booked_hours, 0) < terms.included_room_hours

ORDER BY
    unused_hours DESC NULLS LAST,
    member.email;



-- Q4: Reconstruct Zainab Musah's January invoice and explain
-- the difference between her January and February invoices.
-- Compare preserved invoice terms with membership history.
-- The actual invoice issue dates remain unknown.

SELECT
    invoice.invoice_no,
    invoice.billing_month,
    invoice.issued_on,
    invoice.amount_ghs,
    invoice.status,

    invoiced_plan.name AS invoiced_plan,
    plan_terms.monthly_fee_ghs,
    invoice.terms_source,

    history_plan.name AS plan_on_first_of_month,
    membership.valid_from AS plan_since,
    membership.start_source,
    membership.plan_source,
    membership.recorded_by,

    invoice.amount_ghs - LAG(invoice.amount_ghs) OVER (
        ORDER BY
            invoice.billing_month,
            invoice.invoice_no
    ) AS change_from_previous_ghs

FROM invoice

JOIN member
    ON member.member_id = invoice.member_id

LEFT JOIN plan_terms
    ON plan_terms.terms_id = invoice.terms_id

LEFT JOIN membership_plan AS invoiced_plan
    ON invoiced_plan.plan_id = plan_terms.plan_id

LEFT JOIN membership
    ON membership.member_id = invoice.member_id
    AND membership.valid_from <= invoice.billing_month
    AND (
        membership.valid_to IS NULL
        OR invoice.billing_month < membership.valid_to
    )

LEFT JOIN membership_plan AS history_plan
    ON history_plan.plan_id = membership.plan_id

WHERE member.email = 'zainab@sahelfoods.com'
    AND invoice.billing_month IN (
        DATE '2025-01-01',
        DATE '2025-02-01'
    )

ORDER BY
    invoice.billing_month,
    invoice.invoice_no;



-- Q5: Retrieve a member's historical membership plan on a given date.
-- Example: Bright Asare on 10 January 2025.
-- Membership start dates are inclusive and end dates are exclusive.

SELECT
    COALESCE(member.name, '(name unknown)') AS member,
    member.email,
    membership_plan.name AS plan,

    membership.valid_from,
    membership.valid_to,
    membership.start_source,
    membership.plan_source

FROM member

JOIN membership
    ON membership.member_id = member.member_id

JOIN membership_plan
    ON membership_plan.plan_id = membership.plan_id

WHERE member.email = 'bright@voltalabs.com'
    AND membership.valid_from <= DATE '2025-01-10'
    AND (
        membership.valid_to IS NULL
        OR membership.valid_to > DATE '2025-01-10'
    );



-- Improvement: list the rooms still free at a given hour, so staff
-- can offer an alternative instead of attempting a booking that will be refused.
-- Example: 2025-02-20 11:00, when Room A is taken by booking 44.
-- BookingRepository.findAvailableRooms runs the same query with the hour as a parameter.

SELECT resource.name

FROM resource

WHERE resource.resource_type = 'ROOM'

    AND NOT EXISTS (
        SELECT 1

        FROM booking

        WHERE booking.resource_id = resource.resource_id
            AND booking.hour_starting = TIMESTAMP '2025-02-20 11:00'
    )

ORDER BY resource.name;
