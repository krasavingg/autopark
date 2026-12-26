DO $$
BEGIN
  IF to_regclass('player_career') IS NULL THEN
    CREATE TABLE player_career (
      player_id uuid PRIMARY KEY REFERENCES players(id) ON DELETE CASCADE,
      state jsonb NOT NULL
    );
    INSERT INTO player_career(player_id,state)
      SELECT id,'{"revision":0,"legacyAllowed":true,"data":{"models":{},"medals":[],"pins":[],"daily":[0,0,0],"weekly":[0,0,0],"day":-1,"week":-1},"ranked":{},"earned":[]}'::jsonb
      FROM players;
  END IF;
END $$;
