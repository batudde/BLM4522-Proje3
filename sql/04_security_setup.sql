DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'p3_admin_role') THEN
        CREATE ROLE p3_admin_role;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'p3_analyst_role') THEN
        CREATE ROLE p3_analyst_role;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'p3_auditor_role') THEN
        CREATE ROLE p3_auditor_role;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'p3_admin_user') THEN
        CREATE USER p3_admin_user WITH PASSWORD 'Admin123!';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'p3_analyst_user') THEN
        CREATE USER p3_analyst_user WITH PASSWORD 'Analyst123!';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'p3_auditor_user') THEN
        CREATE USER p3_auditor_user WITH PASSWORD 'Auditor123!';
    END IF;
END $$;

GRANT p3_admin_role TO p3_admin_user;
GRANT p3_analyst_role TO p3_analyst_user;
GRANT p3_auditor_role TO p3_auditor_user;

REVOKE ALL ON SCHEMA raw, stg, dw, sec FROM PUBLIC;
REVOKE ALL ON ALL TABLES IN SCHEMA raw, stg, dw, sec FROM PUBLIC;

DROP VIEW IF EXISTS sec.vw_restaurant_ratings_public;
CREATE VIEW sec.vw_restaurant_ratings_public AS
SELECT
    left(user_id, 2) || '***' AS masked_user_id,
    place_id,
    restaurant_name,
    city,
    price_level,
    user_budget,
    overall_rating,
    food_rating,
    service_rating
FROM dw.restaurant_ratings;

DROP VIEW IF EXISTS sec.vw_user_profile_masked;
CREATE VIEW sec.vw_user_profile_masked AS
SELECT
    user_id,
    CASE WHEN birth_year IS NULL THEN NULL ELSE '19**' END AS masked_birth_year,
    smoker,
    drink_level,
    transport,
    budget,
    round(latitude::numeric, 2) AS rounded_latitude,
    round(longitude::numeric, 2) AS rounded_longitude
FROM stg.users;

DROP TABLE IF EXISTS sec.audit_log;
CREATE TABLE sec.audit_log (
    audit_id bigserial PRIMARY KEY,
    event_time timestamp DEFAULT current_timestamp,
    db_user text,
    operation_type text,
    table_name text,
    old_value text,
    new_value text
);

DROP TABLE IF EXISTS sec.access_test;
CREATE TABLE sec.access_test (
    test_id integer PRIMARY KEY,
    note_text text,
    changed_at timestamp DEFAULT current_timestamp
);

CREATE OR REPLACE FUNCTION sec.fn_audit_changes()
RETURNS trigger AS $$
BEGIN
    INSERT INTO sec.audit_log (db_user, operation_type, table_name, old_value, new_value)
    VALUES (
        current_user,
        TG_OP,
        TG_TABLE_SCHEMA || '.' || TG_TABLE_NAME,
        CASE WHEN TG_OP IN ('UPDATE', 'DELETE') THEN row_to_json(OLD)::text ELSE NULL END,
        CASE WHEN TG_OP IN ('INSERT', 'UPDATE') THEN row_to_json(NEW)::text ELSE NULL END
    );

    RETURN COALESCE(NEW, OLD);
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_access_test_audit ON sec.access_test;
CREATE TRIGGER trg_access_test_audit
AFTER INSERT OR UPDATE OR DELETE ON sec.access_test
FOR EACH ROW EXECUTE FUNCTION sec.fn_audit_changes();

TRUNCATE TABLE sec.access_test;
TRUNCATE TABLE sec.audit_log RESTART IDENTITY;

INSERT INTO sec.access_test (test_id, note_text) VALUES (1, 'first security audit note');
UPDATE sec.access_test SET note_text = 'updated security audit note' WHERE test_id = 1;
DELETE FROM sec.access_test WHERE test_id = 1;

GRANT USAGE ON SCHEMA sec TO p3_admin_role, p3_analyst_role, p3_auditor_role;
GRANT SELECT ON sec.vw_restaurant_ratings_public TO p3_analyst_role;
GRANT SELECT ON sec.vw_user_profile_masked TO p3_analyst_role;
GRANT SELECT ON sec.audit_log TO p3_auditor_role;
GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA raw, stg, dw, sec TO p3_admin_role;
GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA sec TO p3_admin_role, p3_auditor_role;
