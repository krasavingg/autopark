import {randomUUID,randomBytes,createHash} from 'node:crypto';
import {readFile} from 'node:fs/promises';
import {resolve} from 'node:path';
import {Pool} from 'pg';
import {Rated} from './game/rating';
import {RULES_VERSION} from './game/catalog';
export interface Profile {id:string;name:string;rating:number;games:number;wins:number}
export interface RankedProfile extends Profile {place:number|null}
export interface Completed {id:string;createdAt:number;finishedAt:number;rounds:number;standings:Rated[]}
type Contact=Pick<Profile,'id'|'name'|'rating'>&{note?:string};
export interface DirectMessage {id:string;sender:string;text:string;at:number}
export interface Social {friends:Contact[];incoming:Contact[];outgoing:Contact[];recent:Contact[]}
const nameKey=(name:string)=>name.normalize('NFKC').trim().replace(/\s+/gu,' ').toLowerCase();
const contact=({id,name,rating}:Profile)=>({id,name,rating});
export interface Store {
  social(id:string):Promise<Social>;
  areFriends(id:string,target:string):Promise<boolean>;
  setNote(id:string,target:string,note:string):Promise<boolean>;
  directHistory(id:string,target:string):Promise<DirectMessage[]|null>;
  directSend(id:string,target:string,text:string):Promise<DirectMessage|null>;
  friend(id:string,name:string,remove:boolean,target?:string):Promise<string>;
  init():Promise<void>;close():Promise<void>;
  guest(name:string,signupKey?:string):Promise<{token:string;profile:Profile}>;
  rename(id:string,previous:string,name:string):Promise<Profile|null>;
  authenticate(token:string):Promise<Profile|null>;profile(id:string):Promise<Profile|null>;
  leaderboard():Promise<Profile[]>;rank(id:string):Promise<RankedProfile|null>;history(id:string):Promise<unknown[]>;
  complete(match:Completed):Promise<void>;
}
export const STORE=Symbol('STORE');
const hash=(token:string)=>createHash('sha256').update(token).digest('hex');
// Replaying a lost signup response from the same installation must not create
// a second player. Treat this one-time random secret just like a bearer token.
function newToken(signupKey?:string){
  if(signupKey===undefined)return randomBytes(32).toString('base64url');
  if(!/^[a-f0-9]{64}$/.test(signupKey))throw Error('BAD_SIGNUP_KEY');
  return createHash('sha256').update('tankobattler/signup/v1/').update(signupKey).digest('base64url');
}
export function nickname(value:unknown):string|null {
  if(typeof value!=='string')return null;
  const name=value.trim();
  if([...name].length<2||[...name].length>24||/[\p{Cc}\p{Cf}\p{Zl}\p{Zp}]/u.test(name)||name.toLowerCase()==='командир')return null;
  return name;
}
const validToken=(token:string)=>/^[a-zA-Z0-9_-]{43}$/.test(token);
const fields='id,name,rating,games,wins';
const LEADERBOARD_LIMIT=50;
const compareRanking=(a:Profile,b:Profile)=>b.rating-a.rating||(a.id<b.id?-1:a.id>b.id?1:0);
export class PgStore implements Store{
  private pool:Pool;
  constructor(url:string){this.pool=new Pool({connectionString:url,max:5,connectionTimeoutMillis:5000,idleTimeoutMillis:10000});}
  async init(){
    await this.pool.query(await readFile(resolve(process.cwd(),'sql/001_init.sql'),'utf8'));
    const db=await this.pool.connect();
    try{
      await db.query('BEGIN');
      await db.query('ALTER TABLE players ADD COLUMN IF NOT EXISTS name_key text');
      const pending=await db.query('SELECT id,name FROM players WHERE name_key IS NULL ORDER BY created_at,id');
      if(pending.rowCount){
        const used=new Set((await db.query('SELECT name_key FROM players WHERE name_key IS NOT NULL')).rows.map(r=>r.name_key));
        const reserved=new Set(pending.rows.map(r=>nameKey(r.name)));
        for(const row of pending.rows){
          let name=row.name;
          if(used.has(nameKey(name))){
            let n=1;
            do{
              const suffix='_'+(++n);
              name=Array.from<string>(row.name).slice(0,24-suffix.length).join('')+suffix;
            }while(used.has(nameKey(name))||reserved.has(nameKey(name)));
          }
          used.add(nameKey(name));
          await db.query('UPDATE players SET name=$2,name_key=$3 WHERE id=$1',[row.id,name,nameKey(name)]);
        }
      }
      await db.query('ALTER TABLE players ALTER COLUMN name_key SET NOT NULL');
      await db.query('CREATE UNIQUE INDEX IF NOT EXISTS players_unique_name ON players(name_key)');
      await db.query(`CREATE TABLE IF NOT EXISTS friends(
        sender uuid REFERENCES players(id) ON DELETE CASCADE,
        recipient uuid REFERENCES players(id) ON DELETE CASCADE,
        PRIMARY KEY(sender,recipient), CHECK(sender<>recipient))`);
      await db.query('CREATE INDEX IF NOT EXISTS friends_incoming ON friends(recipient)');
      await db.query(`CREATE TABLE IF NOT EXISTS friend_notes(
        owner uuid REFERENCES players(id) ON DELETE CASCADE,
        target uuid REFERENCES players(id) ON DELETE CASCADE,
        note text NOT NULL CHECK(char_length(note)<=100),PRIMARY KEY(owner,target))`);
      await db.query(`CREATE TABLE IF NOT EXISTS direct_messages(
        id uuid PRIMARY KEY,sender uuid REFERENCES players(id) ON DELETE CASCADE,
        recipient uuid REFERENCES players(id) ON DELETE CASCADE,
        body text NOT NULL CHECK(char_length(body)<=160),created_at timestamptz NOT NULL DEFAULT now())`);
      await db.query('CREATE INDEX IF NOT EXISTS direct_messages_pair ON direct_messages(sender,recipient,created_at DESC)');
      await db.query('COMMIT');
    }catch(e){await db.query('ROLLBACK');throw e;}finally{db.release();}
  }
  async friend(id:string,name:string,remove:boolean,target?:string){
    const who=await this.pool.query('SELECT id FROM players WHERE name_key=$1',[nameKey(name)]);
    const other=who.rows[0]?.id;
    if(!other||(target&&other!==target))return 'NOT_FOUND';
    if(other===id)return 'SELF';
    if(remove)await this.pool.query('DELETE FROM friends WHERE (sender=$1 AND recipient=$2) OR (sender=$2 AND recipient=$1)',[id,other]);
    else await this.pool.query('INSERT INTO friends(sender,recipient) VALUES($1,$2) ON CONFLICT DO NOTHING',[id,other]);
    return 'OK';
  }
  async areFriends(id:string,target:string){
    if(!/^[a-f0-9]{8}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{12}$/i.test(target)||id===target)return false;
    return (await this.pool.query('SELECT 1 FROM friends a JOIN friends b ON a.sender=b.recipient AND a.recipient=b.sender WHERE a.sender=$1 AND a.recipient=$2',[id,target])).rowCount===1;
  }
  async setNote(id:string,target:string,note:string){
    if(!await this.areFriends(id,target))return false;
    await this.pool.query('INSERT INTO friend_notes(owner,target,note) VALUES($1,$2,$3) ON CONFLICT(owner,target) DO UPDATE SET note=excluded.note',[id,target,note]);return true;
  }
  async directHistory(id:string,target:string){
    if(!await this.areFriends(id,target))return null;
    const result=await this.pool.query<DirectMessage>('SELECT id,sender,body AS text, (extract(epoch from created_at)*1000)::float8 AS at FROM direct_messages WHERE (sender=$1 AND recipient=$2) OR (sender=$2 AND recipient=$1) ORDER BY created_at DESC,id DESC LIMIT 50',[id,target]);
    return result.rows.reverse();
  }
  async directSend(id:string,target:string,text:string){
    if(!await this.areFriends(id,target))return null;
    const row=await this.pool.query<DirectMessage>('INSERT INTO direct_messages(id,sender,recipient,body) VALUES($1,$2,$3,$4) RETURNING id,sender,body AS text,(extract(epoch from created_at)*1000)::float8 AS at',[randomUUID(),id,target,text]);
    return row.rows[0];
  }
  async social(id:string){
    const result:Social={friends:[],incoming:[],outgoing:[],recent:[]};
    const edges=await this.pool.query(`SELECT p.id,p.name,p.rating,bool_or(f.sender=$1) AS sent,bool_or(f.recipient=$1) AS received
      FROM friends f JOIN players p ON p.id=CASE WHEN f.sender=$1 THEN f.recipient ELSE f.sender END
      WHERE f.sender=$1 OR f.recipient=$1 GROUP BY p.id ORDER BY p.name`,[id]);
    for(const r of edges.rows) result[r.sent?(r.received?'friends':'outgoing'):'incoming'].push(contact(r));
    const notes=await this.pool.query('SELECT target,note FROM friend_notes WHERE owner=$1',[id]);
    for(const f of result.friends)f.note=notes.rows.find(n=>n.target===f.id)?.note??'';
    result.recent=(await this.pool.query(`SELECT p.id,p.name,p.rating FROM match_players a
      JOIN matches m ON m.id=a.match_id JOIN match_players b ON b.match_id=m.id
      JOIN players p ON p.id=b.player_id WHERE a.player_id=$1 AND p.id<>$1
      GROUP BY p.id ORDER BY max(m.finished_at) DESC,p.name LIMIT 20`,[id])).rows;
    return result;
  }
  async close(){await this.pool.end();}
  async guest(name:string,signupKey?:string){
    const id=randomUUID(),token=newToken(signupKey),db=await this.pool.connect();
    try{await db.query('BEGIN');
      const p=await db.query<Profile>('INSERT INTO players(id,name,name_key) VALUES($1,$2,$3) RETURNING '+fields,[id,name,nameKey(name)]);
      await db.query('INSERT INTO sessions(token_hash,player_id,expires_at) VALUES($1,$2,$3)',[hash(token),id,'infinity']);
      await db.query('COMMIT');return {token,profile:p.rows[0]};
    }catch(e){
      await db.query('ROLLBACK');
      if(signupKey&&(e as {code?:string}).code==='23505'){
        // A concurrent request won the unique session constraint. The rollback
        // above also undoes our INSERT into players. Reuse this connection.
        const existing=await db.query<Profile>('SELECT p.id,p.name,p.rating,p.games,p.wins FROM sessions s JOIN players p ON p.id=s.player_id WHERE s.token_hash=$1 AND s.expires_at>now()',[hash(token)]);
        if(existing.rows[0])return {token,profile:existing.rows[0]};
      }
      if((e as {constraint?:string}).constraint==="players_unique_name")throw Error("NAME_TAKEN");
      throw e;
    }finally{db.release();}
  }
  async rename(id:string,previous:string,name:string){
    if(nickname(name)!==name)return null;
    const updated=await this.pool.query<Profile>('UPDATE players SET name=$3,name_key=$4 WHERE id=$1 AND name=$2 RETURNING '+fields,[id,previous,name,nameKey(name)]).catch(e=>{
      if(e.constraint==='players_unique_name')throw Error('NAME_TAKEN');
      throw e;
    });
    return updated.rows[0]??null;
  }
  async authenticate(token:string){
    if(!validToken(token))return null;
    const p=await this.pool.query<Profile>('SELECT p.id,p.name,p.rating,p.games,p.wins FROM sessions s JOIN players p ON p.id=s.player_id WHERE s.token_hash=$1 AND s.expires_at>now()',[hash(token)]);
    return p.rows[0]??null;
  }
  async profile(id:string){const p=await this.pool.query<Profile>('SELECT '+fields+' FROM players WHERE id=$1',[id]);return p.rows[0]??null;}
  async leaderboard(){return (await this.pool.query<Profile>('SELECT '+fields+' FROM players WHERE games>0 ORDER BY rating DESC,id LIMIT $1',[LEADERBOARD_LIMIT])).rows;}
  async rank(id:string){
    const p=await this.pool.query<RankedProfile>(
      'SELECT p.id,p.name,p.rating,p.games,p.wins, CASE WHEN p.games>0 THEN (SELECT count(*)::int+1 FROM players r WHERE r.games>0 AND (r.rating>p.rating OR (r.rating=p.rating AND r.id<p.id))) ELSE NULL END AS place FROM players p WHERE p.id=$1',[id]);
    return p.rows[0]??null;
  }
  async history(id:string){
    return (await this.pool.query('SELECT m.id,m.finished_at,m.rounds,mp.place,mp.rating_delta,m.standings FROM match_players mp JOIN matches m ON m.id=mp.match_id WHERE mp.player_id=$1 ORDER BY m.finished_at DESC LIMIT 20',[id])).rows;
  }
  async complete(m:Completed){
    const db=await this.pool.connect();
    try{await db.query('BEGIN');
      const inserted=await db.query('INSERT INTO matches(id,rules_version,created_at,finished_at,rounds,standings) VALUES($1,$2,$3,$4,$5,$6) ON CONFLICT DO NOTHING RETURNING id',[m.id,RULES_VERSION,new Date(m.createdAt),new Date(m.finishedAt),m.rounds,JSON.stringify(m.standings)]);
      if(inserted.rowCount)for(const p of m.standings.filter(p=>!p.bot).sort((a,b)=>a.id.localeCompare(b.id))){
        await db.query('INSERT INTO match_players(match_id,player_id,place,rating_delta) VALUES($1,$2,$3,$4)',[m.id,p.id,p.place,p.delta]);
        await db.query('UPDATE players SET rating=GREATEST(0,rating+$2),games=games+1,wins=wins+$3 WHERE id=$1',[p.id,p.delta,Number(p.place===1)]);
      }
      await db.query('COMMIT');
    }catch(e){await db.query('ROLLBACK');throw e;}finally{db.release();}
  }
}
/** Explicitly selected by tests; never a silent database fallback. */
export class MemoryStore implements Store{
  players=new Map<string,Profile>();sessions=new Map<string,{id:string;expires:number}>();matches=new Map<string,Completed>();
  async init(){} async close(){}
  private edges=new Set<string>();
  private notes=new Map<string,string>();
  private messages:(DirectMessage&{recipient:string})[]=[];
  async areFriends(id:string,target:string){return this.edges.has(id+target)&&this.edges.has(target+id);}
  async setNote(id:string,target:string,note:string){if(!await this.areFriends(id,target))return false;this.notes.set(id+target,note);return true;}
  async directHistory(id:string,target:string){
    if(!await this.areFriends(id,target))return null;
    return this.messages.filter(m=>(m.sender===id&&m.recipient===target)||(m.sender===target&&m.recipient===id)).slice(-50).map(({recipient,...m})=>m);
  }
  async directSend(id:string,target:string,text:string){
    if(!await this.areFriends(id,target))return null;
    const m={id:randomUUID(),sender:id,text,at:Date.now()};
    this.messages.push({...m,recipient:target});return m;
  }
  async friend(id:string,name:string,remove:boolean,target?:string){
    const other=[...this.players.values()].find(p=>nameKey(p.name)===nameKey(name))?.id;
    if(!other||(target&&other!==target))return 'NOT_FOUND';
    if(other===id)return 'SELF';
    if(remove){this.edges.delete(id+other);this.edges.delete(other+id);}
    else this.edges.add(id+other);
    return 'OK';
  }
  async social(id:string){
    const result:Social={friends:[],incoming:[],outgoing:[],recent:[]};
    for(const p of this.players.values()){
      const sent=this.edges.has(id+p.id),received=this.edges.has(p.id+id);
      if(sent||received)result[sent?(received?'friends':'outgoing'):'incoming'].push(contact(p));
    }
    for(const f of result.friends)f.note=this.notes.get(id+f.id)??'';
    const seen=new Set([id]);
    for(const m of await this.history(id))for(const r of m.standings){
      const p=this.players.get(r.id);
      if(p&&!seen.has(p.id)&&result.recent.length<20){seen.add(p.id);result.recent.push(contact(p));}
    }
    return result;
  }
  async guest(name:string,signupKey?:string){
    const p={id:randomUUID(),name,rating:1000,games:0,wins:0},token=newToken(signupKey);
    if(signupKey){
      const session=this.sessions.get(hash(token));
      if(session){
        const existing=this.players.get(session.id);
        if(!existing||session.expires<=Date.now())throw Error('EXPIRED_SESSION');
        return {token,profile:{...existing}};
      }
    }
    if([...this.players.values()].some(q=>nameKey(q.name)===nameKey(name)))throw Error("NAME_TAKEN");
    this.players.set(p.id,p);this.sessions.set(hash(token),{id:p.id,expires:Infinity});return {token,profile:{...p}};
  }
  async rename(id:string,previous:string,name:string){
    const player=this.players.get(id);
    if(!player||player.name!==previous||nickname(name)!==name)return null;
    if([...this.players.values()].some(q=>q.id!==id&&nameKey(q.name)===nameKey(name)))throw Error("NAME_TAKEN");
    player.name=name;return {...player};
  }
  async authenticate(token:string){const s=this.sessions.get(hash(token));return s&&s.expires>Date.now()?this.profile(s.id):null;}
  async profile(id:string){const p=this.players.get(id);return p?{...p}:null;}
  async leaderboard(){return [...this.players.values()].filter(p=>p.games>0).sort(compareRanking).slice(0,LEADERBOARD_LIMIT).map(p=>({...p}));}
  async rank(id:string){
    const p=this.players.get(id);if(!p)return null;
    const place=p.games>0?1+[...this.players.values()].filter(r=>r.games>0&&compareRanking(r,p)<0).length:null;
    return {...p,place};
  }
  async history(id:string){return [...this.matches.values()].filter(m=>m.standings.some(p=>p.id===id)).reverse().slice(0,20);}
  async complete(m:Completed){
    if(this.matches.has(m.id))return;this.matches.set(m.id,m);
    for(const r of m.standings.filter(p=>!p.bot)){const p=this.players.get(r.id);if(p){p.rating=Math.max(0,p.rating+r.delta);p.games++;p.wins+=Number(r.place===1);}}
  }
}
