extends RefCounted
const C=preload("res://catalog.gd")
const PATH="user://profile.dat"
var me={"id":"p%08x%04x"%[randi(),randi()%65536],"name":"Командир","rating":1000,"snapshots":[]}
var friends=[]
var music=true
var sound=true
var games=0
var wins=0
var taught=false
# These are local-only. Friend codes serialize me, never the signup secret.
var signup_key=""
var rank_cache={}
var terms_version=0
var reactions_enabled=true

static func clean_name(raw:String)->String:
	var edges=RegEx.create_from_string("^[\\p{Z}\\s]+|[\\p{Z}\\s]+$")
	return edges.sub(raw,"",true)

static func valid_name(nick:String)->bool:
	nick=clean_name(nick)
	if nick.length()<2 or nick.length()>24 or nick.to_lower()=="командир": return false
	# The server owns profanity moderation; client checks only input structure.
	var reserved=RegEx.create_from_string("(?i)^командир(?:[-_ ]?[a-f0-9]{8}|\\s*#\\s*\\d+)?$")
	var invalid=RegEx.create_from_string("[\\p{Cc}\\p{Cf}\\p{Zl}\\p{Zp}]")
	var content=RegEx.create_from_string("[\\p{L}\\p{N}]")
	return reserved.search(nick)==null and invalid.search(nick)==null and content.search(nick)!=null


func _init():
	if FileAccess.file_exists(PATH):
		var data=FileAccess.open(PATH,FileAccess.READ).get_var()
		if not data is Dictionary: return
		for key in data:
			if key!="speed": set(key,data[key])

func save():
	var data={}
	for key in ["me","friends","music","sound","wins","games","taught","signup_key","rank_cache","terms_version","reactions_enabled"]: data[key]=get(key)
	var temp=PATH+".tmp"
	var f=FileAccess.open(temp,FileAccess.WRITE)
	if not f: return false
	f.store_var(data)
	f.flush()
	var ok=f.get_error()==OK
	f.close()
	return ok and DirAccess.rename_absolute(ProjectSettings.globalize_path(temp),ProjectSettings.globalize_path(PATH))==OK

func remember(board,turn):
	var units=[]
	for k in 15:
		var u=board[k]
		if u: units.append({"id":C.roster[u.i].id,"star":u.star,"pos":15+k})
	if units.is_empty(): return
	me.snapshots=me.snapshots.filter(func(s):return s.round!=turn)
	me.snapshots.append({"round":turn,"units":units})
	me.snapshots.sort_custom(func(a,b):return a.round<b.round)
	if me.snapshots.size()>30: me.snapshots.remove_at(1)
	save()

func code():
	return "POLIGON1."+Marshalls.raw_to_base64(JSON.stringify(me).to_utf8_buffer()).replace("+","-").replace("/","_").replace("=","")

func add(code_text):
	var raw=code_text.strip_edges()
	if not raw.begins_with("POLIGON1.") or raw.length()>100000: return "Проверьте код POLIGON1"
	raw=raw.substr(9).replace("-","+").replace("_","/")
	while raw.length()%4: raw+="="
	var p=JSON.parse_string(Marshalls.base64_to_raw(raw).get_string_from_utf8())
	if not p is Dictionary or not p.get("id") is String or not p.get("name") is String or not p.get("snapshots") is Array or typeof(p.get("rating")) not in [TYPE_INT,TYPE_FLOAT]: return "Неверные данные"
	if p.id==me.id: return "Это ваш собственный код"
	var re=RegEx.create_from_string("^[a-zA-Z0-9_-]{6,40}$")
	if not re.search(p.id) or p.snapshots.size()>30: return "Неверный профиль"
	var snaps=[]
	for s in p.snapshots:
		if not s is Dictionary or not s.get("units") is Array or not s.get("round") is float: return "Неверный снимок"
		var board=[]
		board.resize(23)
		for u in s.units:
			if not u is Dictionary or not u.get("id") is String or not u.get("pos") is float or not u.get("star") is float: return "Ошибка состава"
			var k=int(u.pos)-15
			if k<0 or k>=15 or board[k] or u.star<1 or u.star>3: return "Ошибка позиции"
			for i in C.roster.size():
				if C.roster[i].id==u.id: board[k]={"i":i,"star":int(u.star)}
			if not board[k]: return "Неизвестная модель"
		if board.count(null) in range(15,23): snaps.append({"round":int(s.round),"board":board})
	snaps.sort_custom(func(a,b):return a.round<b.round)
	friends=friends.filter(func(f):return f.id!=p.id)
	friends.push_front({"id":p.id,"name":p.name.strip_edges().left(24),"rating":clampi(int(p.rating),0,10000),"snaps":snaps})
	save()
	return "Профиль обновлён"

func ranked():
	var pool=friends.filter(func(f):return f.snaps.size()>0)
	pool.sort_custom(func(a,b):return abs(a.rating-me.rating)<abs(b.rating-me.rating))
	return null if pool.is_empty() else pool[0]

