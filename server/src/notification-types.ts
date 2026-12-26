export type NoticeKind='friend_request'|'friend_accepted'|'direct_message'|'party_invite'|'system'|'game';
export interface NoticeDraft {kind:NoticeKind;title:string;body:string;target?:string;expires?:number}
export interface GameNotice extends NoticeDraft {id:string;at:number;read:boolean}
export interface PushDevice {installation:string;token:string;social:boolean;system:boolean;channel?:'rustore'|'google_play'|'unknown';versionCode?:number}
export interface PendingPush extends GameNotice {owner:string}
export interface FriendChange {status:string;recipient?:string;kind?:'friend_request'|'friend_accepted'}

