CREATE TABLE IF NOT EXISTS players (
  id uuid PRIMARY KEY,
  name varchar(24) NOT NULL,
  rating integer NOT NULL DEFAULT 1000 CHECK(rating >= 0),
  games integer NOT NULL DEFAULT 0,
  wins integer NOT NULL DEFAULT 0,
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE TABLE IF NOT EXISTS player_identities (
  provider text NOT NULL,
  subject text NOT NULL,
  player_id uuid NOT NULL REFERENCES players(id),
  PRIMARY KEY(provider, subject)
);
CREATE TABLE IF NOT EXISTS sessions (
  token_hash char(64) PRIMARY KEY,
  player_id uuid NOT NULL REFERENCES players(id) ON DELETE CASCADE,
  expires_at timestamptz NOT NULL
);
CREATE INDEX IF NOT EXISTS sessions_expires_idx ON sessions(expires_at);
-- The current session table contains guest logins only. Preserve existing
-- accounts without reviving expired tokens. A revoked token must stay deleted.
UPDATE sessions SET expires_at='infinity' WHERE expires_at>now() AND isfinite(expires_at);
CREATE TABLE IF NOT EXISTS matches (
  id uuid PRIMARY KEY, rules_version text NOT NULL,
  created_at timestamptz NOT NULL, finished_at timestamptz NOT NULL,
  rounds integer NOT NULL, standings jsonb NOT NULL
);
CREATE TABLE IF NOT EXISTS match_players (
  match_id uuid NOT NULL REFERENCES matches(id),
  player_id uuid NOT NULL REFERENCES players(id),
  place integer NOT NULL CHECK(place BETWEEN 1 AND 4),
  rating_delta integer NOT NULL,
  PRIMARY KEY(match_id, player_id)
);
CREATE INDEX IF NOT EXISTS player_history_idx ON match_players(player_id);
CREATE INDEX IF NOT EXISTS players_rating_idx ON players(rating DESC, id);
