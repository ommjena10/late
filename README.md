# Hostel Management System

**Project README • Functional Requirements • Technical Architecture**

| Platform | Technology |
| --- | --- |
| Mobile applications | Flutter |
| Backend API | Java Spring Boot |
| Database | PostgreSQL (Neon initially) |
| Infrastructure | Oracle Cloud VPS |
| Security | Spring Security, JWT, RBAC |
| Supporting services | Redis, FCM, object storage, monitoring |

A centralized, multi-hostel platform for student management, permissions, late-entry approvals, gate security, attendance and administration.

*Prepared as a developer-facing project specification.*

---

## 1. Project Overview

The Hostel Management System is a centralized digital platform designed to manage hostel operations, student permissions, late entries, gate security, attendance and administrative activities. It supports multiple hostels under one administration while enforcing hostel-specific data access.

The system should be modular, secure, mobile-first and scalable. The initial target is to support approximately 55 lakh (5.5 million) stored records, with concurrency and throughput validated through load testing.

### Core objectives

- Digitize hostel entry and exit records.
- Replace manual permission and attendance registers.
- Manage late-entry requests with a five-approved-entry monthly limit.
- Provide barcode/QR-based gate verification.
- Support attendance, room allocation and CSV bulk imports.
- Enable temporary warden delegation and controlled cross-hostel access.
- Maintain audit logs and support growth to millions of records.

## 2. User Roles and Responsibilities

### 2.1 Super Admin

- Create, update, deactivate and manage accounts and roles.
- Register hostels; assign wardens, guards and coordinators.
- Approve student and coordinator registrations.
- View system-wide hostel, student, attendance, gate and request data.
- Manage configurations, bulk imports, audit logs and security settings.
- Rotate JWT signing keys and revoke compromised sessions.
- Approve cross-hostel access and temporary warden assignments.

### 2.2 Admin / Faculty / Student Affairs

- Approve or reject late-entry requests.
- Approve student and coordinator registrations where authorized.
- View assigned hostel/student information and operational reports.
- Monitor attendance, pending requests and late-entry history.
- Receive relevant alerts and review permitted audit records.

### 2.3 Hostel Dashboard / Warden

- View hostel-specific student, inside/outside, gate and request dashboards.
- Manage attendance, student/room information and reports.
- Search students by name, registration number or room.
- Upload student data through CSV when authorized.
- Request access to another hostel's data.
- Request or receive temporary acting-warden assignments.

### 2.4 Gate Guard / Scanner

- Scan student barcode/QR and view minimum information needed for verification.
- See allowed/blocked status and the reason for a block.
- Record every successful and unsuccessful scan.
- Search students and view today's approved late-entry/expected-return list.
- View recent entries and exits.

### 2.5 Student Coordinator

- Register with full name, registration number, email, phone, hostel, club name and password.
- Wait for Super Admin or authorized Faculty approval before activation.
- Review assigned students' permission requests.
- Approve/reject requests, add remarks and view request history.
- Cannot approve their own registration.

### 2.6 Student

- View profile, hostel, room, barcode and current hostel status.
- Submit permission and late-entry requests with mandatory reasons.
- Track approval status and request history.
- View attendance and receive notifications.

## 3. Core Modules

### 3.1 Authentication and Role Management

- JWT access tokens with short expiry and refresh-token rotation.
- Spring Security authorization enforced by the backend, not only Flutter UI.
- BCrypt or Argon2 password hashing; account activation/deactivation and session revocation.
- JWT key rotation using key identifiers (`kid`), with an overlap period for validation.
- Login history, failed-login tracking, rate limiting and audit logging.

### 3.2 Student Permission Requests

**Student submits:** reason/note (mandatory), date, departure time and expected return time. The assigned Student Coordinator reviews the request, approves or rejects it, optionally adds remarks, and the student is notified.

**Statuses:** Pending, Approved, Rejected, Cancelled, Expired and Completed. Approved permissions must be visible to the gate guard.

### 3.3 Late-Entry Management

**Policy:** Each student may use a maximum of five approved late entries per calendar month. The counter resets on the first day of each calendar month.

- Student submits a request with mandatory reason, expected return date and time.
- Faculty / Student Affairs approves or rejects the request.
- Only approved, valid requests consume quota.
- After five approved late entries, further normal requests are blocked.
- An authorized emergency override may be allowed with mandatory reason and audit record.
- On approval, notify the student, Hostel Main Office and concerned Warden; update the guard's expected late-entry list.

| Month | Approved entries | Remaining |
| --- | --- | --- |
| December | 1 | 4 |
| December | 2 | 3 |
| December | 3 | 2 |
| December | 4 | 1 |
| December | 5 | 0 |

**Implementation note:** Enforce quota on the backend using a monthly usage record with a unique student/month constraint and transaction locking. Define whether a cancelled approval restores quota; recommended policy is to restore it only when cancelled before the expected return time by an authorized user.

### 3.4 Barcode-Based Gate Scanner

- Generate a unique opaque or signed barcode/QR token per student; do not encode personal details in the code.
- Backend validates token, active account, hostel assignment, current inside/outside state, permission and late-entry approval.
- Determine Entry/Exit from the last valid event, with guard correction allowed only with a reason.
- Record timestamp, guard, hostel, action, decision and reason for every scan.
- Use transaction locking and idempotency protection to prevent duplicate events.

| Field | Illustrative result |
| --- | --- |
| Student | Rahul Kumar |
| Registration number | 123456 |
| Hostel / Room | Hostel 1 / A-204 |
| Action | Entry |
| Decision | Allowed |
| Timestamp | Server-generated |

Use green for allowed, red for blocked and orange for special permission/warning. Guard screens should reveal only information necessary for gate operations.

### 3.5 Hostel Dashboard

- Statistics: total students, inside, outside, on approved leave, expected late returns and pending requests.
- Recent activity: student, room, entry/exit, timestamp, guard and verification result.
- Filters: name, registration number, room, date and event type.

### 3.6 Attendance Management

- Wardens create a date/session, view the roster, mark Present/Absent/On Leave, add remarks and submit.
- Support daily, room-wise and student-wise attendance history.
- Allow authorized correction requests and retain old value, new value, editor, timestamp and reason.
- Download reports and support bulk attendance upload.
- Optional QR attendance; fingerprint-device integration can be added through a supported API/device gateway.

### 3.7 CSV Bulk Student Upload

Suggested columns: `name`, `registration_number`, `email`, `phone`, `hostel_id`, `floor`, `room_number`, `year`, `branch` and `section`.

- Provide a downloadable CSV template and validate file format and required columns.
- Check duplicate registration numbers and verify hostel, floor and room references.
- Show a preview and row-level errors before confirmation.
- Process in background batches; do not load the complete file into application memory.
- Provide import progress, success/failure counts, downloadable failed rows, retry support and import history.
- Make retries idempotent so a batch cannot create duplicate students.

### 3.8 Hostel, Building and Room Management

Use the hierarchy: Hostel → Building → Floor → Room → Bed → Student. Support capacity, available beds, allocation, transfers and allocation history. Prevent allocations beyond room capacity.

## 4. Multi-Hostel Access and Delegation

### 4.1 Multi-Hostel Data Isolation

Each hostel has assigned wardens, guards, coordinators, students, room allocations, attendance, gate events and requests. A Warden may access only their assigned hostel unless explicit additional access is granted. Super Admin and authorized Faculty may have wider access.

### 4.2 Cross-Hostel Data Request

- Requesting Warden selects target hostel, requested data categories and reason.
- Target Warden or authorized Faculty reviews the request.
- On approval, grant only the specified scope for a limited period.
- Automatically expire access and log every access event.

Possible scopes: student list, attendance, entry/exit history, late-entry information, permission requests or dashboard summary.

### 4.3 Temporary Acting Warden

- Primary Warden or Faculty initiates a replacement request.
- Select replacement, hostel, start/end time and reason.
- Authorized Faculty or Super Admin approves.
- Grant time-limited delegated permissions; automatically expire them.
- Preserve the primary Warden assignment; never overwrite permanent ownership.
- Log who requested, approved, received and used delegated access.

Acting Warden access should be limited to operational duties explicitly delegated. It must not include global settings, permanent role assignment or unrelated hostel data.

## 5. Notifications

| Event | Recipients |
| --- | --- |
| Permission submitted | Assigned Student Coordinator |
| Permission approved/rejected | Student |
| Late-entry submitted | Faculty / Student Affairs |
| Late-entry approved | Student, Hostel Main Office and Warden |
| Warden replacement request | Approving authority |
| Replacement approved | Acting Warden |
| Cross-hostel access request | Approving authority |
| Attendance submitted | Authorized administrators |
| CSV import completed | Uploading user |

Use in-app notifications and Firebase Cloud Messaging. Email and WhatsApp can be optional integrations. Generate notifications asynchronously through background jobs so they do not delay core API transactions.

## 6. Suggested Screens

| Role | Main screens |
| --- | --- |
| Super Admin | Global dashboard, hostels, users, roles, registration approvals, CSV imports, reports, gate activity, delegations, audit logs, security settings |
| Faculty | Dashboard, pending/approved/rejected late entries, student directory, coordinator approvals, hostel reports |
| Warden | Hostel dashboard, students, rooms, attendance, permissions, late-entry list, gate history, CSV upload, cross-hostel access, replacement, reports |
| Gate Guard | Scanner, student search, today's expected late entries, recent entries/exits, scan history |
| Coordinator | Dashboard, pending/approved/rejected requests, student information, profile |
| Student | Home, barcode, permissions, late entry, attendance, notifications, profile |

## 7. Recommended Technology Stack

| Layer | Technology |
| --- | --- |
| Mobile application | Flutter |
| Backend | Java Spring Boot |
| Database | PostgreSQL (Neon initially) |
| Authentication | Spring Security + JWT |
| API | REST, versioned under `/api/v1` |
| ORM / migrations | Spring Data JPA / Flyway |
| Push notifications | Firebase Cloud Messaging |
| Cache / coordination | Redis when justified |
| File storage | S3-compatible object storage |
| API documentation | Swagger / OpenAPI |
| Deployment | Docker, Oracle Cloud VPS, Nginx |
| Monitoring | Prometheus + Grafana; centralized logs |

Start with a modular monolith. Avoid premature microservices, Kubernetes or load balancers until measured traffic and availability requirements justify them.

## 8. Database Design

Recommended logical tables:

```text
users, roles, user_roles, hostels, buildings, floors, rooms, beds,
students, student_allocations, student_coordinators,
permissions, late_entry_requests, late_entry_usage,
gate_events, barcode_tokens, attendance_sessions, attendance_records,
guards, warden_assignments, warden_delegations,
cross_hostel_access, notifications, audit_logs, import_jobs, refresh_tokens
```

- Use UUID or BIGINT identifiers consistently and enforce foreign keys and unique constraints.
- Index registration number, hostel ID, student ID and event timestamps.
- Use UTC timestamps internally; configure hostel timezone where needed.
- Retain room-allocation history and important administrative history.
- Use soft deletion for records that must remain auditable.
- Use database transactions for approvals, gate scans and attendance changes.

## 9. API Structure

Base path: `/api/v1`. All endpoints must enforce authentication, role authorization, hostel scope, validation and rate limits.

| Area | Example endpoints |
| --- | --- |
| Authentication | `POST /auth/login` · `POST /auth/refresh` · `POST /auth/logout` · `GET /auth/me` |
| Students | `GET /students/me` · `GET /students/{id}` · `GET /students/me/attendance` |
| Permissions | `POST /permissions` · `GET /permissions/my-requests` · `GET /permissions/pending` · `PATCH /permissions/{id}/approve` |
| Late entry | `POST /late-entries` · `GET /late-entries/today` · `GET /late-entries/pending` · `PATCH /late-entries/{id}/approve` |
| Gate | `POST /gate/scan` · `GET /gate/today/expected-late-entries` · `GET /gate/recent-events` · `GET /gate/search` |
| Attendance | `POST /attendance/sessions` · `POST /attendance/records` · `GET /attendance/hostel` · `POST /attendance/bulk-upload` |
| Hostels | `GET /hostels` · `POST /hostels` · `GET /hostels/{id}/dashboard` |
| Imports | `POST /imports/students` · `GET /imports/{jobId}` · `GET /imports/{jobId}/errors` · `POST /imports/{jobId}/retry` |
| Delegation | `POST /warden/delegations` · `GET /warden/delegations` · `PATCH /warden/delegations/{id}/approve` |
| Cross-hostel | `POST /cross-hostel/access-requests` · `PATCH /cross-hostel/access-requests/{id}/approve` |

## 10. Scalability: 55 Lakh Records

**Important distinction:** 5.5 million stored records is not the same as 5.5 million simultaneous users. Define expected concurrent users, peak scans per second, import frequency, storage growth and retention period before sizing infrastructure.

- Index common search and join columns; inspect query plans and slow-query logs.
- Paginate all large lists; never fetch an entire table for a dashboard.
- Use connection pooling and tune pool size against database limits.
- Batch inserts and asynchronous workers for imports and notifications.
- Partition high-volume gate, attendance and audit tables by month/quarter when volume justifies it.
- Consider read replicas when read traffic warrants them.
- Archive or retain old event data according to an approved retention policy.
- Test backups, recovery and failover rather than assuming they work.

**CSV processing:** stream files, validate in batches, create an import job, process in background, track progress, save failed rows and make retries safe.

**Performance targets:** establish measurable SLOs through load testing. A possible initial target for common APIs is under 300 ms at p95 under the agreed expected load; this is a target, not a guarantee.

A single Oracle VPS and Neon database may be suitable initially, but actual capacity depends on compute, database plan, query patterns, storage, network and concurrency. Benchmark the complete deployment before promising scale.

## 11. Security and Privacy

- HTTPS everywhere; secrets stored outside source control in environment variables or a secrets manager.
- Password hashing with Argon2 or BCrypt; refresh-token rotation and revocation.
- Backend-enforced RBAC and hostel-level authorization on every request.
- API rate limiting, input validation, secure upload validation and SQL-injection protection.
- Audit sensitive actions with actor, action, entity, timestamp, reason and before/after values where appropriate.
- Minimize student data shown to guards and other roles.
- Use encrypted backups and test restoration.
- Define retention, access and incident-response policies for student records.

## 12. Deployment Architecture

```text
Flutter Apps
| HTTPS
v
Nginx Reverse Proxy (Oracle Cloud)
|
v
Spring Boot Modular Backend
|------ PostgreSQL (Neon)
|------ Redis (optional)
|------ Background Workers / Scheduler
|------ Object Storage
|------ Firebase Cloud Messaging
```

- Use separate Development, Staging and Production environments.
- Build and deploy through GitHub-based CI/CD and Docker images.
- Keep production credentials and database access restricted.
- Use health checks, centralized logs, metrics and alerts.
- Configure automated database backups and point-in-time recovery where available.
- Verify backup restoration and document recovery procedures.

## 13. Additional Recommended Features

### 13.1 Student Movement Status

Maintain Inside Hostel, Outside Hostel, On Approved Leave, Expected Late Return and Status Unknown. Derive status from validated gate events and approved requests; provide an audited correction workflow.

### 13.2 Emergency Alerts

Allow authorized staff to send urgent notices to all students, selected hostels/floors, wardens or guards.

### 13.3 Parent Dashboard (Future)

Optional parent account linked to a student, with access limited to that student’s attendance, approved permissions, notices and relevant activity.

### 13.4 Reports and Export

Provide daily/monthly attendance, student-wise reports, gate logs, permission history, late-entry summaries and authorized CSV exports.

### 13.5 Offline Gate Mode (Future)

If introduced, use signed, time-limited cached authorization data and securely synchronize events later. Clearly label offline decisions; they are not equivalent to live server verification.

## 14. Business Rules Summary

| Rule | Expected behavior |
| --- | --- |
| Late-entry limit | Maximum 5 approved requests per calendar month |
| Monthly reset | First day of each calendar month |
| Late-entry approval | Faculty / Student Affairs |
| Late-entry alerts | Student + Hostel Main Office + Warden |
| Permission note | Mandatory |
| Permission approval | Assigned Student Coordinator |
| Coordinator club name | Mandatory |
| Coordinator registration | Super Admin or authorized Faculty approval |
| Gate logging | Every scan, including denied/failed scans |
| Attendance | Warden-managed, with audit trail |
| Bulk registration | CSV with validation and batch processing |
| Cross-hostel access | Explicit, scoped and time-limited approval |
| Warden replacement | Temporary delegated access; preserve primary assignment |
| Audit logging | All sensitive administrative operations |

## 15. Development Roadmap

| Phase | Deliverables |
| --- | --- |
| 1. Foundation | Project setup, database, Spring Boot, Flutter, authentication, roles, hostel setup |
| 2. Student management | Student profiles, room allocation, CSV import, student dashboard |
| 3. Permissions | Permission requests, coordinator approval, late-entry policy, faculty workflow, notifications |
| 4. Gate management | Barcode generation, scanning, entry/exit, expected late-entry list, guard search |
| 5. Warden operations | Dashboard, attendance, reports, cross-hostel access, acting Warden |
| 6. Hardening | JWT rotation, audit logs, indexing, partitioning, background jobs, load and security tests |
| 7. Production | Cloud deployment, monitoring, backup verification, user acceptance testing, release |

## 16. Final Development Principles

- Keep business rules and authorization in Spring Boot; Flutter is a client, not a trusted authority.
- Never expose database credentials or JWT signing keys in the mobile application.
- Use modular code, versioned APIs, migrations and automated tests.
- Enforce hostel-level data isolation on every relevant backend query.
- Use transactions and idempotency for gate scans, approvals and imports.
- Keep temporary access separate from permanent assignments.
- Use pagination, batch processing and background jobs for large workloads.
- Test critical workflows, concurrent quota use, duplicate scans, imports and recovery before production.

> **FINAL GOAL**
>
> Deliver a secure, scalable, multi-hostel management platform that centralizes student management, hostel operations, attendance, permission requests, late-entry approvals and gate security. Design for future institutional expansion without requiring a complete architectural redesign.

## 17. Further Suggestions and Decisions to Finalize

| Decision | Recommended approach |
| --- | --- |
| Late-entry quota restoration | Restore quota only under a defined cancellation policy; record every adjustment. |
| Late-entry timing | Define hostel curfew, grace period, timezone and what counts as late. |
| Permission validity | Define whether one permission allows one exit/return or multiple movements. |
| Gate exception handling | Define manual override authority and mandatory reason. |
| Attendance sessions | Define timing, correction window and who can finalize attendance. |
| Student identity | Decide whether registration numbers are globally unique or unique per institution. |
| Multi-institution expansion | Add `institution_id`/tenant scope from the beginning if serving multiple institutions. |
| Data retention | Set retention periods for gate logs, audit logs, attendance and uploaded documents. |
| Scale targets | Specify concurrent users, scans/second, import size and API availability targets. |
| Privacy | Define which parent, guard, coordinator and warden fields are visible. |

> **Priority recommendation:** build authentication and hostel isolation first, then student/room management, permissions and late-entry, gate scanning, attendance, delegation and reporting. Start as a modular monolith and scale infrastructure based on measured bottlenecks.

---

## Current Repository Setup

Complete **Spring Boot 3.4.3 (Java 21)** modular monolith backend + **PostgreSQL / Neon DDL & Flyway migrations** + **connected Flutter mobile/web frontend** for the Campus Hostel Management System.

### Implemented Components

- **PostgreSQL / Neon Database Schema (`database/`)**:
  - [database/schema.sql](database/schema.sql) — Full 32-table relational schema (`hostels`, `buildings`, `floors`, `rooms`, `beds`, `roles`, `users`, `user_roles`, `user_permissions`, `jwt_signing_keys`, `refresh_tokens`, `login_history`, `students`, `student_allocations`, `student_coordinators`, `guards`, `warden_assignments`, `warden_delegations`, `cross_hostel_access`, `permissions`, `late_entry_requests`, `late_entry_usage`, `barcode_tokens`, `gate_events`, `attendance_sessions`, `attendance_records`, `attendance_corrections`, `notifications`, `audit_logs`, `import_jobs`, `import_job_errors`, `system_settings`) with constraints and 55-lakh-scale composite indexes
  - [database/partitioning_5_5m.sql](database/partitioning_5_5m.sql) — Range partitioning blueprint (`gate_events`, `attendance_records`, `audit_logs`)
  - `backend/src/main/resources/db/migration/V1__init_schema.sql` and `V2__seed_reference_data.sql` — Versioned Flyway migrations

- **Spring Boot REST API (`backend/`)**:
  - Modular packages under `backend/src/main/java/com/campus/hostel/`: `config`, `common`, `security`, `domain`, `repository`, `dto`, `service`, `controller`
  - Key capabilities: JWT authentication + refresh token rotation & reuse detection + `kid`-based key rotation, RBAC + fine-grained `AppPermissionType` toggles, hostel isolation & cover-warden delegation & scoped cross-hostel access with read audit logging, transactional 5/month late-entry quota + emergency override + cancel quota restoration, opaque HMAC-signed gate barcode generation & pessimistic-locked `/api/v1/gate/scan` with idempotency and 2-minute duplicate protection, attendance roll call/CSV bulk upload/reports & CSV export, streaming CSV student bulk import jobs, and OpenAPI/Swagger UI (`/swagger-ui.html`)

- **Connected Flutter Frontend (`frontend/`)**:
  - Preserves the existing UI/UX design system (`AppColors`, `AppGradients`, `AppShadows`, `AppTheme`)
  - [frontend/lib/services/api_client.dart](frontend/lib/services/api_client.dart) — `/api/v1` REST client with serialized JWT refresh-token rotation
  - [frontend/lib/data/api_store.dart](frontend/lib/data/api_store.dart) — Live `ApiStore` extending `MockStore`, connecting login, registration, student pass barcodes, requests, approvals, gate scanning, expected lists, attendance, warden delegation, cross-hostel requests, bulk CSV upload, settings, audit logs, and CSV exports to the Spring Boot API

- **Deployment & Proxy Setup**:
  - [.env.example](.env.example), [docker-compose.yml](docker-compose.yml), and [nginx/nginx.conf](nginx/nginx.conf)

### Running Locally

1. **Configure PostgreSQL / Neon** (copy `.env.example` to `.env` and fill your database credentials + `JWT_SECRET` + `BARCODE_HMAC_SECRET`), or start via Docker:
   ```bash
   docker compose up --build
   ```
2. **Run the Spring Boot API directly**:
   ```bash
   cd backend
   mvn spring-boot:run
   ```
   Or run the backend H2 integration test suite:
   ```bash
   cd backend
   mvn -B -o test
   ```
3. **Run the Flutter app** (defaults to `http://10.0.2.2:8080/api/v1` on Android emulators and `http://localhost:8080/api/v1` elsewhere; override with `API_BASE_URL`, or set `USE_MOCK_STORE=true` for offline demo mode):
   ```bash
   cd frontend
   flutter pub get
   flutter run --dart-define=API_BASE_URL=http://localhost:8080/api/v1
   ```
4. **Seeded Accounts** (password `Password@123`):
   - Student: `21CS101` | Coordinator: `SC-2026-01` | Faculty: `FA-0412` | Warden: `WD-07` | Gate Guard: `GD-03` | Super Admin: `SA-001`
