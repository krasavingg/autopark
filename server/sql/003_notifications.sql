CREATE TABLE IF NOT EXISTS notifications(
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(), owner uuid NOT NULL REFERENCES players(id) ON DELETE CASCADE,
  kind text NOT NULL CHECK(kind IN ('friend_request','friend_accepted','direct_message','party_invite','system','game')),
  title text NOT NULL CHECK(char_length(title)<=120), body text NOT NULL CHECK(char_length(body)<=500),
  target text NOT NULL DEFAULT '', created_at timestamptz NOT NULL DEFAULT now(),
  read_at timestamptz, expires_at timestamptz, push_due timestamptz DEFAULT now()
);
CREATE INDEX IF NOT EXISTS notifications_owner ON notifications(owner,created_at DESC);
CREATE INDEX IF NOT EXISTS notifications_push ON notifications(push_due) WHERE push_due IS NOT NULL;
CREATE TABLE IF NOT EXISTS push_devices(
  installation text PRIMARY KEY, owner uuid NOT NULL REFERENCES players(id) ON DELETE CASCADE,
  token text UNIQUE NOT NULL, social boolean NOT NULL, system boolean NOT NULL, updated_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS push_devices_owner ON push_devices(owner);
