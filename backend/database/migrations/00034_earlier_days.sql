-- +goose Up
-- Sacco administrators correct earlier days from the app (collection/late.go,
-- collection/reassign.go): enter a missed intake, sale, spoilage or transfer
-- up to 31 days back for any collector, and move records saved on the wrong
-- collector's account. Until now only DairyGo support could, from the
-- platform console. Both are permissions, so the console can give them to
-- any role or take them away.
INSERT INTO permissions (name, description, created_at, updated_at)
SELECT p.name, p.description, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP
FROM (VALUES
    ('milk.records.late', 'Allows entering a missed intake, sale, spoilage or transfer for an earlier day (up to 31 days back) for any collector, with a reason'),
    ('milk.records.move', 'Allows moving records saved on the wrong collector''s account to the collector who made them (up to 31 days back), with a reason')
) AS p(name, description)
WHERE NOT EXISTS (SELECT 1 FROM permissions WHERE permissions.name = p.name);

INSERT INTO role_permissions (role_id, permission_name, created_at)
SELECT g.role_id, g.name, CURRENT_TIMESTAMP
FROM (VALUES (1, 'milk.records.late'), (1, 'milk.records.move')) AS g(role_id, name)
WHERE EXISTS (SELECT 1 FROM roles WHERE id = g.role_id)
  AND NOT EXISTS (SELECT 1 FROM role_permissions r WHERE r.role_id = g.role_id AND r.permission_name = g.name);

-- The daily recording SMS (dashboard/recording.go): who gets it, the hour it
-- goes, and the last day it went (so a restart never sends it twice).
ALTER TABLE sacco_settings ADD COLUMN IF NOT EXISTS recording_sms_phones TEXT NULL;
ALTER TABLE sacco_settings ADD COLUMN IF NOT EXISTS recording_sms_hour INT NOT NULL DEFAULT 11;
ALTER TABLE sacco_settings ADD COLUMN IF NOT EXISTS recording_sms_sent_on DATE NULL;
ALTER TABLE sacco_settings DROP CONSTRAINT IF EXISTS ck_sacco_settings_recording_sms_hour;
ALTER TABLE sacco_settings ADD CONSTRAINT ck_sacco_settings_recording_sms_hour CHECK (recording_sms_hour BETWEEN 0 AND 23);

-- +goose Down
ALTER TABLE sacco_settings DROP CONSTRAINT IF EXISTS ck_sacco_settings_recording_sms_hour;
ALTER TABLE sacco_settings DROP COLUMN IF EXISTS recording_sms_sent_on;
ALTER TABLE sacco_settings DROP COLUMN IF EXISTS recording_sms_hour;
ALTER TABLE sacco_settings DROP COLUMN IF EXISTS recording_sms_phones;
DELETE FROM role_permissions WHERE permission_name IN ('milk.records.late', 'milk.records.move');
DELETE FROM permissions WHERE name IN ('milk.records.late', 'milk.records.move');
