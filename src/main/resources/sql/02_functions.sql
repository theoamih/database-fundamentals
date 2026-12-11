-- The Hub Coworking
-- Functions and triggers

-- 1. Who is making the change?
-- The application runs  SET LOCAL thehub.actor = '<staff name>'  in each transaction.
-- Every audited change calls this function, so the rule lives in one place.

CREATE FUNCTION current_actor()
RETURNS TEXT
LANGUAGE plpgsql
AS $$
DECLARE
    actor TEXT := NULLIF(TRIM(CURRENT_SETTING('thehub.actor', TRUE)), '');
BEGIN
    IF actor IS NULL THEN
        RAISE EXCEPTION 'No actor set. Run SET LOCAL thehub.actor first.';
    END IF;
    RETURN actor;
END;
$$;


-- 2. Booking audit (2.16)
-- OLD is NULL for an INSERT and NEW is NULL for a DELETE,
-- so one INSERT statement covers all three operations.

CREATE FUNCTION audit_booking_changes()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
BEGIN
    INSERT INTO public.booking_audit (booking_id, operation, old_values, new_values, changed_by)
    VALUES (COALESCE(NEW.booking_id, OLD.booking_id),
            TG_OP,
            TO_JSONB(OLD),
            TO_JSONB(NEW),
            public.current_actor());
    RETURN NULL;
END;
$$;

CREATE TRIGGER trg_booking_audit
AFTER INSERT OR UPDATE OR DELETE ON booking
FOR EACH ROW EXECUTE FUNCTION audit_booking_changes();


-- 3. Append-only history (2.14, 2.16)

CREATE FUNCTION prevent_history_modification()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    RAISE EXCEPTION '% is append-only: % is not allowed.', TG_TABLE_NAME, TG_OP;
END;
$$;

CREATE TRIGGER trg_plan_terms_append_only
BEFORE UPDATE OR DELETE ON plan_terms
FOR EACH ROW EXECUTE FUNCTION prevent_history_modification();

CREATE TRIGGER trg_plan_terms_no_truncate
BEFORE TRUNCATE ON plan_terms
FOR EACH STATEMENT EXECUTE FUNCTION prevent_history_modification();

CREATE TRIGGER trg_booking_audit_append_only
BEFORE UPDATE OR DELETE ON booking_audit
FOR EACH ROW EXECUTE FUNCTION prevent_history_modification();

CREATE TRIGGER trg_booking_audit_no_truncate
BEFORE TRUNCATE ON booking_audit
FOR EACH STATEMENT EXECUTE FUNCTION prevent_history_modification();


-- 4. Who recorded a price change, and when (2.14)
-- The database fills both columns; whatever the caller sent is overwritten.
-- Legacy rows are loaded with this trigger disabled (see the seed script).

CREATE FUNCTION record_plan_terms_change()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    NEW.recorded_by := current_actor();
    NEW.recorded_at := CURRENT_TIMESTAMP;
    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_plan_terms_record_change
BEFORE INSERT ON plan_terms
FOR EACH ROW EXECUTE FUNCTION record_plan_terms_change();