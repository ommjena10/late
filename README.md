# Hostel Management & Late-Entry System

Backend foundation (Spring Boot + PostgreSQL on Neon) for the Hostel Management mobile app.

## Current Scope (Initial Setup & Domain Entities)

- **Spring Boot 3.4 (Java 21)** project initialized in `backend/`
- **Neon PostgreSQL Schema** in [schema.sql](database/schema.sql)
- **JPA Entity Models & Enums** in `backend/src/main/java/com/campus/hostel/entity/`:
  - `Student` — Student ID/barcode (`regd_no`), `residence_type` (`HOSTELLER` / `DAY_SCHOLAR`), hostel, room, department, strike count, flag status (`is_flagged` / `flag_reason` when > 5 late entries/year)
  - `AppUser` — Staff & student accounts with RBAC roles (`SUPER_ADMIN`, `STUDENT_AFFAIRS`, `HOSTEL_WARDEN`, `STUDENT_COORDINATOR`, `GATE_GUARD`, `STUDENT`), coordinator `club_name` & approval status
  - `Hostel` — Hostel blocks (`hostel_no`, `hostel_type`, `curfew_time` defaulting to `21:05:00`)
  - `LatePermission` — Student late-entry requests (with `student_note`) and coordinator/faculty approvals
  - `GateLog` — Gate scan records (`APPROVED_LATE`, `UNAPPROVED_LATE`, `REJECTED_DAY_SCHOLAR`) and warden review notes
  - `LateEntryAlert` — Alerts targeted to `WARDEN` and `MAIN_OFFICE`
  - `JwtSigningKey` — Rotatable JWT signing keys
  - `SystemAuditLog` — Audit trail for administrative actions

## Running Locally

Set your Neon PostgreSQL environment variables (`NEON_HOST`, `NEON_DB`, `NEON_USER`, `NEON_PASSWORD`) and run:

```bash
cd backend
mvn spring-boot:run
```
