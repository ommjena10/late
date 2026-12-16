-- Reference roles & default global policy settings

INSERT INTO roles (name, description) VALUES
    ('SUPER_ADMIN', 'System-wide administrator with security, hostel, role and audit control'),
    ('STUDENT_AFFAIRS', 'Admin / Faculty / Student Affairs approving late entries and registrations'),
    ('HOSTEL_WARDEN', 'Hostel warden managing students, rooms, attendance and cross-hostel requests'),
    ('STUDENT_COORDINATOR', 'Club/hostel student coordinator reviewing permission, leave and outing requests'),
    ('GATE_GUARD', 'Gate scanner operator verifying student barcodes and expected late entries'),
    ('STUDENT', 'Hostel resident submitting permissions, late entries and viewing attendance');

INSERT INTO system_settings (
    id,
    late_entry_monthly_limit,
    curfew_hour,
    curfew_minute,
    grace_minutes,
    push_notifications_enabled,
    maintenance_mode
) VALUES (1, 5, 22, 0, 10, TRUE, FALSE);
