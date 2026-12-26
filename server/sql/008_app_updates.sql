CREATE TABLE IF NOT EXISTS app_update_settings(
  singleton boolean PRIMARY KEY DEFAULT true CHECK(singleton),
  policy jsonb NOT NULL
);
ALTER TABLE push_devices ADD COLUMN IF NOT EXISTS release_channel text NOT NULL DEFAULT 'unknown';
ALTER TABLE push_devices ADD COLUMN IF NOT EXISTS version_code integer NOT NULL DEFAULT 0;
CREATE UNIQUE INDEX IF NOT EXISTS notifications_update_once
  ON notifications(owner,target) WHERE target LIKE 'app-update:%';
