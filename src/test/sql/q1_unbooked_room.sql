-- The Hub Coworking
-- Q1 fixture (2.5)
--
-- Both real rooms have February bookings, so this adds a room nobody booked
-- and runs the real queries against it.
-- Expected in Q1: "Room C (test fixture)" with 0 booked hours and 0.00 utilization.
--
-- Run from the project root:
--   psql -h localhost -U postgres -d thehub -f src/test/sql/q1_unbooked_room.sql
--
-- The script ends with ROLLBACK, so the room is not kept.

\set ON_ERROR_STOP on

BEGIN;

INSERT INTO resource (name, resource_type)
VALUES ('Room C (test fixture)', 'ROOM');

\ir ../../main/resources/sql/04_queries.sql

ROLLBACK;
