export const CHANNELS=['rustore','google_play'] as const;
export type StoreChannel=typeof CHANNELS[number];
export type ClientRelease={channel:StoreChannel|'unknown';code:number};
export type ChannelRelease={latest:number;minimum:number;version:string;notes:string};
export type UpdatePolicy=Record<StoreChannel,ChannelRelease>;
export const STORE_URLS:Record<StoreChannel,string>={
  rustore:'https://www.rustore.ru/catalog/app/com.krasavingg.tankobattler',
  google_play:'https://play.google.com/store/apps/details?id=com.krasavingg.tankobattler'
};
export const STORE_NAMES={rustore:'RuStore',google_play:'Google Play'};
export const emptyUpdatePolicy=():UpdatePolicy=>({rustore:{latest:0,minimum:0,version:'',notes:''},google_play:{latest:0,minimum:0,version:'',notes:''}});
export function clientRelease(channel:unknown,code:unknown):ClientRelease{
  return {channel:channel==='rustore'||channel==='google_play'?channel:'unknown',code:typeof code==='number'&&Number.isInteger(code)&&code>0&&code<=2100000000?code:0};
}
export function parseUpdatePolicy(raw:unknown):UpdatePolicy|null{
  if(!raw||typeof raw!=='object')return null;
  const result=emptyUpdatePolicy();
  for(const key of CHANNELS){
    const row=(raw as Record<string,unknown>)[key] as Partial<ChannelRelease>|undefined;
    if(!row||!Number.isInteger(row.latest)||!Number.isInteger(row.minimum)||row.latest!<0||row.latest!>2100000000||row.minimum!<0||row.minimum!>row.latest!||typeof row.version!=='string'||row.version.length>32||(row.latest!>0&&!row.version.trim())||typeof row.notes!=='string'||row.notes.length>500)return null;
    result[key]={latest:row.latest!,minimum:row.minimum!,version:row.version.trim(),notes:row.notes.trim()};
  }
  return result;
}
// Legacy / unknown installs are never blocked solely because one storefront is ahead.
export function updateRequired(policy:UpdatePolicy,release:ClientRelease):boolean{
  const blocked=(channel:StoreChannel)=>policy[channel].minimum>release.code;
  return release.channel==='unknown'?CHANNELS.every(blocked):blocked(release.channel);
}
export function updateNoticeTarget(channel:StoreChannel,code:number){return 'app-update:'+channel+':'+code;}
export function updateNoticeRelease(target:string|undefined):ClientRelease|null{
  const match=target?.match(/^app-update:(rustore|google_play):(\d+)$/);
  return match?clientRelease(match[1],Number(match[2])):null;
}
