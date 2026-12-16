-- V3: Delegation on-behalf-of audit attribution and composite keyset cursor indexes

ALTER TABLE audit_logs ADD COLUMN on_behalf_of_id UUID REFERENCES users(id);
ALTER TABLE audit_logs ADD COLUMN on_behalf_of_name VARCHAR(120);

CREATE INDEX idx_audit_logs_on_behalf ON audit_logs(on_behalf_of_id, created_at DESC);
CREATE INDEX idx_audit_logs_cursor ON audit_logs(created_at DESC, id DESC);
CREATE INDEX idx_gate_events_cursor ON gate_events(scanned_at DESC, id DESC);
CREATE INDEX idx_notifications_cursor ON notifications(created_at DESC, id DESC);
CREATE INDEX idx_students_cursor ON students(name ASC, id ASC);
