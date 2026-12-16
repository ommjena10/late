-- Tests for database/rls_policies.sql. Run on a SCRATCH database only: it inserts test rows.
--
--   createdb hostel_rls_test
--   psql -d hostel_rls_test -v ON_ERROR_STOP=1 -f backend/src/main/resources/db/migration/V1__init_schema.sql
--   psql -d hostel_rls_test -v ON_ERROR_STOP=1 -f database/rls_policies.sql
--   psql -d hostel_rls_test -v ON_ERROR_STOP=1 -f database/rls_policies_test.sql
--
-- The tests run as the non-owner role hostel_app, so RLS applies. Each block sets the
-- session identity the way the backend will, then checks what that identity may see or change.
-- Any failed check raises an error and stops the run (ON_ERROR_STOP).

-- ---------------------------------------------------------------------------
-- Seed data (as the owner, which bypasses RLS)
-- ---------------------------------------------------------------------------
INSERT INTO hostels (id, hostel_code, name, block_label, hostel_type) VALUES
  (1, 'H-BOYS-A',  'Boys A',  'Block A', 'BOYS'),
  (2, 'H-GIRLS-B', 'Girls B', 'Block B', 'GIRLS');

INSERT INTO users (id, code, name, contact, password_hash, primary_role, primary_hostel_id) VALUES
  ('00000000-0000-0000-0000-00000000000a', 'ADMIN01', 'Faculty',        'admin@example.test', 'x', 'STUDENT_AFFAIRS',    1),
  ('00000000-0000-0000-0000-00000000000b', 'WARD01',  'Warden A',       'warden@example.test', 'x', 'HOSTEL_WARDEN',     1),
  ('00000000-0000-0000-0000-00000000000c', 'GUARD01', 'Guard A',        'guard@example.test', 'x', 'GATE_GUARD',         1),
  ('00000000-0000-0000-0000-00000000000d', 'COORD01', 'Coordinator B',  'coord@example.test', 'x', 'STUDENT_COORDINATOR', 2),
  ('00000000-0000-0000-0000-00000000000e', 'STU001',  'Student A',      's1@example.test', 'x', 'STUDENT',               1),
  ('00000000-0000-0000-0000-00000000000f', 'STU002',  'Student B',      's2@example.test', 'x', 'STUDENT',               2);

INSERT INTO warden_assignments (id, user_id, hostel_id) VALUES
  ('10000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-00000000000b', 1);
INSERT INTO guards (id, user_id, hostel_id) VALUES
  ('20000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-00000000000c', 1);
INSERT INTO student_coordinators (id, user_id, hostel_id, club_name) VALUES
  ('30000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-00000000000d', 2, 'Music Club');

INSERT INTO students (id, user_id, registration_number, name, hostel_id) VALUES
  ('40000000-0000-0000-0000-00000000000a', '00000000-0000-0000-0000-00000000000e', 'REG-A-001', 'Student A', 1),
  ('40000000-0000-0000-0000-00000000000b', '00000000-0000-0000-0000-00000000000f', 'REG-B-001', 'Student B', 2);

INSERT INTO late_entry_requests (id, student_id, hostel_id, request_date, expected_return_time, reason) VALUES
  ('50000000-0000-0000-0000-00000000000a', '40000000-0000-0000-0000-00000000000a', 1, CURRENT_DATE, '23:00', 'Library'),
  ('50000000-0000-0000-0000-00000000000b', '40000000-0000-0000-0000-00000000000b', 2, CURRENT_DATE, '23:00', 'Library');

INSERT INTO gate_events (id, student_id, hostel_id, guard_user_id, guard_name, action, decision, entry_status) VALUES
  ('60000000-0000-0000-0000-00000000000a', '40000000-0000-0000-0000-00000000000a', 1,
   '00000000-0000-0000-0000-00000000000c', 'Guard A', 'ENTRY', 'ALLOWED', 'NORMAL');

INSERT INTO notifications (id, recipient_user_id, recipient_key, hostel_id, title, body, kind) VALUES
  ('70000000-0000-0000-0000-00000000000a', '00000000-0000-0000-0000-00000000000e', 'STU001', 1, 'Hi A', 'Body', 'INFO'),
  ('70000000-0000-0000-0000-00000000000b', '00000000-0000-0000-0000-00000000000f', 'STU002', 2, 'Hi B', 'Body', 'INFO');

INSERT INTO refresh_tokens (id, user_id, token_hash, family_id, expires_at) VALUES
  ('80000000-0000-0000-0000-00000000000a', '00000000-0000-0000-0000-00000000000e', 'hash-a', '90000000-0000-0000-0000-00000000000a', now() + interval '1 day');

INSERT INTO jwt_signing_keys (id, key_id, key_version, secret_base64) VALUES
  ('a0000000-0000-0000-0000-000000000001', 'k1', 1, 'c2VjcmV0');

-- ---------------------------------------------------------------------------
-- Check helper
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION test_expect(label text, actual bigint, expected bigint)
RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  IF actual IS DISTINCT FROM expected THEN
    RAISE EXCEPTION 'FAIL %: expected %, got %', label, expected, actual;
  END IF;
  RAISE NOTICE 'ok: % = %', label, actual;
END $$;

CREATE OR REPLACE FUNCTION test_as(p_user text, p_role text)
RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  PERFORM set_config('app.user_id', p_user, false);
  PERFORM set_config('app.role', p_role, false);
END $$;

SET ROLE hostel_app;

-- ---------------------------------------------------------------------------
-- 1. No identity set: nothing private is visible (fails closed)
-- ---------------------------------------------------------------------------
SELECT test_as('', '');
SELECT test_expect('no identity: students', (SELECT count(*) FROM students), 0);
SELECT test_expect('no identity: users', (SELECT count(*) FROM users), 0);
SELECT test_expect('no identity: late entries', (SELECT count(*) FROM late_entry_requests), 0);
SELECT test_expect('no identity: hostels readable before sign-in', (SELECT count(*) FROM hostels), 2);

-- ---------------------------------------------------------------------------
-- 2. Student A sees only their own records
-- ---------------------------------------------------------------------------
SELECT test_as('00000000-0000-0000-0000-00000000000e', 'STUDENT');
SELECT test_expect('student: students (own only)', (SELECT count(*) FROM students), 1);
SELECT test_expect('student: late entries (own only)', (SELECT count(*) FROM late_entry_requests), 1);
SELECT test_expect('student: gate events (own only)', (SELECT count(*) FROM gate_events), 1);
SELECT test_expect('student: users (own only)', (SELECT count(*) FROM users), 1);
SELECT test_expect('student: notifications (own only)', (SELECT count(*) FROM notifications), 1);
SELECT test_expect('student: refresh tokens hidden', (SELECT count(*) FROM refresh_tokens), 0);
SELECT test_expect('student: JWT keys hidden', (SELECT count(*) FROM jwt_signing_keys), 0);

DO $$
BEGIN
  INSERT INTO late_entry_requests (id, student_id, hostel_id, request_date, expected_return_time, reason)
  VALUES (gen_random_uuid(), '40000000-0000-0000-0000-00000000000b', 2, CURRENT_DATE, '23:00', 'Sneaky');
  RAISE EXCEPTION 'FAIL: student A created a request for student B';
EXCEPTION WHEN insufficient_privilege THEN
  RAISE NOTICE 'ok: student A cannot create a request for student B';
END $$;

-- A student cannot approve their own request (status changes are staff only).
DO $$
DECLARE n integer;
BEGIN
  UPDATE late_entry_requests SET status = 'APPROVED'
   WHERE id = '50000000-0000-0000-0000-00000000000a';
  GET DIAGNOSTICS n = ROW_COUNT;
  PERFORM test_expect('student: cannot approve own request', n, 0);
END $$;

-- ---------------------------------------------------------------------------
-- 3. Warden of hostel 1 sees hostel 1 and nothing from hostel 2
-- ---------------------------------------------------------------------------
SELECT test_as('00000000-0000-0000-0000-00000000000b', 'HOSTEL_WARDEN');
SELECT test_expect('warden: visible hostels', (SELECT count(*) FROM app_visible_hostel_ids()), 1);
SELECT test_expect('warden: students of own hostel', (SELECT count(*) FROM students), 1);
SELECT test_expect('warden: late entries of own hostel', (SELECT count(*) FROM late_entry_requests), 1);
SELECT test_expect('warden: gate events of own hostel', (SELECT count(*) FROM gate_events), 1);
SELECT test_expect('warden: users (own only)', (SELECT count(*) FROM users), 1);

DO $$
DECLARE n integer;
BEGIN
  UPDATE late_entry_requests SET status = 'APPROVED'
   WHERE id = '50000000-0000-0000-0000-00000000000b';           -- hostel 2
  GET DIAGNOSTICS n = ROW_COUNT;
  PERFORM test_expect('warden: cannot decide a hostel 2 request', n, 0);

  UPDATE late_entry_requests SET status = 'APPROVED'
   WHERE id = '50000000-0000-0000-0000-00000000000a';           -- hostel 1
  GET DIAGNOSTICS n = ROW_COUNT;
  PERFORM test_expect('warden: can decide a hostel 1 request', n, 1);
END $$;

-- ---------------------------------------------------------------------------
-- 4. Guard of hostel 1: reads hostel 1 gate events, records only for hostel 1
-- ---------------------------------------------------------------------------
SELECT test_as('00000000-0000-0000-0000-00000000000c', 'GATE_GUARD');
SELECT test_expect('guard: gate events of own hostel', (SELECT count(*) FROM gate_events), 1);
SELECT test_expect('guard: students of own hostel', (SELECT count(*) FROM students), 1);

DO $$
BEGIN
  INSERT INTO gate_events (id, student_id, hostel_id, guard_user_id, guard_name, action, decision, entry_status)
  VALUES (gen_random_uuid(), '40000000-0000-0000-0000-00000000000b', 2,
          '00000000-0000-0000-0000-00000000000c', 'Guard A', 'ENTRY', 'ALLOWED', 'NORMAL');
  RAISE EXCEPTION 'FAIL: guard A recorded a gate event for hostel 2';
EXCEPTION WHEN insufficient_privilege THEN
  RAISE NOTICE 'ok: guard A cannot record a gate event for hostel 2';
END $$;

-- ---------------------------------------------------------------------------
-- 5. Coordinator of hostel 2 sees hostel 2 only
-- ---------------------------------------------------------------------------
SELECT test_as('00000000-0000-0000-0000-00000000000d', 'STUDENT_COORDINATOR');
SELECT test_expect('coordinator: students of hostel 2', (SELECT count(*) FROM students), 1);
SELECT test_expect('coordinator: late entries of hostel 2', (SELECT count(*) FROM late_entry_requests), 1);

-- ---------------------------------------------------------------------------
-- 6. Student Affairs (Faculty) sees everything
-- ---------------------------------------------------------------------------
SELECT test_as('00000000-0000-0000-0000-00000000000a', 'STUDENT_AFFAIRS');
SELECT test_expect('faculty: students (all)', (SELECT count(*) FROM students), 2);
SELECT test_expect('faculty: late entries (all)', (SELECT count(*) FROM late_entry_requests), 2);
SELECT test_expect('faculty: users (all)', (SELECT count(*) FROM users), 6);
SELECT test_expect('faculty: refresh tokens still hidden', (SELECT count(*) FROM refresh_tokens), 0);

-- The audit trail is append-only for the app: no update, even for Faculty.
DO $$
DECLARE n integer;
BEGIN
  INSERT INTO audit_logs (actor_name, action, hostel_id) VALUES ('Faculty', 'TEST ENTRY', 1);
  UPDATE audit_logs SET action = 'changed' WHERE action = 'TEST ENTRY';
  GET DIAGNOSTICS n = ROW_COUNT;
  PERFORM test_expect('audit: cannot be changed', n, 0);
END $$;

-- Only the Super Admin changes settings.
DO $$
DECLARE n integer;
BEGIN
  UPDATE system_settings SET late_entry_monthly_limit = 9 WHERE id = 1;
  GET DIAGNOSTICS n = ROW_COUNT;
  PERFORM test_expect('faculty: cannot change settings', n, 0);
END $$;

-- ---------------------------------------------------------------------------
-- 7. The system (login, token refresh, background jobs) sees the secrets
-- ---------------------------------------------------------------------------
SELECT test_as('', 'SYSTEM');
SELECT test_expect('system: refresh tokens', (SELECT count(*) FROM refresh_tokens), 1);
SELECT test_expect('system: JWT keys', (SELECT count(*) FROM jwt_signing_keys), 1);
SELECT test_expect('system: users (all)', (SELECT count(*) FROM users), 6);

RESET ROLE;

-- Clean up the helpers so the scratch database is left as it was seeded.
DROP FUNCTION test_as(text, text);
DROP FUNCTION test_expect(text, bigint, bigint);
SELECT 'ALL RLS CHECKS PASSED' AS result;
