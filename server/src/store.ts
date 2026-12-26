import {randomUUID,randomBytes,createHash} from 'node:crypto';
import {readFile} from 'node:fs/promises';
import {resolve} from 'node:path';
import {Pool} from 'pg';
import {Analytics,PgAnalytics,MemoryAnalytics} from './analytics';
import {Rated} from './game/rating';
import {RULES_VERSION} from './game/catalog';
import {nickname,maskedNickname,publicName} from './moderation';
import {SafetyState,Report,ReportKind,TERMS_VERSION,uuid,recoveryCode,recoveryHash,validRecovery} from './safety';
import {CareerState,MatchGoals,emptyCareer,mergeCareer,applyMatchCareer} from './career';
export {nickname} from './moderation';
import {FriendChange,GameNotice,NoticeDraft,PendingPush,PushDevice} from './notification-types';
import {UpdatePolicy,StoreChannel,emptyUpdatePolicy,parseUpdatePolicy,updateNoticeTarget,STORE_NAMES} from './updates';
export interface Profile {id:string;name:string;rating:number;games:number;wins:number;renameRequired?:boolean}
type StoredProfile=Profile&{commander_number:number};
export interface RankedProfile extends Profile {place:number|null}
export interface Completed {id:string;createdAt:number;finishedAt:number;rounds:number;standings:Rated[];career?:Record<string,MatchGoals>}
type Contact=Pick<Profile,'id'|'name'|'rating'>&{note?:string};
export interface DirectMessage {id:string;sender:string;text:string;at:number}
export interface Social {friends:Contact[];incoming:Contact[];outgoing:Contact[];recent:Contact[]}
const nameKey=(name:string)=>name.normalize('NFKC').trim().replace(/\s+/gu,' ').toLowerCase();
const contact=({id,name,rating,commander_number}:StoredProfile)=>({id,name:publicName(name,commander_number),rating});
const safeProfile=<T extends Profile>(p:T&{commander_number?:number}):T=>{
  const {commander_number,...profile}=p;
  return (nickname(p.name)?profile:{...profile,name:maskedNickname(commander_number),renameRequired:true}) as T;
};
const renameNotice={kind:'system' as const,title:'Необходимо сменить позывной',body:'Ваш позывной нарушает правила игры. Выберите новый. Рейтинг и прогресс сохранятся.',target:'nickname-policy-v1'};
const safeStandings=(rows:Rated[],profiles:Map<string,StoredProfile>)=>rows.map(p=>{
  if(p.bot)return p;
  const current=profiles.get(p.id);
  // Previously masked historical entries may refer to a now-restored nickname.
  const name=nickname(p.name)?p.name:(current&&nickname(current.name)?current.name:maskedNickname(current?.commander_number));
  return {...p,name};
});
export interface Store {
  analytics:Analytics;
  updatePolicy():Promise<UpdatePolicy>;
  setUpdatePolicy(policy:UpdatePolicy):Promise<void>;
  announceUpdate(channel:StoreChannel,code:number,version:string):Promise<number>;
  safety(id:string):Promise<SafetyState>;
  acceptTerms(id:string):Promise<void>;
  issueRecovery(id:string):Promise<string>;
  findRecovery(code:string):Promise<string|null>;
  recover(code:string):Promise<{token:string;profile:Profile}|null>;
  deleteAccount(id:string):Promise<boolean>;
  blocked(a:string,b:string):Promise<boolean>;
  setBlock(owner:string,target:string,block:boolean):Promise<boolean>;
  report(reporter:string,target:string,kind:ReportKind,evidence:string):Promise<boolean>;
  reportDirect(reporter:string,target:string,message:string):Promise<boolean>;
  pendingReports():Promise<Report[]>;
  moderate(id:string,action:'resolve'|'mute'|'unmute'|'remove'|'rename'):Promise<boolean>;
  social(id:string):Promise<Social>;
  changeFriend(id:string,name:string,remove:boolean,target?:string):Promise<FriendChange>;
  addNotice(owner:string,notice:NoticeDraft):Promise<GameNotice>;
  notices(owner:string):Promise<{items:GameNotice[];unread:number}>;
  readNotices(owner:string,id?:string):Promise<void>;
  putDevice(owner:string,device:PushDevice):Promise<void>;
  devices(owner:string):Promise<PushDevice[]>;
  pendingPush(limit:number):Promise<PendingPush[]>;
  finishPush(id:string,retry:boolean):Promise<void>;
  dropDevice(token:string):Promise<void>;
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
  career(id:string):Promise<CareerState>;
  syncCareer(id:string,data:unknown,base:unknown):Promise<CareerState>;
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
const validToken=(token:string)=>/^[a-zA-Z0-9_-]{43}$/.test(token);
const fields='id,name,rating,games,wins,commander_number';
const noticeFields='id,kind,title,body,target,(extract(epoch from created_at)*1000)::float8 AS at,(read_at IS NOT NULL) AS read,(extract(epoch from expires_at)*1000)::float8 AS expires';
const LEADERBOARD_LIMIT=50;
// Established competitors rank before provisional profiles, regardless of rating.
const compareRanking=(a:Profile,b:Profile)=>Number(b.games>0)-Number(a.games>0)||b.rating-a.rating||(a.id<b.id?-1:a.id>b.id?1:0);
export class PgStore implements Store{
  private pool:Pool;
  analytics:Analytics;
  constructor(url:string){this.pool=new Pool({connectionString:url,max:5,connectionTimeoutMillis:5000,idleTimeoutMillis:10000});this.analytics=new PgAnalytics(this.pool);}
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
      await db.query(await readFile(resolve(process.cwd(),'sql/003_notifications.sql'),'utf8'));
      await db.query(await readFile(resolve(process.cwd(),'sql/004_analytics.sql'),'utf8'));
      await db.query(await readFile(resolve(process.cwd(),'sql/005_career.sql'),'utf8'));
      await db.query(await readFile(resolve(process.cwd(),'sql/006_commander_number.sql'),'utf8'));
      await db.query(await readFile(resolve(process.cwd(),'sql/007_release_safety.sql'),'utf8'));
      await db.query(await readFile(resolve(process.cwd(),'sql/008_app_updates.sql'),'utf8'));
      const all=await db.query('SELECT id,name FROM players');
      for(const row of all.rows)if(!nickname(row.name)){
        await db.query("INSERT INTO notifications(owner,kind,title,body,target) SELECT $1,'system',$2,$3,$4 WHERE NOT EXISTS(SELECT 1 FROM notifications WHERE owner=$1 AND kind='system' AND target=$4)",[row.id,renameNotice.title,renameNotice.body,renameNotice.target]);
      }else{
        await db.query("DELETE FROM notifications WHERE owner=$1 AND kind='system' AND target=$2",[row.id,renameNotice.target]);
      }
      await db.query('COMMIT');
    }catch(e){await db.query('ROLLBACK');throw e;}finally{db.release();}
  }
  async updatePolicy(){const row=(await this.pool.query('SELECT policy FROM app_update_settings WHERE singleton')).rows[0];return parseUpdatePolicy(row?.policy)??emptyUpdatePolicy();}
  async setUpdatePolicy(policy:UpdatePolicy){await this.pool.query('INSERT INTO app_update_settings(singleton,policy) VALUES(true,$1) ON CONFLICT(singleton) DO UPDATE SET policy=excluded.policy',[JSON.stringify(policy)]);}
  async announceUpdate(channel:StoreChannel,code:number,version:string){
    const target=updateNoticeTarget(channel,code);
    const r=await this.pool.query(`INSERT INTO notifications(owner,kind,title,body,target)
      SELECT DISTINCT owner,'system',$3,$4,$5 FROM push_devices
      WHERE release_channel=$1 AND version_code>0 AND version_code<$2 AND system AND updated_at>now()-interval '90 days'
      ON CONFLICT(owner,target) WHERE target LIKE 'app-update:%' DO NOTHING`,
      [channel,code,'Доступно обновление Танкобатлера','Версия '+version+' доступна в '+STORE_NAMES[channel]+'. Откройте игру, чтобы обновиться.',target]);
    return r.rowCount??0;
  }
  async safety(id:string):Promise<SafetyState>{
    const r=(await this.pool.query('SELECT terms_version,muted,recovery_hash IS NOT NULL AS has_recovery FROM player_safety WHERE player_id=$1',[id])).rows[0];
    const blocks=(await this.pool.query('SELECT target FROM player_blocks WHERE owner=$1 ORDER BY target',[id])).rows;
    return {terms:r?.terms_version??0,muted:r?.muted??false,hasRecovery:r?.has_recovery??false,blocked:blocks.map(b=>b.target)};
  }
  async acceptTerms(id:string){await this.pool.query('INSERT INTO player_safety(player_id,terms_version) VALUES($1,$2) ON CONFLICT(player_id) DO UPDATE SET terms_version=excluded.terms_version',[id,TERMS_VERSION]);}
  async issueRecovery(id:string){
    const code=recoveryCode();await this.pool.query('INSERT INTO player_safety(player_id,recovery_hash) VALUES($1,$2) ON CONFLICT(player_id) DO UPDATE SET recovery_hash=excluded.recovery_hash',[id,recoveryHash(code)]);return code;
  }
  async findRecovery(code:string){if(!validRecovery(code))return null;return (await this.pool.query('SELECT player_id FROM player_safety WHERE recovery_hash=$1',[recoveryHash(code)])).rows[0]?.player_id??null;}
  async recover(code:string){
    if(!validRecovery(code))return null;
    const db=await this.pool.connect();
    try{await db.query('BEGIN');
      const row=(await db.query<StoredProfile>('SELECT p.* FROM player_safety s JOIN players p ON p.id=s.player_id WHERE s.recovery_hash=$1 FOR UPDATE OF p,s',[recoveryHash(code)])).rows[0];
      if(!row){await db.query('ROLLBACK');return null;}
      const token=newToken();
      await db.query('DELETE FROM sessions WHERE player_id=$1',[row.id]);
      await db.query('DELETE FROM push_devices WHERE owner=$1',[row.id]);
      await db.query('INSERT INTO sessions(token_hash,player_id,expires_at) VALUES($1,$2,$3)',[hash(token),row.id,'infinity']);
      await db.query('COMMIT');
      return {token,profile:safeProfile<Profile>({id:row.id,name:row.name,rating:row.rating,games:row.games,wins:row.wins,commander_number:row.commander_number})};
    }catch(e){await db.query('ROLLBACK');throw e;}finally{db.release();}
  }
  async deleteAccount(id:string){
    const db=await this.pool.connect();
    try{await db.query('BEGIN');
      if(!(await db.query('SELECT id FROM players WHERE id=$1 FOR UPDATE',[id])).rowCount){await db.query('ROLLBACK');return false;}
      // Preserve opponents' results without retaining the deleted player's UUID/name.
      await db.query(`UPDATE matches m SET standings=(SELECT jsonb_agg(CASE WHEN x.value->>'id'=$1::text THEN jsonb_set(jsonb_set(x.value,'{id}',to_jsonb(gen_random_uuid()::text)),'{name}',to_jsonb('Удалённый игрок'::text)) ELSE x.value END ORDER BY x.ordinality) FROM jsonb_array_elements(m.standings) WITH ORDINALITY AS x(value,ordinality)) WHERE EXISTS (SELECT 1 FROM match_players mp WHERE mp.match_id=m.id AND mp.player_id=$1::uuid)`,[id]);
      await db.query('DELETE FROM match_players WHERE player_id=$1',[id]);
      await db.query('DELETE FROM player_identities WHERE player_id=$1',[id]);
      await db.query('DELETE FROM notifications WHERE target=$1',[id]);
      await db.query('DELETE FROM players WHERE id=$1',[id]);
      await db.query('COMMIT');return true;
    }catch(e){await db.query('ROLLBACK');throw e;}finally{db.release();}
  }
  async blocked(a:string,b:string){
    if(!uuid(a)||!uuid(b)||a===b)return false;
    return !!(await this.pool.query('SELECT 1 FROM player_blocks WHERE (owner=$1 AND target=$2) OR (owner=$2 AND target=$1)',[a,b])).rowCount;
  }
  async setBlock(owner:string,target:string,block:boolean){
    if(!uuid(target)||owner===target)return false;
    const db=await this.pool.connect();
    try{await db.query('BEGIN');
      if(block){
        if(!(await db.query('INSERT INTO player_blocks(owner,target) SELECT $1,id FROM players WHERE id=$2 ON CONFLICT DO NOTHING RETURNING target',[owner,target])).rowCount&&!(await db.query('SELECT 1 FROM player_blocks WHERE owner=$1 AND target=$2',[owner,target])).rowCount){await db.query('ROLLBACK');return false;}
        await db.query('DELETE FROM friends WHERE (sender=$1 AND recipient=$2) OR (sender=$2 AND recipient=$1)',[owner,target]);
        await db.query('DELETE FROM notifications WHERE (owner=$1::uuid AND target=$2::text) OR (owner=$2::uuid AND target=$1::text)',[owner,target]);
      }else await db.query('DELETE FROM player_blocks WHERE owner=$1 AND target=$2',[owner,target]);
      await db.query('COMMIT');return true;
    }catch(e){await db.query('ROLLBACK');throw e;}finally{db.release();}
  }
  async report(reporter:string,target:string,kind:ReportKind,evidence:string){
    if(!uuid(target)||target===reporter||!evidence)return false;
    const r=await this.pool.query(`INSERT INTO player_reports(reporter,target,kind,evidence) SELECT $1,id,$3,$4 FROM players WHERE id=$2 AND NOT EXISTS(SELECT 1 FROM player_reports WHERE reporter=$1 AND target=$2 AND kind=$3 AND evidence=$4 AND created_at>now()-interval '1 day') RETURNING id`,[reporter,target,kind,evidence.slice(0,500)]);
    return !!r.rowCount;
  }
  async reportDirect(reporter:string,target:string,message:string){
    if(!uuid(target)||!uuid(message))return false;
    const row=(await this.pool.query('SELECT body FROM direct_messages WHERE id=$1 AND sender=$2 AND recipient=$3',[message,target,reporter])).rows[0];
    return !!row&&this.report(reporter,target,'direct',row.body);
  }
  async pendingReports(){return (await this.pool.query<Report>('SELECT * FROM player_reports WHERE resolved_at IS NULL ORDER BY created_at LIMIT 100')).rows;}
  async moderate(id:string,action:'resolve'|'mute'|'unmute'|'remove'|'rename'){
    if(!uuid(id))return false;
    const db=await this.pool.connect();
    try{await db.query('BEGIN');
      const row=(await db.query('SELECT target,reporter,kind,evidence FROM player_reports WHERE id=$1 FOR UPDATE',[id])).rows[0];
      if(!row){await db.query('ROLLBACK');return false;}
      if(action==='mute'||action==='unmute')await db.query('INSERT INTO player_safety(player_id,muted) VALUES($1,$2) ON CONFLICT(player_id) DO UPDATE SET muted=excluded.muted',[row.target,action==='mute']);
      if(action==='remove'){
        if(row.kind!=='direct'){await db.query('ROLLBACK');return false;}
        await db.query('DELETE FROM direct_messages WHERE sender=$1 AND recipient=$2 AND body=$3',[row.target,row.reporter,row.evidence]);
      }
      if(action==='rename'){
        if(row.kind!=='name'){await db.query('ROLLBACK');return false;}
        await db.query("UPDATE players SET name='Командир #'||commander_number,name_key='moderated:'||id::text WHERE id=$1",[row.target]);
        await db.query("INSERT INTO notifications(owner,kind,title,body,target) SELECT $1,'system',$2,$3,$4 WHERE NOT EXISTS(SELECT 1 FROM notifications WHERE owner=$1 AND target=$4)",[row.target,renameNotice.title,renameNotice.body,renameNotice.target]);
      }
      await db.query('UPDATE player_reports SET resolved_at=now() WHERE id=$1',[id]);await db.query('COMMIT');return true;
    }catch(e){await db.query('ROLLBACK');throw e;}finally{db.release();}
  }
  async friend(id:string,name:string,remove:boolean,target?:string){return (await this.changeFriend(id,name,remove,target)).status;}
  async changeFriend(id:string,name:string,remove:boolean,target?:string):Promise<FriendChange>{
    const who=await this.pool.query('SELECT id FROM players WHERE name_key=$1',[nameKey(name)]);
    const other=who.rows[0]?.id;
    if(!other||(target&&other!==target))return {status:'NOT_FOUND'};
    if(other===id)return {status:'SELF'};
    if(!remove&&await this.blocked(id,other))return {status:'NOT_FOUND'};
    const db=await this.pool.connect();
    try{
      await db.query('BEGIN');
      await db.query('SELECT pg_advisory_xact_lock(hashtextextended($1,0))',[[id,other].sort().join(':')]);
      let kind:FriendChange['kind'];
      if(remove)await db.query('DELETE FROM friends WHERE (sender=$1 AND recipient=$2) OR (sender=$2 AND recipient=$1)',[id,other]);
      else{
        const inserted=await db.query('INSERT INTO friends(sender,recipient) VALUES($1,$2) ON CONFLICT DO NOTHING RETURNING sender',[id,other]);
        if(inserted.rowCount)kind=(await db.query('SELECT 1 FROM friends WHERE sender=$2 AND recipient=$1',[id,other])).rowCount?'friend_accepted':'friend_request';
      }
      await db.query('COMMIT');return {status:'OK',recipient:other,kind};
    }catch(e){await db.query('ROLLBACK');throw e;}finally{db.release();}
  }
  async addNotice(owner:string,n:NoticeDraft):Promise<GameNotice>{
    const r=await this.pool.query<GameNotice>('INSERT INTO notifications(owner,kind,title,body,target,expires_at) VALUES($1,$2,$3,$4,$5,$6) RETURNING '+noticeFields,[owner,n.kind,n.title,n.body,n.target??'',n.expires?new Date(n.expires):null]);
    return r.rows[0];
  }
  async notices(owner:string){
    const r=await this.pool.query<GameNotice>('SELECT '+noticeFields+' FROM notifications WHERE owner=$1 AND (expires_at IS NULL OR expires_at>now()) ORDER BY created_at DESC,id DESC LIMIT 50',[owner]);
    const c=await this.pool.query('SELECT count(*)::int AS unread FROM notifications WHERE owner=$1 AND read_at IS NULL AND (expires_at IS NULL OR expires_at>now())',[owner]);
    return {items:r.rows,unread:c.rows[0].unread as number};
  }
  async readNotices(owner:string,id?:string){
    await this.pool.query('UPDATE notifications SET read_at=COALESCE(read_at,now()),push_due=NULL WHERE owner=$1 AND ($2::uuid IS NULL OR id=$2)',[owner,id??null]);
  }
  async putDevice(owner:string,d:PushDevice){
    const db=await this.pool.connect();try{
      await db.query('BEGIN');await db.query('DELETE FROM push_devices WHERE token=$1 AND installation<>$2',[d.token,d.installation]);
      await db.query('INSERT INTO push_devices(installation,owner,token,social,system,release_channel,version_code) VALUES($1,$2,$3,$4,$5,$6,$7) ON CONFLICT(installation) DO UPDATE SET owner=excluded.owner,token=excluded.token,social=excluded.social,system=excluded.system,release_channel=excluded.release_channel,version_code=excluded.version_code,updated_at=now()',[d.installation,owner,d.token,d.social,d.system,d.channel??'unknown',d.versionCode??0]);
      await db.query('COMMIT');
    }catch(e){await db.query('ROLLBACK');throw e;}finally{db.release();}
  }
  async devices(owner:string){return (await this.pool.query<PushDevice>("SELECT installation,token,social,system,release_channel AS channel,version_code AS \"versionCode\" FROM push_devices WHERE owner=$1 AND updated_at>now()-interval '90 days'",[owner])).rows;}
  async pendingPush(limit:number){
    await this.pool.query("UPDATE notifications SET push_due=NULL WHERE push_due IS NOT NULL AND (created_at<now()-interval '1 day' OR expires_at<=now() OR read_at IS NOT NULL)");
    return (await this.pool.query<PendingPush>('SELECT owner,'+noticeFields+' FROM notifications WHERE push_due<=now() ORDER BY push_due,created_at LIMIT $1',[limit])).rows;
  }
  async finishPush(id:string,retry:boolean){await this.pool.query("UPDATE notifications SET push_due=CASE WHEN $2 AND read_at IS NULL THEN now()+interval '1 minute' ELSE NULL END WHERE id=$1",[id,retry]);}
  async dropDevice(token:string){await this.pool.query('DELETE FROM push_devices WHERE token=$1',[token]);}
  async areFriends(id:string,target:string){
    if(!uuid(target)||id===target||await this.blocked(id,target))return false;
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
    const edges=await this.pool.query(`SELECT p.id,p.name,p.rating,p.commander_number,bool_or(f.sender=$1) AS sent,bool_or(f.recipient=$1) AS received
      FROM friends f JOIN players p ON p.id=CASE WHEN f.sender=$1 THEN f.recipient ELSE f.sender END
      WHERE f.sender=$1 OR f.recipient=$1 GROUP BY p.id ORDER BY p.name`,[id]);
    for(const r of edges.rows) result[r.sent?(r.received?'friends':'outgoing'):'incoming'].push(contact(r));
    const notes=await this.pool.query('SELECT target,note FROM friend_notes WHERE owner=$1',[id]);
    for(const f of result.friends)f.note=notes.rows.find(n=>n.target===f.id)?.note??'';
    result.recent=(await this.pool.query(`SELECT p.id,p.name,p.rating,p.commander_number FROM match_players a
      JOIN matches m ON m.id=a.match_id JOIN match_players b ON b.match_id=m.id
      JOIN players p ON p.id=b.player_id WHERE a.player_id=$1 AND p.id<>$1
      GROUP BY p.id ORDER BY max(m.finished_at) DESC,p.name LIMIT 20`,[id])).rows.map(contact);
    for(const key of ["friends","incoming","outgoing","recent"] as const){const visible=[];for(const p of result[key])if(!await this.blocked(id,p.id))visible.push(p);result[key]=visible;}
    return result;
  }
  async close(){await this.pool.end();}
  async guest(name:string,signupKey?:string){
    const cleaned=nickname(name);if(!cleaned)throw Error("NAME_REJECTED");name=cleaned;
    const id=randomUUID(),token=newToken(signupKey),db=await this.pool.connect();
    try{await db.query('BEGIN');
      const p=await db.query<StoredProfile>('INSERT INTO players(id,name,name_key) VALUES($1,$2,$3) RETURNING '+fields,[id,name,nameKey(name)]);
      await db.query('INSERT INTO sessions(token_hash,player_id,expires_at) VALUES($1,$2,$3)',[hash(token),id,'infinity']);
      await db.query('COMMIT');return {token,profile:safeProfile<Profile>(p.rows[0])};
    }catch(e){
      await db.query('ROLLBACK');
      if(signupKey&&(e as {code?:string}).code==='23505'){
        // A concurrent request won the unique session constraint. The rollback
        // above also undoes our INSERT into players. Reuse this connection.
        const existing=await db.query<StoredProfile>('SELECT p.id,p.name,p.rating,p.games,p.wins,p.commander_number FROM sessions s JOIN players p ON p.id=s.player_id WHERE s.token_hash=$1 AND s.expires_at>now()',[hash(token)]);
        if(existing.rows[0])return {token,profile:safeProfile(existing.rows[0])};
      }
      if((e as {constraint?:string}).constraint==="players_unique_name")throw Error("NAME_TAKEN");
      throw e;
    }finally{db.release();}
  }
  async rename(id:string,previous:string,name:string){
    if(nickname(name)!==name)return null;
    const current=(await this.pool.query<StoredProfile>('SELECT '+fields+' FROM players WHERE id=$1',[id])).rows[0];
    if(!current||safeProfile(current).name!==previous)return null;
    const updated=await this.pool.query<StoredProfile>('UPDATE players SET name=$3,name_key=$4 WHERE id=$1 AND name=$2 RETURNING '+fields,[id,current.name,name,nameKey(name)]).catch(e=>{
      if(e.constraint==='players_unique_name')throw Error('NAME_TAKEN');
      throw e;
    });
    if(!updated.rows[0])return null;
    await this.pool.query("DELETE FROM notifications WHERE owner=$1 AND kind='system' AND target=$2",[id,renameNotice.target]);
    return safeProfile<Profile>(updated.rows[0]);
  }
  async authenticate(token:string){
    if(!validToken(token))return null;
    const p=await this.pool.query<StoredProfile>('SELECT p.id,p.name,p.rating,p.games,p.wins,p.commander_number FROM sessions s JOIN players p ON p.id=s.player_id WHERE s.token_hash=$1 AND s.expires_at>now()',[hash(token)]);
    return p.rows[0]?safeProfile(p.rows[0]):null;
  }
  async profile(id:string){const p=await this.pool.query<StoredProfile>('SELECT '+fields+' FROM players WHERE id=$1',[id]);return p.rows[0]?safeProfile(p.rows[0]):null;}
  async leaderboard(){return (await this.pool.query<StoredProfile>('SELECT '+fields+' FROM players ORDER BY (games>0) DESC,rating DESC,id LIMIT $1',[LEADERBOARD_LIMIT])).rows.map(safeProfile);}
  async rank(id:string){
    const p=await this.pool.query<RankedProfile&{commander_number:number}>(
      'SELECT p.id,p.name,p.rating,p.games,p.wins,p.commander_number, (SELECT count(*)::int+1 FROM players r WHERE ((r.games>0) AND NOT (p.games>0)) OR ((r.games>0)=(p.games>0) AND (r.rating>p.rating OR (r.rating=p.rating AND r.id<p.id)))) AS place FROM players p WHERE p.id=$1',[id]);
    return p.rows[0]?safeProfile(p.rows[0]):null;
  }
  private async standingProfiles(rows:Rated[],db:Pick<Pool,'query'>=this.pool){
    const ids=[...new Set(rows.filter(p=>!p.bot).map(p=>p.id))];
    const result=await db.query<StoredProfile>('SELECT '+fields+' FROM players WHERE id=ANY($1::uuid[])',[ids]);
    return new Map(result.rows.map(p=>[p.id,p]));
  }
  async history(id:string){
    const rows=(await this.pool.query('SELECT m.id,m.finished_at,m.rounds,mp.place,mp.rating_delta,m.standings FROM match_players mp JOIN matches m ON m.id=mp.match_id WHERE mp.player_id=$1 ORDER BY m.finished_at DESC LIMIT 20',[id])).rows;
    const profiles=await this.standingProfiles(rows.flatMap(r=>r.standings));
    return rows.map(r=>({...r,standings:safeStandings(r.standings,profiles)}));
  }
  async career(id:string){
    const row=(await this.pool.query('SELECT state FROM player_career WHERE player_id=$1',[id])).rows[0];
    return (row?.state??emptyCareer()) as CareerState;
  }
  async syncCareer(id:string,data:unknown,base:unknown){
    const db=await this.pool.connect();
    try{
      await db.query('BEGIN');
      await db.query('INSERT INTO player_career(player_id,state) VALUES($1,$2) ON CONFLICT DO NOTHING',[id,JSON.stringify(emptyCareer())]);
      const row=(await db.query('SELECT state FROM player_career WHERE player_id=$1 FOR UPDATE',[id])).rows[0];
      const next=mergeCareer(row.state,data,base);
      await db.query('UPDATE player_career SET state=$2 WHERE player_id=$1',[id,JSON.stringify(next)]);
      await db.query('COMMIT');return next;
    }catch(e){await db.query('ROLLBACK');throw e;}finally{db.release();}
  }
  async complete(m:Completed){
    const db=await this.pool.connect();
    try{await db.query('BEGIN');
      const inserted=await db.query('INSERT INTO matches(id,rules_version,created_at,finished_at,rounds,standings) VALUES($1,$2,$3,$4,$5,$6) ON CONFLICT DO NOTHING RETURNING id',[m.id,RULES_VERSION,new Date(m.createdAt),new Date(m.finishedAt),m.rounds,JSON.stringify(safeStandings(m.standings,await this.standingProfiles(m.standings,db)))]);
      if(inserted.rowCount)for(const p of m.standings.filter(p=>!p.bot).sort((a,b)=>a.id.localeCompare(b.id))){
        await db.query('INSERT INTO match_players(match_id,player_id,place,rating_delta) VALUES($1,$2,$3,$4)',[m.id,p.id,p.place,p.delta]);
        await db.query('UPDATE players SET rating=GREATEST(0,rating+$2),games=games+1,wins=wins+$3 WHERE id=$1',[p.id,p.delta,Number(p.place===1)]);
        await db.query('INSERT INTO player_career(player_id,state) VALUES($1,$2) ON CONFLICT DO NOTHING',[p.id,JSON.stringify(emptyCareer())]);
        const row=(await db.query('SELECT state FROM player_career WHERE player_id=$1 FOR UPDATE',[p.id])).rows[0];
        await db.query('UPDATE player_career SET state=$2 WHERE player_id=$1',[p.id,JSON.stringify(applyMatchCareer(row.state,m.career?.[p.id]??{},p.place))]);
      }
      await db.query('COMMIT');
    }catch(e){await db.query('ROLLBACK');throw e;}finally{db.release();}
  }
}
/** Explicitly selected by tests; never a silent database fallback. */
export class MemoryStore implements Store{
  players=new Map<string,StoredProfile>();
  private commanderSequence=0;sessions=new Map<string,{id:string;expires:number}>();matches=new Map<string,Completed>();
  analytics=new MemoryAnalytics(this.players);
  private careers=new Map<string,CareerState>();
  private releasePolicy=emptyUpdatePolicy();
  async updatePolicy(){return structuredClone(this.releasePolicy);}
  async setUpdatePolicy(policy:UpdatePolicy){this.releasePolicy=structuredClone(policy);}
  async announceUpdate(channel:StoreChannel,code:number,version:string){
    const target=updateNoticeTarget(channel,code);
    const owners=new Set([...this.pushDevices.values()].filter(d=>d.channel===channel&&(d.versionCode??0)>0&&d.versionCode!<code&&d.system).map(d=>d.owner));
    let count=0;for(const owner of owners)if(!this.alerts.some(n=>n.owner===owner&&n.target===target)){
      await this.addNotice(owner,{kind:'system',title:'Доступно обновление Танкобатлера',body:'Версия '+version+' доступна в '+STORE_NAMES[channel]+'. Откройте игру, чтобы обновиться.',target});count++;
    }return count;
  }
  async init(){} async close(){}
  private edges=new Set<string>();
  private notes=new Map<string,string>();
  private messages:(DirectMessage&{recipient:string})[]=[];
  async areFriends(id:string,target:string){return !await this.blocked(id,target)&&this.edges.has(id+target)&&this.edges.has(target+id);}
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
  private safetyRows=new Map<string,{terms:number;muted:boolean;recovery:string}>();
  private blocks=new Set<string>();
  private reports:Report[]=[];
  private safetyRow(id:string){let r=this.safetyRows.get(id);if(!r){r={terms:0,muted:false,recovery:''};this.safetyRows.set(id,r);}return r;}
  async safety(id:string){const r=this.safetyRow(id);return {terms:r.terms,muted:r.muted,hasRecovery:!!r.recovery,blocked:[...this.blocks].filter(k=>k.startsWith(id)).map(k=>k.slice(id.length))};}
  async acceptTerms(id:string){this.safetyRow(id).terms=TERMS_VERSION;}
  async issueRecovery(id:string){const code=recoveryCode();this.safetyRow(id).recovery=recoveryHash(code);return code;}
  async findRecovery(code:string){return validRecovery(code)?[...this.safetyRows].find(([,r])=>r.recovery===recoveryHash(code))?.[0]??null:null;}
  async recover(code:string){
    const id=await this.findRecovery(code),p=id?this.players.get(id):undefined;if(!p)return null;
    for(const [key,session] of this.sessions)if(session.id===p.id)this.sessions.delete(key);
    for(const [key,d] of this.pushDevices)if(d.owner===p.id)this.pushDevices.delete(key);
    const token=newToken();this.sessions.set(hash(token),{id:p.id,expires:Infinity});return {token,profile:safeProfile<Profile>(p)};
  }
  async deleteAccount(id:string){
    if(!this.players.delete(id))return false;
    this.safetyRows.delete(id);this.careers.delete(id);
    for(const [k,v] of this.sessions)if(v.id===id)this.sessions.delete(k);
    for(const [k,v] of this.pushDevices)if(v.owner===id)this.pushDevices.delete(k);
    for(const k of this.edges)if(k.includes(id))this.edges.delete(k);
    for(const k of this.blocks)if(k.includes(id))this.blocks.delete(k);
    for(const k of this.notes.keys())if(k.includes(id))this.notes.delete(k);
    this.messages=this.messages.filter(m=>m.sender!==id&&m.recipient!==id);
    this.alerts=this.alerts.filter(n=>n.owner!==id&&n.target!==id);
    this.reports=this.reports.filter(r=>r.reporter!==id&&r.target!==id);
    this.analytics.activity.delete(id);for(const k of this.analytics.events.keys())if(k.startsWith(id+'/'))this.analytics.events.delete(k);
    for(const m of this.matches.values()){m.standings=m.standings.map(p=>p.id===id?{...p,id:randomUUID(),name:'Удалённый игрок'}:p);if(m.career)delete m.career[id];}
    return true;
  }
  async blocked(a:string,b:string){return this.blocks.has(a+b)||this.blocks.has(b+a);}
  async setBlock(owner:string,target:string,block:boolean){
    if(owner===target||!this.players.has(target))return false;
    if(block){this.blocks.add(owner+target);this.edges.delete(owner+target);this.edges.delete(target+owner);this.alerts=this.alerts.filter(n=>!(n.owner===owner&&n.target===target||n.owner===target&&n.target===owner));}
    else this.blocks.delete(owner+target);return true;
  }
  async report(reporter:string,target:string,kind:ReportKind,evidence:string){
    if(reporter===target||!this.players.has(target)||!evidence||this.reports.some(r=>r.reporter===reporter&&r.target===target&&r.evidence===evidence&&r.kind===kind&&Date.now()-new Date(r.created_at).getTime()<86400000))return false;
    this.reports.push({id:randomUUID(),reporter,target,kind,evidence:evidence.slice(0,500),created_at:new Date(),resolved_at:null});return true;
  }
  async reportDirect(reporter:string,target:string,message:string){const m=this.messages.find(m=>m.id===message&&m.sender===target&&m.recipient===reporter);return !!m&&this.report(reporter,target,'direct',m.text);}
  async pendingReports(){return this.reports.filter(r=>!r.resolved_at).slice(0,100);}
  async moderate(id:string,action:'resolve'|'mute'|'unmute'|'remove'|'rename'){const r=this.reports.find(r=>r.id===id);if(!r)return false;if(action==='mute'||action==='unmute')this.safetyRow(r.target).muted=action==='mute';if(action==='remove'){if(r.kind!=='direct')return false;this.messages=this.messages.filter(m=>!(m.sender===r.target&&m.recipient===r.reporter&&m.text===r.evidence));}if(action==='rename'){if(r.kind!=='name')return false;const p=this.players.get(r.target);if(p)p.name=maskedNickname(p.commander_number);}r.resolved_at=new Date();return true;}
  async friend(id:string,name:string,remove:boolean,target?:string){return (await this.changeFriend(id,name,remove,target)).status;}
  async changeFriend(id:string,name:string,remove:boolean,target?:string):Promise<FriendChange>{
    const other=[...this.players.values()].find(p=>nameKey(p.name)===nameKey(name))?.id;
    if(!other||(target&&other!==target))return {status:'NOT_FOUND'};
    if(other===id)return {status:'SELF'};
    if(!remove&&await this.blocked(id,other))return {status:'NOT_FOUND'};
    let kind:FriendChange['kind'];
    if(remove){this.edges.delete(id+other);this.edges.delete(other+id);}
    else if(!this.edges.has(id+other)){this.edges.add(id+other);kind=this.edges.has(other+id)?'friend_accepted':'friend_request';}
    return {status:'OK',recipient:other,kind};
  }
  private alerts:(PendingPush&{due:number|null})[]=[];
  private pushDevices=new Map<string,PushDevice&{owner:string}>();
  async addNotice(owner:string,n:NoticeDraft){
    const item={...n,id:randomUUID(),at:Date.now(),read:false};
    this.alerts.push({...item,owner,due:Date.now()});return item;
  }
  async notices(owner:string){
    const rows=this.alerts.filter(n=>n.owner===owner&&(!n.expires||n.expires>Date.now()));
    return {items:rows.slice(-50).reverse().map(({owner:_,due,...n})=>n),unread:rows.filter(n=>!n.read).length};
  }
  async readNotices(owner:string,id?:string){for(const n of this.alerts)if(n.owner===owner&&(!id||n.id===id)){n.read=true;n.due=null;}}
  async putDevice(owner:string,d:PushDevice){for(const [id,p] of this.pushDevices)if(p.token===d.token)this.pushDevices.delete(id);this.pushDevices.set(d.installation,{...d,owner});}
  async devices(owner:string){return [...this.pushDevices.values()].filter(d=>d.owner===owner).map(({owner:_,...d})=>d);}
  async pendingPush(limit:number){const now=Date.now();return this.alerts.filter(n=>n.due!==null&&n.due<=now&&!n.read&&(!n.expires||n.expires>now)&&n.at>now-86400000).slice(0,limit);}
  async finishPush(id:string,retry:boolean){const n=this.alerts.find(n=>n.id===id);if(n)n.due=retry&&!n.read?Date.now()+60000:null;}
  async dropDevice(token:string){for(const [id,p] of this.pushDevices)if(p.token===token)this.pushDevices.delete(id);}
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
      if(p&&!seen.has(p.id)&&!await this.blocked(id,p.id)&&result.recent.length<20){seen.add(p.id);result.recent.push(contact(p));}
    }
    return result;
  }
  async guest(name:string,signupKey?:string){
    const cleaned=nickname(name);if(!cleaned)throw Error("NAME_REJECTED");name=cleaned;
    const p={id:randomUUID(),name,rating:1000,games:0,wins:0,commander_number:++this.commanderSequence},token=newToken(signupKey);
    if(signupKey){
      const session=this.sessions.get(hash(token));
      if(session){
        const existing=this.players.get(session.id);
        if(!existing||session.expires<=Date.now())throw Error('EXPIRED_SESSION');
        return {token,profile:safeProfile({...existing})};
      }
    }
    if([...this.players.values()].some(q=>nameKey(q.name)===nameKey(name)))throw Error("NAME_TAKEN");
    this.players.set(p.id,p);this.sessions.set(hash(token),{id:p.id,expires:Infinity});return {token,profile:safeProfile<Profile>(p)};
  }
  async rename(id:string,previous:string,name:string){
    const player=this.players.get(id);
    if(!player||safeProfile(player).name!==previous||nickname(name)!==name)return null;
    if([...this.players.values()].some(q=>q.id!==id&&nameKey(q.name)===nameKey(name)))throw Error("NAME_TAKEN");
    player.name=name;this.alerts=this.alerts.filter(n=>n.owner!==id||n.target!==renameNotice.target);return safeProfile<Profile>(player);
  }
  async authenticate(token:string){
    const s=this.sessions.get(hash(token)),p=s&&s.expires>Date.now()?await this.profile(s.id):null;
    if(p?.renameRequired&&!this.alerts.some(n=>n.owner===p.id&&n.target===renameNotice.target))await this.addNotice(p.id,renameNotice);
    if(p&&!p.renameRequired)this.alerts=this.alerts.filter(n=>n.owner!==p.id||n.target!==renameNotice.target);
    return p;
  }
  async profile(id:string){const p=this.players.get(id);return p?safeProfile({...p}):null;}
  async leaderboard(){return [...this.players.values()].sort(compareRanking).slice(0,LEADERBOARD_LIMIT).map(p=>safeProfile({...p}));}
  async rank(id:string){
    const p=this.players.get(id);if(!p)return null;
    const place=1+[...this.players.values()].filter(r=>compareRanking(r,p)<0).length;
    return safeProfile({...p,place});
  }
  async history(id:string){return [...this.matches.values()].filter(m=>m.standings.some(p=>p.id===id)).reverse().slice(0,20).map(m=>({...m,standings:safeStandings(m.standings,this.players)}));}
  async career(id:string){return structuredClone(this.careers.get(id)??emptyCareer());}
  async syncCareer(id:string,data:unknown,base:unknown){
    const state=mergeCareer(await this.career(id),data,base);this.careers.set(id,state);return structuredClone(state);
  }
  async complete(m:Completed){
    if(this.matches.has(m.id))return;this.matches.set(m.id,m);
    for(const r of m.standings.filter(p=>!p.bot)){const p=this.players.get(r.id);if(p){p.rating=Math.max(0,p.rating+r.delta);p.games++;p.wins+=Number(r.place===1);this.careers.set(p.id,applyMatchCareer(await this.career(p.id),m.career?.[p.id]??{},r.place));}}
  }
}

