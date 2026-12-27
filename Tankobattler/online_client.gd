extends Node
## Native transport for the authoritative multiplayer alpha.
signal chat_received(data:Dictionary)
signal safety_received(data:Dictionary)
signal safety_result(data:Dictionary)
signal recovery_received(code:String)
signal account_result(kind:String,ok:bool,data:Dictionary)
signal reaction_received(data:Dictionary)
signal reaction_wait_received(data:Dictionary)
var supports_safety=false
var supports_reactions=false
var safety:Dictionary={}
var terms_required=false
var _account_http=HTTPRequest.new()
var _account_action=""

signal notifications_received(data:Dictionary)
signal notification_received(data:Dictionary)
signal push_registered(data:Dictionary)
signal career_received(data:Dictionary)
var supports_career=false
var push_ready:Variant=null
var supports_notifications=false
var supports_telemetry=false
var activity_events:Array=[]
var next_activity_event=0
const ACTIVITY_FILE="user://analytics_pending.json"

func _save_activity_events():
	var file=FileAccess.open(ACTIVITY_FILE,FileAccess.WRITE)
	if file: file.store_string(JSON.stringify(activity_events))

func track_event(operation:String,kind:String):
	if token.is_empty() or operation.is_empty(): return
	var event={"owner":token.sha256_text(),"operation":operation,"kind":kind}
	if not activity_events.has(event):
		activity_events.append(event)
		if activity_events.size()>100: activity_events.pop_front()
		_save_activity_events()

func track_activity(state:String,version:String)->bool:
	return supports_telemetry and _authorized and _send({"type":"activity","mode":state,"version":version})

func _flush_activity_events():
	if not supports_telemetry or not _authorized or Time.get_ticks_msec()<next_activity_event: return
	next_activity_event=Time.get_ticks_msec()+2000
	for event in activity_events:
		if event is Dictionary and event.get("owner")==token.sha256_text():
			_send({"type":"activity_event","operation":event.get("operation"),"kind":event.get("kind")})
			break


signal party_received(data:Dictionary)
signal direct_received(kind:String,data:Dictionary)
var supports_party=false
var supports_direct=false
var party_state:Dictionary={}
signal social_received(data:Dictionary)
var supports_social=false
signal guest_created
signal authenticated(profile: Dictionary)
signal queue_changed(queue: Variant)
signal match_changed(state: Dictionary)
signal match_left(match_id: String)
signal rating_changed(result: Dictionary)
signal profile_changed(profile: Dictionary)
signal failed(code: String)
signal disconnected(code: int)
signal leaderboard_changed

const RULES_VERSION := "fronts-0.7.0"
var api_url := ""
var release_channel="unknown"
var release_code=0
var token := ""
var profile: Dictionary = {}
var supports_chat=false
var match_state: Dictionary = {}
var queue_state: Variant = null
var _peer := WebSocketPeer.new()
var _http := HTTPRequest.new()
var _signup_only := false
var _leaderboard_http := HTTPRequest.new()
var _rank_http := HTTPRequest.new()
var leaderboard: Array = []
var leaderboard_loading := false
var leaderboard_error := false
var own_rank: Dictionary = {}
var own_rank_loading := false
var own_rank_error := ""
var _running := false
var _authorized := false
var _auth_sent := false
var _action_pending := false
var _pending_revision := -1
var _pending_turn := -1
var _connect_deadline := 0
var _sync_deadline := 0

func _ready() -> void:
	if FileAccess.file_exists(ACTIVITY_FILE):
		var pending:Variant=JSON.parse_string(FileAccess.get_file_as_string(ACTIVITY_FILE))
		if pending is Array: activity_events=pending.slice(-100)
	add_child(_account_http)
	_account_http.timeout=12
	_account_http.max_redirects=0
	_account_http.request_completed.connect(_account_completed)
	add_child(_http)
	_http.timeout = 10
	_http.max_redirects = 0
	_http.request_completed.connect(_guest_result)
	for request in [_leaderboard_http, _rank_http]:
		add_child(request)
		request.timeout = 10
		request.body_size_limit = 128 * 1024
		request.max_redirects = 0
	_leaderboard_http.request_completed.connect(_leaderboard_result)
	_rank_http.request_completed.connect(_rank_result)

func load_leaderboard() -> void:
	# Separate HTTP requests: viewing the public leaderboard never starts a match
	# or interferes with guest login / the WebSocket connection.
	_leaderboard_http.cancel_request()
	_rank_http.cancel_request()
	leaderboard = []
	own_rank = {}
	leaderboard_loading = true
	leaderboard_error = false
	own_rank_loading = not token.is_empty()
	own_rank_error = ""
	if _leaderboard_http.request(api_url + "/leaderboard") != OK:
		leaderboard_loading = false
		leaderboard_error = true
	if own_rank_loading:
		if _rank_http.request(api_url + "/me/rank", ["Authorization: Bearer " + token]) != OK:
			own_rank_loading = false
			own_rank_error = "Не удалось получить ваше место"
	leaderboard_changed.emit()

func _is_rank_profile(value: Variant) -> bool:
	if not value is Dictionary or not value.get("id") is String or not value.get("name") is String:
		return false
	for key in ["rating", "games", "wins"]:
		var n: Variant = value.get(key)
		if typeof(n) not in [TYPE_INT, TYPE_FLOAT] or n < 0:
			return false
	return true

func _leaderboard_result(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	leaderboard_loading = false
	var data: Variant = JSON.parse_string(body.get_string_from_utf8()) if result == HTTPRequest.RESULT_SUCCESS and code == 200 else null
	leaderboard_error = not data is Array
	if not leaderboard_error:
		for entry in data.slice(0, 50):
			if not _is_rank_profile(entry):
				leaderboard_error = true
				leaderboard.clear()
				break
			leaderboard.append(entry)
	leaderboard_changed.emit()

func _rank_result(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	own_rank_loading = false
	var data: Variant = JSON.parse_string(body.get_string_from_utf8()) if result == HTTPRequest.RESULT_SUCCESS and code == 200 else null
	if _is_rank_profile(data) and data.has("place") and (data.place == null or (typeof(data.place) in [TYPE_INT, TYPE_FLOAT] and data.place >= 1)):
		own_rank = data
	else:
		own_rank_error = "Войдите снова в рейтинговую игру" if code == 401 else "Не удалось получить ваше место"
	leaderboard_changed.emit()

func configure(url: String) -> void:
	api_url = url.trim_suffix("/")

func is_authorized() -> bool:
	return _authorized

func action_pending() -> bool:
	return _action_pending

func guest_login(nickname: String, signup_key: String = "", terms_version:int=0) -> void:
	if not api_url.begins_with("https://") and not api_url.begins_with("http://"):
		failed.emit("BAD_SERVER_URL")
		return
	var payload := {"name":nickname,"termsVersion":terms_version}
	_signup_only = not signup_key.is_empty()
	if _signup_only: payload.signupKey = signup_key
	var err := _http.request(api_url + "/auth/guest", ["Content-Type: application/json"], HTTPClient.METHOD_POST, JSON.stringify(payload))
	if err != OK: failed.emit("HTTP_REQUEST_FAILED")

func _guest_result(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or code != 201:
		failed.emit("GUEST_LOGIN_FAILED_%d" % code)
		return
	var data: Variant = JSON.parse_string(body.get_string_from_utf8())
	if not data is Dictionary or not data.get("token") is String or data.token.length()!=43 or not _is_rank_profile(data.get("profile")):
		failed.emit("BAD_AUTH_RESPONSE")
		return
	token = data.token
	profile = data.profile
	guest_created.emit()
	if not _signup_only: connect_session(token)

func connect_session(access_token: String) -> void:
	token = access_token
	_peer.close()
	_peer = WebSocketPeer.new()
	_peer.inbound_buffer_size = 512 * 1024
	_peer.outbound_buffer_size = 64 * 1024
	_authorized = false
	party_state={}
	supports_party=false
	supports_direct=false
	supports_notifications=false
	supports_telemetry=false
	supports_career=false
	supports_safety=false
	supports_reactions=false
	safety={}
	push_ready=null
	_auth_sent = false
	_action_pending = false
	_sync_deadline=0
	_connect_deadline=Time.get_ticks_msec()+12000
	var ws_url := api_url.replace("https://", "wss://").replace("http://", "ws://") + "/ws"
	var err := _peer.connect_to_url(ws_url)
	_running=err==OK
	if err != OK: failed.emit("WS_CONNECT_FAILED")

func _process(_delta: float) -> void:
	if not _running: return
	_peer.poll()
	var state := _peer.get_ready_state()
	if state == WebSocketPeer.STATE_OPEN:
		while _peer.get_available_packet_count() > 0:
			var message: Variant = JSON.parse_string(_peer.get_packet().get_string_from_utf8())
			if message is Dictionary: _handle(message)
		_flush_activity_events()
	if state == WebSocketPeer.STATE_CLOSED or (not _authorized and Time.get_ticks_msec()>_connect_deadline):
		var code=_peer.get_close_code()
		_peer.close()
		_running=false
		_authorized=false
		_action_pending=false
		party_state={}
		party_received.emit(party_state)
		disconnected.emit(code)
	# Respect explicit session close codes even if a sync was outstanding.
	elif _sync_deadline>0 and Time.get_ticks_msec()>_sync_deadline:
		connect_session(token)

func _handle(message: Dictionary) -> void:
	var data: Variant = message.get("data")
	match message.get("type"):
		"safety":
			if data is Dictionary:
				safety=data
				terms_required=data.get("required",false)
				safety_received.emit(data)
		"safety_result":
			if data is Dictionary: safety_result.emit(data)
		"recovery_code":
			if data is Dictionary and data.get("code") is String: recovery_received.emit(data.code)
		"reaction":
			if data is Dictionary and data.get("matchId")==match_state.get("id",""):
				reaction_received.emit(data)
		"reaction_wait":
			if data is Dictionary and data.get("matchId")==match_state.get("id",""):
				reaction_wait_received.emit(data)
		"career":
			if data is Dictionary: career_received.emit(data)
		"activity_event_ack":
			if data is Dictionary:
				activity_events=activity_events.filter(func(e):return not e is Dictionary or e.get("owner")!=token.sha256_text() or e.get("operation")!=data.get("operation") or e.get("kind")!=data.get("kind"))
				_save_activity_events()
		"notifications":
			if data is Dictionary: notifications_received.emit(data)
		"notification":
			if data is Dictionary: notification_received.emit(data)
		"push_registered":
			if data is Dictionary: push_registered.emit(data)
		"chat","chat_wait":
			if data is Dictionary and data.get("matchId")==match_state.get("id",""):
				chat_received.emit(data)
		"party":
			if data is Dictionary:
				party_state=data
				party_received.emit(data)
		"direct_history","direct_message","direct_error":
			if data is Dictionary: direct_received.emit(message.type,data)
		"social":
			if data is Dictionary: social_received.emit(data)
		"hello":
			supports_safety=data is Dictionary and data.get("safety",false)
			supports_reactions=data is Dictionary and data.get("reactions",false)
			terms_required=data is Dictionary and data.get("termsRequired",false)
			supports_notifications=data is Dictionary and data.get("notifications",false)
			supports_career=data is Dictionary and data.get("career",false)
			push_ready=data.get("pushReady") if data is Dictionary else null
			supports_telemetry=data is Dictionary and data.get("telemetry",false)
			supports_party=data is Dictionary and data.get("party",false)
			supports_direct=data is Dictionary and data.get("direct",false)
			supports_social=data is Dictionary and data.get("social",false)
			supports_chat=data is Dictionary and data.get("chat",false)
			if not data is Dictionary or data.get("rulesVersion") != RULES_VERSION:
				failed.emit("UPDATE_REQUIRED")
				disconnect_session()
			elif not _auth_sent:
				_auth_sent = _send({"type":"auth", "battleFrames":true, "token":token, "rulesVersion":RULES_VERSION,"telemetry":supports_telemetry,"channel":release_channel,"versionCode":release_code})
		"authenticated":
			_authorized = true
			# Authentication is always followed by either match or queue.
			_sync_deadline=Time.get_ticks_msec()+5000
			profile = data
			authenticated.emit(profile)
		"queue":
			_sync_deadline=0
			match_state={}
			_action_pending=false
			queue_state = data
			queue_changed.emit(data)
		"battle_frame":
			if match_state.get("phase")!="battle" or data.id!=match_state.get("id") or data.round!=match_state.round or data.watch!=match_state.watch:
				resume_session()
				return
			# Keep the private roster and economy from our own full snapshot.
			var units=[]
			for u in data.battle.units:
				units.append({"uid":u[0],"i":u[1],"star":u[2],"side":u[3],"p":{"x":u[4],"y":u[5]},
					"hp":u[6],"maxhp":u[7],"angle":u[8],"cast_at":u[9],"rage":u[10],"shield":u[11],"aux":u[12],"dealt":u[13]})
			data.battle.units=units
			var next=match_state.duplicate()
			for key in ["serverTime","battleStatuses","battle"]: next[key]=data[key]
			match_state=next
			match_changed.emit(match_state)
		"match":
			_sync_deadline=0
			match_state = data
			if _action_pending:
				var own: Dictionary = data.players[int(data.me)]
				if data.phase!="prep" or int(data.round)!=_pending_turn or int(own.revision)>_pending_revision:
					_action_pending=false
			match_changed.emit(match_state)
		"match_left":
			if data is Dictionary and data.get("matchId") is String:
				if match_state.get("id","")==data.matchId:
					match_state={}
					_action_pending=false
				match_left.emit(data.matchId)
		"rating": rating_changed.emit(data)
		"profile":
			profile = data
			profile_changed.emit(profile)
		"error":
			_action_pending = false
			failed.emit(str(data.get("code", "UNKNOWN_ERROR")))

func social(action="",nickname="",target=""):
	return supports_social and _authorized and _send({"type":"social","action":action,"name":nickname,"target":target})

func party(action:String,target:String="")->bool:
	return supports_party and _authorized and _send({"type":"party","action":action,"target":target})

func presence(available:bool,styles:Array)->bool:
	return supports_party and _authorized and _send({"type":"presence","available":available,"styles":styles})

func friend_note(target:String,note:String)->bool:
	return supports_direct and _authorized and _send({"type":"note","target":target,"note":note})

func direct(kind:String,target:String,body:String="")->bool:
	return supports_direct and _authorized and _send({"type":kind,"target":target,"text":body})

func send_chat(room:String,body:String)->bool:
	return supports_chat and _authorized and room==match_state.get("id") and _send({"type":"chat","matchId":room,"text":body})

func _send(message: Dictionary) -> bool:
	if not _running or _peer.get_ready_state() != WebSocketPeer.STATE_OPEN: return false
	return _peer.send_text(JSON.stringify(message)) == OK

func rename_profile(nickname: String) -> bool:
	return _authorized and _send({"type":"set_name","name":nickname})

func resume_session() -> void:
	if not _authorized or _sync_deadline>0: return
	if sync_state():
		_sync_deadline=Time.get_ticks_msec()+5000
	else:
		connect_session(token)

func join_queue(styles: Array = []) -> bool:
	return _authorized and _send({"type":"join","styles":styles})

func cancel_queue() -> bool:
	return _authorized and _send({"type":"cancel"})

func sync_state() -> bool:
	return _authorized and _send({"type":"sync"})

func leave_match(match_id: String) -> bool:
	return _authorized and _send({"type":"leave","matchId":match_id})

func watch_field(index: int) -> bool:
	return _authorized and _send({"type":"watch", "field":index, "round":int(match_state.round)})

func action(kind: String, args: Dictionary = {}) -> bool:
	if not _authorized or _action_pending or match_state.get("phase") != "prep": return false
	var me: Dictionary = match_state.players[int(match_state.me)]
	var command := args.duplicate()
	command["type"] = kind
	command["turn"] = int(match_state.round)
	command["revision"] = int(me.revision)
	_pending_revision=command.revision
	_pending_turn=command.turn
	_action_pending = _send({"type":"action", "action":command})
	return _action_pending

func disconnect_session() -> void:
	_peer.close()
	_running=false
	_authorized=false
	_action_pending=false

func notifications()->bool:
	return supports_notifications and _authorized and _send({"type":"notifications"})

func read_notification(id:String)->bool:
	return supports_notifications and _authorized and _send({"type":"notification_read","id":id})

func register_push(installation:String,device_token:String,social:bool,system:bool)->bool:
	return supports_notifications and _authorized and _send({"type":"push_register","installation":installation,"token":device_token,"social":social,"system":system})


func sync_career(data:Dictionary,base:int)->bool:
	return supports_career and _authorized and _send({"type":"career_sync","data":data,"base":base})

func get_career()->bool:
	return supports_career and _authorized and _send({"type":"career_get"})


func safety_action(kind:String,target:String="",value:Variant=null)->bool:
	if not supports_safety or not _authorized: return false
	var body={"type":kind}
	if kind=="terms_accept": body.version=1
	if kind=="block":
		body.target=target
		body.block=bool(value)
	if kind=="report":
		body.target=target
		body.kind=value[0]
		body.message=value[1]
	return _send(body)

func can_communicate()->bool:
	return not terms_required or int(safety.get("terms",0))>=1

func reaction(room:String,idx:int)->bool:
	return supports_reactions and _authorized and can_communicate() and _send({"type":"reaction","matchId":room,"reaction":idx})

func account_request(kind:String,code:String="")->bool:
	if _account_action!="" or kind not in ["recover","delete"]: return false
	if kind=="delete" and token.is_empty(): return false
	_account_action=kind
	var headers=PackedStringArray(["Content-Type: application/json"])
	if kind=="delete": headers.append("Authorization: Bearer "+token)
	var result=_account_http.request(api_url+("/auth/recover" if kind=="recover" else "/me/delete"),headers,HTTPClient.METHOD_POST,JSON.stringify({"code":code} if kind=="recover" else {"confirmation":"DELETE"}))
	if result!=OK: _account_action=""
	return result==OK

func _account_completed(result:int,code:int,_headers:PackedStringArray,body:PackedByteArray):
	var kind=_account_action
	_account_action=""
	var data:Variant=JSON.parse_string(body.get_string_from_utf8()) if result==HTTPRequest.RESULT_SUCCESS else null
	var ok=code==201 and data is Dictionary
	if kind=="recover":
		ok=ok and data.get("token") is String and data.token.length()==43 and _is_rank_profile(data.get("profile"))
	elif kind=="delete": ok=ok and data.get("deleted",false)==true
	account_result.emit(kind,ok,data if data is Dictionary else {})
