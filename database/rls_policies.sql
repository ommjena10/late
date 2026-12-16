-- Row-level security (RLS) for the hostel database. PostgreSQL 16+ (Neon compatible).
--
-- NOT applied by Flyway. Run it by hand after the migrations, on a database you have
-- backed up. The backend must follow the "session contract" below, or every query
-- returns nothing (the policies fail closed).
--
-- ---------------------------------------------------------------------------
-- Session contract (the backend sets these at the start of EVERY transaction):
--   SELECT set_config('app.user_id', '<uuid of the signed-in user>', true);
--   SELECT set_config('app.role',    '<primary role>',               true);
-- where <primary role> is one of:
--   SUPER_ADMIN, STUDENT_AFFAIRS, HOSTEL_WARDEN, STUDENT_COORDINATOR, GATE_GUARD, STUDENT
-- and SYSTEM only for work that runs before anyone is signed in or for background
-- jobs: login, token refresh, password reset, registration, notification dispatch.
-- The third argument `true` makes the setting local to the transaction, so a pooled
-- connection never keeps one user's identity for the next request.
--
-- ---------------------------------------------------------------------------
-- Owner vs app role. The table owner (the migration user) bypasses RLS. So the app
-- must connect as a NON-owner role, hostel_app, for RLS to apply. See section 0.
-- ---------------------------------------------------------------------------

-- ===========================================================================
-- 0. Application role (non-owner, so RLS applies to it)
-- ===========================================================================
DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'hostel_app') THEN
    CREATE ROLE hostel_app NOLOGIN;
  END IF;
END $$;

-- Give the role a login in your own secrets manager, not in this file, e.g.:
--   ALTER ROLE hostel_app LOGIN PASSWORD '<from your secrets manager>';

GRANT USAGE ON SCHEMA public TO hostel_app;
GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA public TO hostel_app;
GRANT USAGE, SELECT, UPDATE ON ALL SEQUENCES IN SCHEMA public TO hostel_app;
GRANT EXECUTE ON ALL FUNCTIONS IN SCHEMA public TO hostel_app;

-- ===========================================================================
-- 1. Helper functions
-- ===========================================================================

-- The signed-in user. NULL when the backend has not set it, which matches no row.
CREATE OR REPLACE FUNCTION app_current_user_id() RETURNS uuid
  LANGUAGE sql STABLE
  AS $$ SELECT NULLIF(current_setting('app.user_id', true), '')::uuid $$;

CREATE OR REPLACE FUNCTION app_current_role() RETURNS text
  LANGUAGE sql STABLE
  AS $$ SELECT NULLIF(current_setting('app.role', true), '') $$;

CREATE OR REPLACE FUNCTION app_is_system() RETURNS boolean
  LANGUAGE sql STABLE
  AS $$ SELECT app_current_role() = 'SYSTEM' $$;

-- Student Affairs (the Faculty role) and Super Admin see everything.
CREATE OR REPLACE FUNCTION app_is_admin() RETURNS boolean
  LANGUAGE sql STABLE
  AS $$ SELECT app_current_role() IN ('SUPER_ADMIN', 'STUDENT_AFFAIRS') $$;

-- The hostels a staff member may work in. Students are NOT in this list: a student only
-- sees their own rows (see the students policies below), never other students' data.
-- SECURITY DEFINER lets this read the assignment tables without their policies applying
-- again (which would recurse). It runs as the function owner, not as the caller.
CREATE OR REPLACE FUNCTION app_visible_hostel_ids() RETURNS SETOF bigint
  LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public
  AS $$
    SELECT h.id FROM hostels h WHERE app_is_admin() OR app_is_system()
    UNION
    SELECT wa.hostel_id FROM warden_assignments wa
     WHERE wa.user_id = app_current_user_id() AND wa.is_active
    UNION
    SELECT wd.hostel_id FROM warden_delegations wd
     WHERE wd.acting_warden_id = app_current_user_id()
       AND wd.status = 'APPROVED'
       AND CURRENT_DATE BETWEEN wd.start_date AND wd.end_date
    UNION
    SELECT g.hostel_id FROM guards g
     WHERE g.user_id = app_current_user_id() AND g.is_active
    UNION
    SELECT sc.hostel_id FROM student_coordinators sc
     WHERE sc.user_id = app_current_user_id() AND sc.is_active
  $$;

-- ===========================================================================
-- 2. Remove any existing policies in this schema, so the file can be re-run
-- ===========================================================================
DO $$
DECLARE p record;
BEGIN
  FOR p IN SELECT schemaname, tablename, policyname FROM pg_policies WHERE schemaname = 'public' LOOP
    EXECUTE format('DROP POLICY IF EXISTS %I ON %I.%I', p.policyname, p.schemaname, p.tablename);
  END LOOP;
END $$;

-- ===========================================================================
-- 3. Turn RLS on for every application table (not FORCE: the owner keeps working)
-- ===========================================================================
ALTER TABLE hostels               ENABLE ROW LEVEL SECURITY;
ALTER TABLE buildings             ENABLE ROW LEVEL SECURITY;
ALTER TABLE floors                ENABLE ROW LEVEL SECURITY;
ALTER TABLE rooms                 ENABLE ROW LEVEL SECURITY;
ALTER TABLE beds                  ENABLE ROW LEVEL SECURITY;
ALTER TABLE roles                 ENABLE ROW LEVEL SECURITY;
ALTER TABLE users                 ENABLE ROW LEVEL SECURITY;
ALTER TABLE user_roles            ENABLE ROW LEVEL SECURITY;
ALTER TABLE user_permissions      ENABLE ROW LEVEL SECURITY;
ALTER TABLE jwt_signing_keys      ENABLE ROW LEVEL SECURITY;
ALTER TABLE refresh_tokens        ENABLE ROW LEVEL SECURITY;
ALTER TABLE login_history         ENABLE ROW LEVEL SECURITY;
ALTER TABLE students              ENABLE ROW LEVEL SECURITY;
ALTER TABLE student_allocations   ENABLE ROW LEVEL SECURITY;
ALTER TABLE student_coordinators  ENABLE ROW LEVEL SECURITY;
ALTER TABLE guards                ENABLE ROW LEVEL SECURITY;
ALTER TABLE warden_assignments    ENABLE ROW LEVEL SECURITY;
ALTER TABLE warden_delegations    ENABLE ROW LEVEL SECURITY;
ALTER TABLE cross_hostel_access   ENABLE ROW LEVEL SECURITY;
ALTER TABLE permissions           ENABLE ROW LEVEL SECURITY;
ALTER TABLE late_entry_requests   ENABLE ROW LEVEL SECURITY;
ALTER TABLE late_entry_usage      ENABLE ROW LEVEL SECURITY;
ALTER TABLE barcode_tokens        ENABLE ROW LEVEL SECURITY;
ALTER TABLE gate_events           ENABLE ROW LEVEL SECURITY;
ALTER TABLE attendance_sessions   ENABLE ROW LEVEL SECURITY;
ALTER TABLE attendance_records    ENABLE ROW LEVEL SECURITY;
ALTER TABLE attendance_corrections ENABLE ROW LEVEL SECURITY;
ALTER TABLE notifications         ENABLE ROW LEVEL SECURITY;
ALTER TABLE audit_logs            ENABLE ROW LEVEL SECURITY;
ALTER TABLE import_jobs           ENABLE ROW LEVEL SECURITY;
ALTER TABLE import_job_errors     ENABLE ROW LEVEL SECURITY;
ALTER TABLE system_settings       ENABLE ROW LEVEL SECURITY;

-- ===========================================================================
-- 4. Policies
-- Each table has explicit rules for reading and for each kind of change. A command with
-- no policy is refused, so an operation that is not listed is not allowed.
-- ===========================================================================

-- ---- Hostels and rooms ------------------------------------------------------
-- Hostel names are read before sign-in (the login page), so hostels are readable by all.
CREATE POLICY hostels_read ON hostels FOR SELECT USING (true);
CREATE POLICY hostels_write ON hostels FOR ALL
  USING (app_is_admin() OR app_is_system())
  WITH CHECK (app_is_admin() OR app_is_system());

CREATE POLICY buildings_read ON buildings FOR SELECT
  USING (hostel_id IN (SELECT app_visible_hostel_ids()));
CREATE POLICY buildings_write ON buildings FOR ALL
  USING (app_is_admin() OR app_is_system())
  WITH CHECK (app_is_admin() OR app_is_system());

CREATE POLICY floors_read ON floors FOR SELECT
  USING (building_id IN (SELECT id FROM buildings));
CREATE POLICY floors_write ON floors FOR ALL
  USING (app_is_admin() OR app_is_system())
  WITH CHECK (app_is_admin() OR app_is_system());

CREATE POLICY rooms_read ON rooms FOR SELECT
  USING (hostel_id IN (SELECT app_visible_hostel_ids()));
CREATE POLICY rooms_write ON rooms FOR ALL
  USING (app_is_admin() OR app_is_system())
  WITH CHECK (app_is_admin() OR app_is_system());

CREATE POLICY beds_read ON beds FOR SELECT
  USING (room_id IN (SELECT id FROM rooms));
CREATE POLICY beds_write ON beds FOR ALL
  USING (app_is_admin() OR app_is_system())
  WITH CHECK (app_is_admin() OR app_is_system());

CREATE POLICY roles_read ON roles FOR SELECT
  USING (app_current_user_id() IS NOT NULL OR app_is_system());
CREATE POLICY roles_write ON roles FOR ALL
  USING (app_is_admin() OR app_is_system())
  WITH CHECK (app_is_admin() OR app_is_system());

-- ---- Accounts ----------------------------------------------------------------
-- Users see their own account. Student Affairs and the system see all of them.
CREATE POLICY users_read ON users FOR SELECT
  USING (id = app_current_user_id() OR app_is_admin() OR app_is_system());
CREATE POLICY users_update_own ON users FOR UPDATE
  USING (id = app_current_user_id() OR app_is_admin() OR app_is_system())
  WITH CHECK (id = app_current_user_id() OR app_is_admin() OR app_is_system());
CREATE POLICY users_insert ON users FOR INSERT
  WITH CHECK (app_is_admin() OR app_is_system());
CREATE POLICY users_delete ON users FOR DELETE
  USING (app_is_admin() OR app_is_system());

CREATE POLICY user_roles_read ON user_roles FOR SELECT
  USING (user_id = app_current_user_id() OR app_is_admin() OR app_is_system());
CREATE POLICY user_roles_write ON user_roles FOR ALL
  USING (app_is_admin() OR app_is_system())
  WITH CHECK (app_is_admin() OR app_is_system());

CREATE POLICY user_permissions_read ON user_permissions FOR SELECT
  USING (user_id = app_current_user_id() OR app_is_admin() OR app_is_system());
CREATE POLICY user_permissions_write ON user_permissions FOR ALL
  USING (app_is_admin() OR app_is_system())
  WITH CHECK (app_is_admin() OR app_is_system());

-- ---- Authentication secrets: the system only -------------------------------
CREATE POLICY jwt_keys_system ON jwt_signing_keys FOR ALL
  USING (app_is_system()) WITH CHECK (app_is_system());
CREATE POLICY refresh_tokens_system ON refresh_tokens FOR ALL
  USING (app_is_system()) WITH CHECK (app_is_system());
CREATE POLICY login_history_read ON login_history FOR SELECT
  USING (app_is_admin() OR app_is_system());
CREATE POLICY login_history_insert ON login_history FOR INSERT
  WITH CHECK (app_is_system());

-- ---- Students and their staff links ------------------------------------------
-- A student sees their own record. Staff see the students of their hostels.
CREATE POLICY students_read ON students FOR SELECT
  USING (
    app_is_admin() OR app_is_system()
    OR user_id = app_current_user_id()
    OR hostel_id IN (SELECT app_visible_hostel_ids())
  );
CREATE POLICY students_insert ON students FOR INSERT
  WITH CHECK (app_is_admin() OR app_is_system());
CREATE POLICY students_update ON students FOR UPDATE
  USING (app_is_admin() OR app_is_system() OR user_id = app_current_user_id())
  WITH CHECK (app_is_admin() OR app_is_system() OR user_id = app_current_user_id());
CREATE POLICY students_delete ON students FOR DELETE
  USING (app_is_admin() OR app_is_system());

-- Tables linked to a student follow the student's visibility, because the subquery
-- "student_id IN (SELECT id FROM students)" runs under the same policies.
CREATE POLICY student_allocations_read ON student_allocations FOR SELECT
  USING (student_id IN (SELECT id FROM students));
CREATE POLICY student_allocations_write ON student_allocations FOR ALL
  USING (app_is_admin() OR app_is_system())
  WITH CHECK (app_is_admin() OR app_is_system());

CREATE POLICY student_coordinators_read ON student_coordinators FOR SELECT
  USING (user_id = app_current_user_id() OR hostel_id IN (SELECT app_visible_hostel_ids())
         OR app_is_admin() OR app_is_system());
CREATE POLICY student_coordinators_write ON student_coordinators FOR ALL
  USING (app_is_admin() OR app_is_system())
  WITH CHECK (app_is_admin() OR app_is_system());

CREATE POLICY guards_read ON guards FOR SELECT
  USING (user_id = app_current_user_id() OR hostel_id IN (SELECT app_visible_hostel_ids())
         OR app_is_admin() OR app_is_system());
CREATE POLICY guards_write ON guards FOR ALL
  USING (app_is_admin() OR app_is_system())
  WITH CHECK (app_is_admin() OR app_is_system());

CREATE POLICY warden_assignments_read ON warden_assignments FOR SELECT
  USING (user_id = app_current_user_id() OR hostel_id IN (SELECT app_visible_hostel_ids())
         OR app_is_admin() OR app_is_system());
CREATE POLICY warden_assignments_write ON warden_assignments FOR ALL
  USING (app_is_admin() OR app_is_system())
  WITH CHECK (app_is_admin() OR app_is_system());

CREATE POLICY warden_delegations_read ON warden_delegations FOR SELECT
  USING (primary_warden_id = app_current_user_id() OR acting_warden_id = app_current_user_id()
         OR hostel_id IN (SELECT app_visible_hostel_ids())
         OR app_is_admin() OR app_is_system());
CREATE POLICY warden_delegations_request ON warden_delegations FOR INSERT
  WITH CHECK (requested_by_id = app_current_user_id() OR app_is_admin() OR app_is_system());
CREATE POLICY warden_delegations_decide ON warden_delegations FOR UPDATE
  USING (app_is_admin() OR app_is_system())
  WITH CHECK (app_is_admin() OR app_is_system());

CREATE POLICY cross_hostel_read ON cross_hostel_access FOR SELECT
  USING (requester_user_id = app_current_user_id()
         OR target_hostel_id IN (SELECT app_visible_hostel_ids())
         OR app_is_admin() OR app_is_system());
CREATE POLICY cross_hostel_request ON cross_hostel_access FOR INSERT
  WITH CHECK (requester_user_id = app_current_user_id() OR app_is_admin() OR app_is_system());
CREATE POLICY cross_hostel_decide ON cross_hostel_access FOR UPDATE
  USING (app_is_admin() OR app_is_system())
  WITH CHECK (app_is_admin() OR app_is_system());

-- ---- Requests, late entries and gate passes ---------------------------------
-- Students create their own requests. Staff of the hostel decide them. Students cannot
-- change a request's status: that is a staff or system action only.
CREATE POLICY permissions_read ON permissions FOR SELECT
  USING (student_id IN (SELECT id FROM students) OR app_is_admin() OR app_is_system());
CREATE POLICY permissions_insert ON permissions FOR INSERT
  WITH CHECK (student_id IN (SELECT id FROM students) OR app_is_admin() OR app_is_system());
CREATE POLICY permissions_decide ON permissions FOR UPDATE
  USING (hostel_id IN (SELECT app_visible_hostel_ids()) OR app_is_admin() OR app_is_system())
  WITH CHECK (hostel_id IN (SELECT app_visible_hostel_ids()) OR app_is_admin() OR app_is_system());
CREATE POLICY permissions_delete ON permissions FOR DELETE
  USING (app_is_admin() OR app_is_system());

CREATE POLICY late_entry_read ON late_entry_requests FOR SELECT
  USING (student_id IN (SELECT id FROM students) OR app_is_admin() OR app_is_system());
CREATE POLICY late_entry_insert ON late_entry_requests FOR INSERT
  WITH CHECK (student_id IN (SELECT id FROM students) OR app_is_admin() OR app_is_system());
CREATE POLICY late_entry_decide ON late_entry_requests FOR UPDATE
  USING (app_is_admin() OR app_is_system() OR hostel_id IN (SELECT app_visible_hostel_ids()))
  WITH CHECK (app_is_admin() OR app_is_system() OR hostel_id IN (SELECT app_visible_hostel_ids()));
CREATE POLICY late_entry_delete ON late_entry_requests FOR DELETE
  USING (app_is_admin() OR app_is_system());

CREATE POLICY late_entry_usage_read ON late_entry_usage FOR SELECT
  USING (student_id IN (SELECT id FROM students));
CREATE POLICY late_entry_usage_write ON late_entry_usage FOR ALL
  USING (app_is_admin() OR app_is_system())
  WITH CHECK (app_is_admin() OR app_is_system());

CREATE POLICY barcode_tokens_read ON barcode_tokens FOR SELECT
  USING (student_id IN (SELECT id FROM students));
CREATE POLICY barcode_tokens_write ON barcode_tokens FOR ALL
  USING (app_is_admin() OR app_is_system())
  WITH CHECK (app_is_admin() OR app_is_system());

-- Gate events are a record: staff read them, guards add them, nobody edits them.
CREATE POLICY gate_events_read ON gate_events FOR SELECT
  USING (student_id IN (SELECT id FROM students)
         OR hostel_id IN (SELECT app_visible_hostel_ids())
         OR app_is_admin() OR app_is_system());
CREATE POLICY gate_events_insert ON gate_events FOR INSERT
  WITH CHECK (
    (guard_user_id = app_current_user_id() AND hostel_id IN (SELECT app_visible_hostel_ids()))
    OR app_is_admin() OR app_is_system()
  );

-- ---- Attendance --------------------------------------------------------------
CREATE POLICY attendance_sessions_read ON attendance_sessions FOR SELECT
  USING (hostel_id IN (SELECT app_visible_hostel_ids()) OR app_is_admin() OR app_is_system());
CREATE POLICY attendance_sessions_write ON attendance_sessions FOR ALL
  USING (hostel_id IN (SELECT app_visible_hostel_ids()) OR app_is_admin() OR app_is_system())
  WITH CHECK (hostel_id IN (SELECT app_visible_hostel_ids()) OR app_is_admin() OR app_is_system());

CREATE POLICY attendance_records_read ON attendance_records FOR SELECT
  USING (student_id IN (SELECT id FROM students)
         OR hostel_id IN (SELECT app_visible_hostel_ids())
         OR app_is_admin() OR app_is_system());
CREATE POLICY attendance_records_write ON attendance_records FOR ALL
  USING (hostel_id IN (SELECT app_visible_hostel_ids()) OR app_is_admin() OR app_is_system())
  WITH CHECK (hostel_id IN (SELECT app_visible_hostel_ids()) OR app_is_admin() OR app_is_system());

CREATE POLICY attendance_corrections_read ON attendance_corrections FOR SELECT
  USING (attendance_record_id IN (SELECT id FROM attendance_records));
CREATE POLICY attendance_corrections_insert ON attendance_corrections FOR INSERT
  WITH CHECK (edited_by_id = app_current_user_id() OR app_is_admin() OR app_is_system());

-- ---- Notifications, audit and imports ----------------------------------------
-- Anyone signed in can notify someone else (for example a warden notifying a student),
-- but people only read their own notifications and the ones for their hostels.
CREATE POLICY notifications_read ON notifications FOR SELECT
  USING (recipient_user_id = app_current_user_id()
         OR hostel_id IN (SELECT app_visible_hostel_ids())
         OR app_is_admin() OR app_is_system());
CREATE POLICY notifications_insert ON notifications FOR INSERT
  WITH CHECK (app_current_user_id() IS NOT NULL OR app_is_system());
CREATE POLICY notifications_mark_read ON notifications FOR UPDATE
  USING (recipient_user_id = app_current_user_id() OR app_is_admin() OR app_is_system())
  WITH CHECK (recipient_user_id = app_current_user_id() OR app_is_admin() OR app_is_system());
CREATE POLICY notifications_delete ON notifications FOR DELETE
  USING (app_is_admin() OR app_is_system());

-- The audit trail is append-only for the app: it can be read and added to, but not
-- changed. Only the system may delete (for example under a retention policy).
CREATE POLICY audit_read ON audit_logs FOR SELECT
  USING (actor_id = app_current_user_id()
         OR hostel_id IN (SELECT app_visible_hostel_ids())
         OR app_is_admin() OR app_is_system());
CREATE POLICY audit_insert ON audit_logs FOR INSERT
  WITH CHECK (app_current_user_id() IS NOT NULL OR app_is_system());
CREATE POLICY audit_delete ON audit_logs FOR DELETE
  USING (app_is_system());

CREATE POLICY import_jobs_read ON import_jobs FOR SELECT
  USING (uploaded_by_id = app_current_user_id() OR app_is_admin() OR app_is_system());
CREATE POLICY import_jobs_write ON import_jobs FOR ALL
  USING (app_is_admin() OR app_is_system())
  WITH CHECK (app_is_admin() OR app_is_system());

CREATE POLICY import_job_errors_read ON import_job_errors FOR SELECT
  USING (import_job_id IN (SELECT id FROM import_jobs));
CREATE POLICY import_job_errors_write ON import_job_errors FOR ALL
  USING (app_is_admin() OR app_is_system())
  WITH CHECK (app_is_admin() OR app_is_system());

-- Settings: everyone signed in reads them; only the Super Admin changes them.
CREATE POLICY system_settings_read ON system_settings FOR SELECT
  USING (app_current_user_id() IS NOT NULL OR app_is_system());
CREATE POLICY system_settings_write ON system_settings FOR ALL
  USING (app_current_role() = 'SUPER_ADMIN' OR app_is_system())
  WITH CHECK (app_current_role() = 'SUPER_ADMIN' OR app_is_system());

-- ===========================================================================
-- Notes
-- 1. Column-level rules (for example, only a Super Admin may change a user's role) are
--    not expressed here. The application enforces them, and the audit trail records them.
-- 2. Registration, login, refresh and password reset need the SYSTEM context, because
--    no user is signed in yet. Keep the SYSTEM context to those code paths.
-- 3. Partitioned tables (see partitioning_5_5m.sql) keep these policies on the parent.
-- ===========================================================================
