-- The Hub Coworking
-- Q1 fixture (2.5)
--
-- Both real rooms have February bookings, so this adds a room nobody booked
-- and runs Q1 against it.
-- Expected: "Room C (test fixture)" with 0 booked hours and 0.00 utilization.
--
-- Open this file in a SQL client and run it as one script, or from the project root:
--   psql -h localhost -U postgres -d thehub -f src/test/sql/q1_unbooked_room.sql
--
-- The script ends with ROLLBACK, so the room is not kept.

BEGIN;

INSERT INTO resource (name, resource_type)
VALUES ('Room C (test fixture)', 'ROOM');


-- Copy of Q1 from 04_queries.sql. Keep the two in step.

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

ROLLBACK;
