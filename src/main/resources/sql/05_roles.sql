-- The Hub Coworking
-- Application role (2.14, 2.16)

-- The application connects as hub_app, not as the table owner.
-- hub_app owns nothing, so it cannot truncate tables or disable triggers.
-- It has no write privilege on booking_audit: only the audit trigger,
-- which runs as the owner (SECURITY DEFINER), adds audit rows.
-- The password is set by DatabaseInitializer from HUB_DB_PASSWORD.

DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'hub_app') THEN
        CREATE ROLE hub_app LOGIN;
    END IF;
END;
$$;

GRANT SELECT ON ALL TABLES IN SCHEMA public TO hub_app;

GRANT INSERT, UPDATE, DELETE
    ON company, member, membership, booking, invoice
    TO hub_app;

-- New plans and new price versions only. plan_terms is append-only.
GRANT INSERT ON membership_plan, plan_terms TO hub_app;
