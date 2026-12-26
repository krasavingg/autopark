import {Pool} from 'pg';
export const activityModes=['menu','offline','tutorial','ranked','queue','background','unknown'] as const;
export type ActivityMode=typeof activityModes[number];
export const eventKinds=['offline_win','offline_loss','course_start','course_complete','course_leave'] as const;
export type EventKind=typeof eventKinds[number]|'ranked_leave';
export type Activity={mode:ActivityMode;version:string|null};
export interface Analytics {
  pulse(id:string,a:Activity):Promise<void>;
  sample(online:number):Promise<void>;
  event(id:string,operation:string,kind:EventKind):Promise<void>;
  overview():Promise<Record<string,unknown>>;
  players(q:string,offset:number):Promise<{items:unknown[];total:number}>;
  detail(id:string):Promise<unknown>;
}
export class PgAnalytics implements Analytics {
  private nextCleanup=0;
  constructor(private pool:Pool){}
  async sample(online:number){
    await this.pool.query(`INSERT INTO analytics_peaks(day,peak) VALUES((now() AT TIME ZONE 'UTC')::date,$1)
      ON CONFLICT(day) DO UPDATE SET peak=greatest(analytics_peaks.peak,EXCLUDED.peak)`,[online]);
  }
  async pulse(id:string,a:Activity){
    // Use server time; never add a disconnected interval or more than 45 seconds.
    // The background pulse closes the last foreground interval, then accrues zero.
    await this.pool.query(`INSERT INTO player_activity(player_id,day,last_seen,version,mode)
      VALUES($1,(now() AT TIME ZONE 'UTC')::date,now(),$2,$3)
      ON CONFLICT(player_id,day) DO UPDATE SET
      seconds=player_activity.seconds+CASE WHEN player_activity.mode<>'background'
        AND EXCLUDED.last_seen-player_activity.last_seen BETWEEN interval '0 seconds' AND interval '45 seconds'
        THEN floor(extract(epoch from EXCLUDED.last_seen-player_activity.last_seen))::int ELSE 0 END,
      visits=player_activity.visits+CASE WHEN EXCLUDED.mode<>'background' AND
        (player_activity.mode='background' OR EXCLUDED.last_seen-player_activity.last_seen>interval '45 seconds') THEN 1 ELSE 0 END,
      last_seen=EXCLUDED.last_seen,version=coalesce(EXCLUDED.version,player_activity.version),mode=EXCLUDED.mode
      WHERE EXCLUDED.last_seen>=player_activity.last_seen`,[id,a.version,a.mode]);
    if(Date.now()>this.nextCleanup){
      this.nextCleanup=Date.now()+86_400_000;
      await this.pool.query("DELETE FROM player_activity WHERE day < (now() AT TIME ZONE 'UTC')::date-90");
      await this.pool.query("DELETE FROM gameplay_events WHERE at < now()-interval '90 days'");
      await this.pool.query("DELETE FROM analytics_peaks WHERE day < (now() AT TIME ZONE 'UTC')::date-90");
    }
  }
  async event(id:string,operation:string,kind:EventKind){
    await this.pool.query('INSERT INTO gameplay_events(player_id,operation,kind) VALUES($1,$2,$3) ON CONFLICT DO NOTHING',[id,operation,kind]);
  }
  async overview(){
    const {rows:[data]}=await this.pool.query(`WITH t AS (SELECT (now() AT TIME ZONE 'UTC')::date AS today),
      cohort AS (SELECT p.id,(p.created_at AT TIME ZONE 'UTC')::date AS day FROM players p,analytics_meta m
      WHERE p.created_at>=m.started_at AND p.created_at>=now()-interval '30 days'),
      retention AS (SELECT n,
       count(*) FILTER(WHERE c.day+n<t.today)::int AS eligible,
       count(*) FILTER(WHERE c.day+n<t.today AND EXISTS(SELECT 1 FROM player_activity a WHERE a.player_id=c.id AND a.day=c.day+n))::int AS returned
       FROM (VALUES(1),(7)) d(n) CROSS JOIN t LEFT JOIN cohort c ON true GROUP BY n)
      SELECT
      (SELECT count(*)::int FROM players) AS registered,
      (SELECT peak FROM analytics_peaks,t WHERE day=t.today) AS peak_today,
      (SELECT count(*)::int FROM players,t WHERE (created_at AT TIME ZONE 'UTC')::date=t.today) AS new_today,
      (SELECT count(*)::int FROM players WHERE games>0) AS ranked_players,
      (SELECT count(DISTINCT player_id)::int FROM player_activity,t WHERE day=t.today) AS dau,
      (SELECT count(DISTINCT player_id)::int FROM player_activity,t WHERE day>=t.today-6) AS wau,
      (SELECT count(DISTINCT player_id)::int FROM player_activity,t WHERE day>=t.today-29) AS mau,
      (SELECT count(*)::int FROM matches) AS matches_total,
      (SELECT count(*)::int FROM matches,t WHERE (finished_at AT TIME ZONE 'UTC')::date=t.today) AS matches_today,
      (SELECT round(avg(extract(epoch from finished_at-created_at)))::int FROM matches WHERE finished_at>=now()-interval '7 days') AS match_seconds,
      (SELECT round(sum(seconds)::numeric/nullif(sum(visits),0))::int FROM player_activity,t WHERE day>=t.today-6) AS session_seconds,
      (SELECT started_at FROM analytics_meta) AS tracking_since,
      (SELECT json_agg(retention ORDER BY n) FROM retention) AS retention,
      (SELECT json_object_agg(kind,n) FROM (SELECT kind,count(*)::int n FROM gameplay_events WHERE at>=now()-interval '7 days' GROUP BY kind) e) AS events,
      (SELECT json_agg(d ORDER BY day) FROM (SELECT days.day::date::text AS day,
        CASE WHEN days.day::date >= (SELECT (started_at AT TIME ZONE 'UTC')::date FROM analytics_meta) THEN (SELECT count(DISTINCT player_id)::int FROM player_activity WHERE day=days.day::date) ELSE NULL END AS active,
        (SELECT count(*)::int FROM players WHERE (created_at AT TIME ZONE 'UTC')::date=days.day::date) AS new
        FROM t CROSS JOIN generate_series((t.today-13)::timestamp,t.today::timestamp,interval '1 day') days(day)) d) AS daily`);
    return data;
  }
  async players(q:string,offset:number){
    const params=[q,offset];
    const {rows}=await this.pool.query(`SELECT p.id,p.name,p.rating,p.games,p.wins,p.created_at,
      latest.last_seen,latest.version,latest.mode,
      (SELECT coalesce(sum(seconds),0)::float8 FROM player_activity WHERE player_id=p.id) AS seconds,
      (SELECT count(*)::int FROM gameplay_events WHERE player_id=p.id AND kind IN ('offline_win','offline_loss')) AS offline_games
      FROM players p LEFT JOIN LATERAL (SELECT last_seen,version,mode FROM player_activity a WHERE a.player_id=p.id ORDER BY day DESC LIMIT 1) latest ON true
      WHERE strpos(lower(p.name),lower($1))>0 OR $1=''
      ORDER BY latest.last_seen DESC NULLS LAST,p.created_at DESC,p.id LIMIT 50 OFFSET $2`,params);
    const {rows:[count]}=await this.pool.query("SELECT count(*)::int AS total FROM players WHERE strpos(lower(name),lower($1))>0 OR $1=''",[q]);
    return {items:rows,total:count.total};
  }
  async detail(id:string){
    const {rows:[player]}=await this.pool.query('SELECT id,name,rating,games,wins,created_at FROM players WHERE id=$1',[id]);
    if(!player)return null;
    const {rows:activity}=await this.pool.query('SELECT day::text,last_seen,seconds,visits,version,mode FROM player_activity WHERE player_id=$1 ORDER BY day DESC LIMIT 30',[id]);
    const {rows:events}=await this.pool.query('SELECT kind,at FROM gameplay_events WHERE player_id=$1 ORDER BY at DESC LIMIT 30',[id]);
    const {rows:matches}=await this.pool.query(`SELECT m.finished_at,m.rounds,mp.place,mp.rating_delta FROM match_players mp JOIN matches m ON m.id=mp.match_id WHERE mp.player_id=$1 ORDER BY m.finished_at DESC LIMIT 20`,[id]);
    return {player,activity,events,matches};
  }
}
// Explicitly in-memory server for QA. Never used with production PostgreSQL.
export class MemoryAnalytics implements Analytics {
  readonly activity=new Map<string,Activity&{last_seen:string}>();
  readonly events=new Map<string,EventKind>();
  constructor(private profiles:Map<string,{id:string;name:string;rating:number;games:number;wins:number}>){}
  async sample(_online:number){}
  async pulse(id:string,a:Activity){this.activity.set(id,{...a,last_seen:new Date().toISOString()});}
  async event(id:string,op:string,kind:EventKind){this.events.set(id+'/'+op+'/'+kind,kind);}
  async overview(){return {registered:this.profiles.size,dau:this.activity.size,daily:[],retention:[],events:{},tracking_since:null};}
  async players(q:string,offset:number){const rows=[...this.profiles.values()].filter(p=>p.name.toLowerCase().includes(q.toLowerCase())).map(p=>({...p,...this.activity.get(p.id)}));return {items:rows.slice(offset,offset+50),total:rows.length};}
  async detail(id:string){return this.profiles.has(id)?{player:this.profiles.get(id),activity:[],events:[],matches:[]}:null;}
}
