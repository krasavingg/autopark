CREATE TABLE IF NOT EXISTS player_safety (
  player_id uuid PRIMARY KEY REFERENCES players(id) ON DELETE CASCADE,
  terms_version integer NOT NULL DEFAULT 0,
  recovery_hash char(64) UNIQUE,
  muted boolean NOT NULL DEFAULT false
);
CREATE TABLE IF NOT EXISTS player_blocks (
  owner uuid REFERENCES players(id) ON DELETE CASCADE,
  target uuid REFERENCES players(id) ON DELETE CASCADE,
  PRIMARY KEY(owner,target), CHECK(owner<>target)
);
CREATE TABLE IF NOT EXISTS player_reports (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  reporter uuid NOT NULL REFERENCES players(id) ON DELETE CASCADE,
  target uuid NOT NULL REFERENCES players(id) ON DELETE CASCADE,
  kind text NOT NULL CHECK(kind IN ('name','direct','match')),
  evidence text NOT NULL CHECK(char_length(evidence)<=500),
  created_at timestamptz NOT NULL DEFAULT now(),
  resolved_at timestamptz,
  CHECK(reporter<>target)
);
CREATE INDEX IF NOT EXISTS player_reports_pending ON player_reports(created_at) WHERE resolved_at IS NULL;
DELETE FROM player_reports WHERE resolved_at < now()-interval '90 days';
