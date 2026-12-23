extends Node
## Native transport for the authoritative multiplayer alpha.
signal authenticated(profile: Dictionary)
signal queue_changed(queue: Variant)
signal match_changed(state: Dictionary)
signal rating_changed(result: Dictionary)
signal profile_changed(profile: Dictionary)
signal failed(code: String)
signal disconnected(code: int)

const RULES_VERSION := "native-0.2.5-online-0.2"
var api_url := ""
var token := ""
var profile: Dictionary = {}
var match_state: Dictionary = {}
var queue_state: Variant = null
var _peer := WebSocketPeer.new()
var _http := HTTPRequest.new()
var _running := false
var _authorized := false
var _auth_sent := false
var _action_pending := false
var _pending_revision := -1
var _pending_turn := -1
var _connect_deadline := 0

func _ready() -> void:
	add_child(_http)
	_http.timeout = 10
	_http.request_completed.connect(_guest_result)

func configure(url: String) -> void:
	api_url = url.trim_suffix("/")

func is_authorized() -> bool:
	return _authorized

func action_pending() -> bool:
	return _action_pending

func guest_login(nickname: String) -> void:
	if not api_url.begins_with("https://") and not api_url.begins_with("http://"):
		failed.emit("BAD_SERVER_URL")
		return
	var err := _http.request(api_url + "/auth/guest", ["Content-Type: application/json"], HTTPClient.METHOD_POST, JSON.stringify({"name":nickname}))
	if err != OK: failed.emit("HTTP_REQUEST_FAILED")

func _guest_result(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or code != 201:
		failed.emit("GUEST_LOGIN_FAILED_%d" % code)
		return
	var data: Variant = JSON.parse_string(body.get_string_from_utf8())
	if not data is Dictionary or not data.get("token") is String:
		failed.emit("BAD_AUTH_RESPONSE")
		return
	token = data.token
	connect_session(token)

func connect_session(access_token: String) -> void:
	token = access_token
	_peer.close()
	_peer = WebSocketPeer.new()
	_peer.inbound_buffer_size = 512 * 1024
	_peer.outbound_buffer_size = 64 * 1024
	_authorized = false
	_auth_sent = false
	_action_pending = false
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
	if state == WebSocketPeer.STATE_CLOSED or (not _authorized and Time.get_ticks_msec()>_connect_deadline):
		var code=_peer.get_close_code()
		_peer.close()
		_running=false
		_authorized=false
		_action_pending=false
		disconnected.emit(code)

func _handle(message: Dictionary) -> void:
	var data: Variant = message.get("data")
	match message.get("type"):
		"hello":
			if not data is Dictionary or data.get("rulesVersion") != RULES_VERSION:
				failed.emit("UPDATE_REQUIRED")
				disconnect_session()
			elif not _auth_sent:
				_auth_sent = _send({"type":"auth", "token":token, "rulesVersion":RULES_VERSION})
		"authenticated":
			_authorized = true
			profile = data
			authenticated.emit(profile)
		"queue":
			queue_state = data
			queue_changed.emit(data)
		"match":
			match_state = data
			if _action_pending:
				var own: Dictionary = data.players[int(data.me)]
				if data.phase!="prep" or int(data.round)!=_pending_turn or int(own.revision)>_pending_revision:
					_action_pending=false
			match_changed.emit(match_state)
		"rating": rating_changed.emit(data)
		"profile":
			profile = data
			profile_changed.emit(profile)
		"error":
			_action_pending = false
			failed.emit(str(data.get("code", "UNKNOWN_ERROR")))

func _send(message: Dictionary) -> bool:
	if not _running or _peer.get_ready_state() != WebSocketPeer.STATE_OPEN: return false
	return _peer.send_text(JSON.stringify(message)) == OK

func join_queue() -> bool:
	return _authorized and _send({"type":"join"})

func cancel_queue() -> bool:
	return _authorized and _send({"type":"cancel"})

func sync_state() -> bool:
	return _authorized and _send({"type":"sync"})

func watch_field(index: int) -> bool:
	return _authorized and _send({"type":"watch", "field":index})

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
