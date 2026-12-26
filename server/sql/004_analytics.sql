-- Only pseudonymous account IDs and gameplay activity. No tokens, chat or device identifiers.
CREATE TABLE IF NOT EXISTS analytics_meta (
  id boolean PRIMARY KEY DEFAULT true CHECK(id),
  started_at timestamptz NOT NULL DEFAULT now()
);
INSERT INTO analytics_meta(id) VALUES(true) ON CONFLICT DO NOTHING;
CREATE TABLE IF NOT EXISTS player_activity (
  player_id uuid NOT NULL REFERENCES players(id) ON DELETE CASCADE,
  day date NOT NULL,
  last_seen timestamptz NOT NULL,
  seconds integer NOT NULL DEFAULT 0,
  visits integer NOT NULL DEFAULT 1,
  version varchar(32),
  mode varchar(16) NOT NULL,
  PRIMARY KEY(player_id,day)
);
CREATE INDEX IF NOT EXISTS player_activity_day ON player_activity(day,player_id);
CREATE TABLE IF NOT EXISTS gameplay_events (
  player_id uuid NOT NULL REFERENCES players(id) ON DELETE CASCADE,
  operation varchar(80) NOT NULL,
  kind varchar(24) NOT NULL CHECK(kind IN ('offline_win','offline_loss','course_start','course_complete','course_leave','ranked_leave')),
  at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY(player_id,operation,kind)
);
CREATE INDEX IF NOT EXISTS gameplay_events_day ON gameplay_events(at);

CREATE TABLE IF NOT EXISTS analytics_peaks (day date PRIMARY KEY,peak integer NOT NULL CHECK(peak>=0));
