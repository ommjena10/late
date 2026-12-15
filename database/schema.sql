-- Neon PostgreSQL Schema for Hostel Late-Entry & Gate Management System
-- Designed for 5.5M+ (55 lakh) records with composite indexes & paginated access

CREATE EXTENSION IF NOT EXISTS pgcrypto;

-- 1. Hostels
CREATE TABLE IF NOT EXISTS hostels (
    id BIGSERIAL PRIMARY KEY,
    hostel_no VARCHAR(30) UNIQUE NOT NULL,
    name VARCHAR(100) NOT NULL,
    hostel_type VARCHAR(30) NOT NULL CHECK (hostel_type IN ('BOYS', 'GIRLS')),
    curfew_time TIME NOT NULL DEFAULT '21:05:00'
);

-- 2. Staff & App Users (6 RBAC roles + Coordinator club & approval workflow)
CREATE TABLE IF NOT EXISTS app_users (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name VARCHAR(120) NOT NULL,
    email VARCHAR(150) UNIQUE NOT NULL,
    password_hash TEXT NOT NULL,
    role VARCHAR(30) NOT NULL CHECK (
        role IN (
            'SUPER_ADMIN',
            'STUDENT_AFFAIRS',
            'HOSTEL_WARDEN',
            'STUDENT_COORDINATOR',
            'GATE_GUARD',
            'STUDENT'
        )
    ),
    assigned_hostel_no VARCHAR(30),
    regd_no VARCHAR(40) UNIQUE,
    club_name VARCHAR(120),                      -- For STUDENT_COORDINATOR
    approval_status VARCHAR(20) NOT NULL DEFAULT 'APPROVED' CHECK (
        approval_status IN ('PENDING', 'APPROVED', 'REJECTED')
    ),
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 3. Master Student Directory (ID Card / Barcode Lookup)
CREATE TABLE IF NOT EXISTS students (
    regd_no VARCHAR(40) PRIMARY KEY,
    name VARCHAR(120) NOT NULL,
    phone_no VARCHAR(20),
    guardian_phone VARCHAR(20),
    residence_type VARCHAR(20) NOT NULL DEFAULT 'HOSTELLER' CHECK (
        residence_type IN ('HOSTELLER', 'DAY_SCHOLAR')
    ),
    hostel_no VARCHAR(30),                       -- NULL for DAY_SCHOLAR
    room_no VARCHAR(20),
    department VARCHAR(80),
    late_strike_count INT NOT NULL DEFAULT 0,
    is_flagged BOOLEAN NOT NULL DEFAULT FALSE,
    flag_reason TEXT
);

-- 4. Late Entry & Permission Requests
CREATE TABLE IF NOT EXISTS late_permissions (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    student_regd_no VARCHAR(40) NOT NULL REFERENCES students(regd_no),
    requested_by_id UUID REFERENCES app_users(id),
    granted_by_id UUID REFERENCES app_users(id),
    valid_date DATE NOT NULL DEFAULT CURRENT_DATE,
    valid_until TIME NOT NULL,
    reason TEXT NOT NULL,
    student_note TEXT,                           -- Student's detailed note on what the permission is for
    status VARCHAR(20) NOT NULL DEFAULT 'PENDING' CHECK (
        status IN ('PENDING', 'APPROVED', 'REJECTED')
    ),
    is_used BOOLEAN NOT NULL DEFAULT FALSE,
    reviewer_note TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 5. Gate Entry Logs (Populated by Gate Guard Scanner after curfew)
CREATE TABLE IF NOT EXISTS gate_logs (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    student_regd_no VARCHAR(40) NOT NULL REFERENCES students(regd_no),
    scanned_by_id UUID NOT NULL REFERENCES app_users(id),
    permission_id UUID REFERENCES late_permissions(id),
    entry_time TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    status VARCHAR(30) NOT NULL CHECK (
        status IN ('APPROVED_LATE', 'UNAPPROVED_LATE', 'REJECTED_DAY_SCHOLAR')
    ),
    guard_remark TEXT,
    warden_reviewed BOOLEAN NOT NULL DEFAULT FALSE,
    warden_note TEXT
);

-- 6. Late Entry Alerts (Sent to BOTH Hostel Main Office & Hostel Warden)
CREATE TABLE IF NOT EXISTS late_entry_alerts (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    gate_log_id UUID REFERENCES gate_logs(id),
    student_regd_no VARCHAR(40) NOT NULL REFERENCES students(regd_no),
    hostel_no VARCHAR(30) NOT NULL,
    target_audience VARCHAR(30) NOT NULL CHECK (
        target_audience IN ('WARDEN', 'MAIN_OFFICE')
    ),
    alert_type VARCHAR(40) NOT NULL,             -- 'UNAPPROVED_LATE', 'YEARLY_LIMIT_EXCEEDED'
    message TEXT NOT NULL,
    acknowledged BOOLEAN NOT NULL DEFAULT FALSE,
    acknowledged_by_id UUID REFERENCES app_users(id),
    acknowledged_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 7. JWT Signing Keys (Supports Super Admin key rotation)
CREATE TABLE IF NOT EXISTS jwt_signing_keys (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    key_id VARCHAR(64) UNIQUE NOT NULL,
    secret_base64 TEXT NOT NULL,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    rotated_at TIMESTAMPTZ
);

-- 8. System Audit Logs
CREATE TABLE IF NOT EXISTS system_audit_logs (
    id BIGSERIAL PRIMARY KEY,
    actor_id UUID REFERENCES app_users(id),
    actor_email VARCHAR(150),
    action VARCHAR(100) NOT NULL,
    metadata TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- High-scale indexes (5.5M+ rows)
CREATE INDEX IF NOT EXISTS idx_students_hostel ON students(hostel_no);
CREATE INDEX IF NOT EXISTS idx_students_strikes ON students(late_strike_count DESC);
CREATE INDEX IF NOT EXISTS idx_gate_logs_entry_time ON gate_logs(entry_time DESC);
CREATE INDEX IF NOT EXISTS idx_gate_logs_student_time ON gate_logs(student_regd_no, entry_time DESC);
CREATE INDEX IF NOT EXISTS idx_gate_logs_status_reviewed ON gate_logs(status, warden_reviewed);
CREATE INDEX IF NOT EXISTS idx_permissions_regd_date ON late_permissions(student_regd_no, valid_date);
CREATE INDEX IF NOT EXISTS idx_permissions_date_status_used ON late_permissions(valid_date, status, is_used);
CREATE INDEX IF NOT EXISTS idx_alerts_audience_ack ON late_entry_alerts(target_audience, acknowledged, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_alerts_hostel_ack ON late_entry_alerts(hostel_no, acknowledged, created_at DESC);
