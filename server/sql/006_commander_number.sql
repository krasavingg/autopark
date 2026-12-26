-- Stable, unique display number independent of the authentication UUID.
CREATE SEQUENCE IF NOT EXISTS player_commander_number_seq AS integer;
ALTER TABLE players ADD COLUMN IF NOT EXISTS commander_number integer;
ALTER TABLE players ALTER COLUMN commander_number SET DEFAULT nextval('player_commander_number_seq');
ALTER SEQUENCE player_commander_number_seq OWNED BY players.commander_number;
UPDATE players SET commander_number=nextval('player_commander_number_seq') WHERE commander_number IS NULL;
ALTER TABLE players ALTER COLUMN commander_number SET NOT NULL;
CREATE UNIQUE INDEX IF NOT EXISTS players_commander_number_unique ON players(commander_number);
