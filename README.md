# Hostel Management & Late-Entry System

Backend REST APIs (Spring Boot + PostgreSQL on Neon + Oracle Cloud) for the Hostel Management mobile app.

## Architecture

- **Mobile App**: Flutter (Role-based views for Student, Gate Guard, Hostel Warden, Student Coordinator, Student Affairs, Super Admin)
- **Backend API**: Spring Boot 3.4 (Java 21, Spring Security + JWT RBAC, Spring Data JPA)
- **Database**: PostgreSQL on Neon (`sslmode=require`)
- **Hosting**: Oracle Cloud Infrastructure (OCI)

## Roles

| Role | Responsibilities |
|---|---|
| `SUPER_ADMIN` | Assign roles, manage users, rotate JWT signing keys, import students, manage hostels, view audit & gate logs |
| `STUDENT_AFFAIRS` | Approve/reject late-entry requests, campus-wide oversight across all hostels, repeat-offender tracking |
| `HOSTEL_WARDEN` | View recent late entries & pending requests scoped to their assigned hostel, mark entries reviewed |
| `GATE_GUARD` | Scan student ID barcode (`regdNo`), enforce 9:05 PM IST curfew, log late entries (`APPROVED_LATE`, `UNAPPROVED_LATE`, `BLOCKED`) |
| `STUDENT_COORDINATOR` | Grant pre-approved permissions and approve/reject student permission requests |
| `STUDENT` | Submit permission/late-entry requests, view request status, view personal barcode (`regdNo`) & strike count |

## Core Gate Logic (9:05 PM IST)

- **On or before 9:05 PM IST**: Returns `NOT_LATE` (`lateEntryRecorded: false`) without writing to `gate_logs` or incrementing strikes.
- **After 9:05 PM IST + Blocked Student**: Logs `BLOCKED` and returns blocked status with `blockReason`.
- **After 9:05 PM IST + Active Approved Permission**: Marks permission used, logs `APPROVED_LATE`, no strike added.
- **After 9:05 PM IST + No Permission**: Logs `UNAPPROVED_LATE` (`wardenReviewed = false`) and increments `lateStrikeCount`.

## API Endpoints

All endpoints return a consistent JSON envelope:
```json
{
  "success": true,
  "message": "...",
  "data": { ... }
}
```

### Auth (`/api/auth`)
- `POST /api/auth/login` — Login with email & password, returns JWT + user profile
- `POST /api/auth/register-student` — Register a student app login linked to `regdNo`
- `GET /api/auth/me` — Get current authenticated user profile

### Gate Scanner (`/api/gate`) — `GATE_GUARD`
- `POST /api/gate/scan` — Scan student `regdNo` with optional `guardRemark`
- `GET /api/gate/recent` — Recent gate scans by this guard

### Permissions & Requests (`/api/permissions`)
- `POST /api/permissions` — `STUDENT_COORDINATOR` / `STUDENT_AFFAIRS` / `SUPER_ADMIN` grants an approved late permission (single or batch `regdNos`)
- `POST /api/permissions/request` — `STUDENT` submits a late-entry / permission request (`PENDING`)
- `GET /api/permissions/my` — `STUDENT` views their own requests & statuses
- `GET /api/permissions/pending` — `STUDENT_COORDINATOR` / `STUDENT_AFFAIRS` / `SUPER_ADMIN` views pending requests
- `GET /api/permissions/today` — `STUDENT_COORDINATOR` / `STUDENT_AFFAIRS` / `GATE_GUARD` / `SUPER_ADMIN` views today's approved permissions
- `PATCH /api/permissions/{id}/decision` — `STUDENT_COORDINATOR` / `STUDENT_AFFAIRS` / `SUPER_ADMIN` approves or rejects a pending request

### Hostel Warden (`/api/warden`) — `HOSTEL_WARDEN`
- `GET /api/warden/dashboard` — Summary counts + recent entries & pending requests for warden's `assignedHostelNo`
- `GET /api/warden/logs` — Unreviewed (or filtered) late-entry logs for warden's hostel
- `GET /api/warden/requests` — Pending permission requests for students in warden's hostel
- `PATCH /api/warden/logs/{id}/review` — Mark a gate log as reviewed with optional `wardenNote`

### Student Affairs (`/api/affairs`) — `STUDENT_AFFAIRS`, `SUPER_ADMIN`
- `GET /api/affairs/logs` — Filterable cross-hostel gate logs (`date`, `hostelNo`, `status`, `regdNo`)
- `GET /api/affairs/repeat-offenders` — Students with `lateStrikeCount >= minStrikes` (default `3`)
- `GET /api/affairs/requests` — All pending late-entry requests across campus
- `PATCH /api/affairs/requests/{id}/decision` — Approve or reject a late-entry request

### Student Self-Service (`/api/student`) — `STUDENT`
- `GET /api/student/profile` — Student barcode (`regdNo`), hostel, room, and strike count
- `GET /api/student/logs` — Student's own late-entry history

### Super Admin (`/api/admin`) — `SUPER_ADMIN`
- `GET /api/admin/users` — List all app users
- `POST /api/admin/users` — Create a staff/app user
- `PATCH /api/admin/users/{id}/role` — Assign role, `assignedHostelNo`, or `isActive`
- `POST /api/admin/jwt/rotate` — Rotate active JWT signing key
- `GET /api/admin/audit-logs` — View system audit logs
- `GET /api/admin/hostels` — List hostels
- `POST /api/admin/hostels` — Create or update a hostel & curfew time
- `POST /api/admin/students/import` — Bulk upsert students (`regdNo`, `name`, `phoneNo`, `hostelNo`, `roomNo`, etc.)
- `PATCH /api/admin/students/{regdNo}/block` — Block or unblock a student at the gate

## Running Locally / Oracle Cloud

Set the following environment variables:
- `NEON_HOST`
- `NEON_DB`
- `NEON_USER`
- `NEON_PASSWORD`
- `JWT_SECRET` (Base64-encoded 256-bit+ secret, used as fallback/bootstrap key)
- `BOOTSTRAP_ADMIN_EMAIL` (optional, default `admin@campus.edu`)
- `BOOTSTRAP_ADMIN_PASSWORD` (optional, default `Admin@12345`)

```bash
cd backend
./mvnw spring-boot:run
```
