-- Neon PostgreSQL Schema for Hostel Late-Entry & Gate Management System
-- Compatible with Spring Data JPA (Hibernate ddl-auto=validate)

CREATE EXTENSION IF NOT EXISTS pgcrypto;

-- 1. Hostels (supports filtering by hostel_no/type for Wardens and custom curfew times)
CREATE TABLE IF NOT EXISTS hostels (
    id BIGSERIAL PRIMARY KEY,
    hostel_no VARCHAR(30) UNIQUE NOT NULL,       -- e.g., 'BH-1', 'GH-A'
    name VARCHAR(100) NOT NULL,                  -- e.g., 'Boys Hostel 1'
    hostel_type VARCHAR(30) NOT NULL CHECK (hostel_type IN ('BOYS', 'GIRLS', 'PG')),
    curfew_time TIME NOT NULL DEFAULT '21:05:00'
);

-- 2. Staff & App Users (6 RBAC roles)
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
    assigned_hostel_no VARCHAR(30),              -- Used when role = HOSTEL_WARDEN
    regd_no VARCHAR(40) UNIQUE,                  -- Used when role = STUDENT
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 3. Master Student Directory (ID Card / Barcode Lookup)
CREATE TABLE IF NOT EXISTS students (
    regd_no VARCHAR(40) PRIMARY KEY,             -- Barcode / QR value on Student ID card
    name VARCHAR(120) NOT NULL,
    phone_no VARCHAR(20),
    guardian_phone VARCHAR(20),
    hostel_no VARCHAR(30) NOT NULL,
    room_no VARCHAR(20),
    department VARCHAR(80),
    late_strike_count INT NOT NULL DEFAULT 0,
    is_blocked BOOLEAN NOT NULL DEFAULT FALSE,
    block_reason TEXT
);

-- 4. Late Entry & Permission Requests (Student requests + Coordinator/Affairs approvals)
CREATE TABLE IF NOT EXISTS late_permissions (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    student_regd_no VARCHAR(40) NOT NULL REFERENCES students(regd_no),
    requested_by_id UUID REFERENCES app_users(id),
    granted_by_id UUID REFERENCES app_users(id),
    valid_date DATE NOT NULL DEFAULT CURRENT_DATE,
    valid_until TIME NOT NULL,                   -- e.g., '23:30:00'
    reason TEXT NOT NULL,                        -- e.g., 'Tech Fest Prep / Library'
    status VARCHAR(20) NOT NULL DEFAULT 'PENDING' CHECK (
        status IN ('PENDING', 'APPROVED', 'REJECTED')
    ),
    is_used BOOLEAN NOT NULL DEFAULT FALSE,
    reviewer_note TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 5. Gate Entry Logs (Populated by Gate Guard Scanner after 9:05 PM IST)
CREATE TABLE IF NOT EXISTS gate_logs (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    student_regd_no VARCHAR(40) NOT NULL REFERENCES students(regd_no),
    scanned_by_id UUID NOT NULL REFERENCES app_users(id),
    permission_id UUID REFERENCES late_permissions(id),
    entry_time TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    status VARCHAR(30) NOT NULL CHECK (
        status IN ('APPROVED_LATE', 'UNAPPROVED_LATE', 'BLOCKED')
    ),
    guard_remark TEXT,
    warden_reviewed BOOLEAN NOT NULL DEFAULT FALSE,
    warden_note TEXT
);

-- 6. JWT Signing Keys (Supports Super Admin key rotation)
CREATE TABLE IF NOT EXISTS jwt_signing_keys (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    key_id VARCHAR(64) UNIQUE NOT NULL,
    secret_base64 TEXT NOT NULL,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    rotated_at TIMESTAMPTZ
);

-- 7. System Audit Logs (For Super Admin Dashboard)
CREATE TABLE IF NOT EXISTS system_audit_logs (
    id BIGSERIAL PRIMARY KEY,
    actor_id UUID REFERENCES app_users(id),
    actor_email VARCHAR(150),
    action VARCHAR(100) NOT NULL,                -- e.g., 'ROLE_ASSIGNED', 'JWT_KEY_ROTATED'
    metadata TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Indexes for fast gate scans and dashboard queries
CREATE INDEX IF NOT EXISTS idx_gate_logs_entry_time ON gate_logs(entry_time DESC);
CREATE INDEX IF NOT EXISTS idx_gate_logs_status ON gate_logs(status);
CREATE INDEX IF NOT EXISTS idx_gate_logs_student ON gate_logs(student_regd_no);
CREATE INDEX IF NOT EXISTS idx_permissions_regd_date ON late_permissions(student_regd_no, valid_date);
CREATE INDEX IF NOT EXISTS idx_permissions_status ON late_permissions(status);
