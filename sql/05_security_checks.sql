SELECT rolname
FROM pg_roles
WHERE rolname IN ('p3_admin_user', 'p3_analyst_user', 'p3_auditor_user', 'p3_admin_role', 'p3_analyst_role', 'p3_auditor_role')
ORDER BY rolname;

SELECT *
FROM sec.vw_restaurant_ratings_public
LIMIT 10;

SELECT *
FROM sec.vw_user_profile_masked
LIMIT 10;

SELECT audit_id, event_time, db_user, operation_type, table_name
FROM sec.audit_log
ORDER BY audit_id;

SELECT grantee, table_schema, table_name, privilege_type
FROM information_schema.role_table_grants
WHERE grantee IN ('p3_admin_role', 'p3_analyst_role', 'p3_auditor_role')
  AND table_schema IN ('sec', 'raw', 'stg', 'dw')
ORDER BY grantee, table_schema, table_name, privilege_type;
