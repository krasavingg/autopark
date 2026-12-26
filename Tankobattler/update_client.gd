extends Node
## Public release check. Older APIs and invalid destinations use the built-in store links.
const STORES=["rustore","google_play"]
const LINKS={"rustore":"https://www.rustore.ru/catalog/app/com.krasavingg.tankobattler","google_play":"https://play.google.com/store/apps/details?id=com.krasavingg.tankobattler"}
const NAMES={"rustore":"RuStore","google_play":"Google Play"}
const CONFIG="user://app_update.cfg"
var channel="unknown"
var version_code=0
var version_name=""
var policy={}
var links=LINKS.duplicate()
var request=HTTPRequest.new()
var config=ConfigFile.new()
var next_check=0
var busy=false
var enabled=false
signal changed
func _ready():
	add_child(request)
	request.timeout=10
	request.max_redirects=0
	request.body_size_limit=16384
	request.request_completed.connect(_completed)
	config.load(CONFIG)

func identify():
	if OS.get_name()!="Android":return
	enabled=true
	if Engine.has_singleton("TankPush"):
		var bridge=Engine.get_singleton("TankPush")
		if bridge.has_method("releaseChannel"):
			var value=str(bridge.releaseChannel())
			if value in STORES:channel=value
		if bridge.has_method("installedVersionCode"):version_code=clampi(int(bridge.installedVersionCode()),0,2100000000)
		if bridge.has_method("installedVersionName"):version_name=str(bridge.installedVersionName())

func check(api:String,force=false):
	if not enabled or busy or api.is_empty() or (not force and Time.get_ticks_msec()<next_check):return
	next_check=Time.get_ticks_msec()+300000
	busy=request.request(api+"/updates")==OK

func _completed(result:int,code:int,_headers:PackedStringArray,body:PackedByteArray):
	busy=false
	if result!=HTTPRequest.RESULT_SUCCESS or code!=200:return
	var data=JSON.parse_string(body.get_string_from_utf8())
	if data is Dictionary and data.get("channels") is Dictionary:
		set_policy(data.channels,data.get("links",{}))

func _valid_link(url:String)->bool:
	if url.length()>1024 or not url.begins_with("https://") or url.contains("\\"):return false
	for c in url:
		if c.unicode_at(0)<33 or c.unicode_at(0)>126:return false
	var host=url.substr(8).get_slice("/",0).get_slice("?",0).get_slice("#",0)
	if host.length()>253:return false
	var domain=RegEx.create_from_string("^(?:[A-Za-z0-9](?:[A-Za-z0-9-]{0,61}[A-Za-z0-9])?\\.)+[A-Za-z]{2,63}$")
	return domain.search(host)!=null

func link_for(key:String)->String:
	return links.get(key,"")

func destination(key:String)->String:
	var host=link_for(key).substr(8).get_slice("/",0).get_slice("?",0).get_slice("#",0)
	if host==LINKS[key].get_slice("/",2):return NAMES[key]
	return host

func set_policy(value:Dictionary,targets:Variant={}):
	var parsed={}
	for key in STORES:
		var row=value.get(key,{})
		if not row is Dictionary or not row.get("latest") is float and not row.get("latest") is int or not row.get("minimum") is float and not row.get("minimum") is int:return
		var latest=int(row.latest)
		var minimum=int(row.minimum)
		if latest<0 or latest>2100000000 or minimum<0 or minimum>latest:return
		parsed[key]={"latest":latest,"minimum":minimum,"version":str(row.get("version","")).left(32),"notes":str(row.get("notes","")).left(500)}
	var resolved=LINKS.duplicate()
	if targets is Dictionary:
		for key in STORES:
			var url=targets.get(key)
			if url is String and _valid_link(url):resolved[key]=url
	links=resolved
	policy=parsed
	changed.emit()

func offers()->Array:
	var channels=STORES if channel=="unknown" else [channel]
	var result=[]
	for key in channels:
		var row=policy.get(key,{})
		if int(row.get("latest",0))>version_code:
			result.append({"channel":key,"latest":int(row.latest),"version":row.version,"notes":row.notes})
	return result

func required()->bool:
	if channel!="unknown":return int(policy.get(channel,{}).get("minimum",0))>version_code
	return STORES.all(func(key):return int(policy.get(key,{}).get("minimum",0))>version_code)

func stamp()->String:
	var result=[]
	for item in offers():result.append(str(item.channel)+":"+str(item.latest))
	return ",".join(result)

func should_prompt()->bool:
	if not enabled or offers().is_empty():return false
	return str(config.get_value("update","dismissed",""))!=stamp() or float(config.get_value("update","until",0))<=Time.get_unix_time_from_system()

func dismiss():
	config.set_value("update","dismissed",stamp())
	config.set_value("update","until",Time.get_unix_time_from_system()+86400.0)
	config.save(CONFIG)
