extends Node
## Native transport for the authoritative multiplayer alpha.
## UI integration is intentionally separate from this component.
signal authenticated(profile: Dictionary)
signal queue_changed(queue: Variant)
signal match_changed(state: Dictionary)
signal rating_changed(result: Dictionary)
signal profile_changed(profile: Dictionary)
signal failed(code: String)
signal disconnected()

const RULES_VERSION := "native-0.2.4-online-0.1"
var api_url := ""
var token := ""
var profile: Dictionary = {}
var match_state: Dictionary = {}
var queue_state: Variant = null
var _peer := WebSocketPeer.new()
var _http := HTTPRequest.new()
var _was_connected := false
var _authorized := false
var _auth_sent := false
var _action_pending := false

func _ready() -> void:
	add_child(_http)
	_http.timeout = 10
	_http.request_completed.connect(_guest_result)

func configure(url: String) -> void:
	api_url = url.trim_suffix("/")

func guest_login(nickname: String) -> void:
	if not api_url.begins_with("https://") and not api_url.begins_with("http://"):
		failed.emit("BAD_SERVER_URL")
		return
	var err := _http.request(api_url + "/auth/guest", ["Content-Type: application/json"], HTTPClient.METHOD_POST, JSON.stringify({"name":nickname}))
	if err != OK:
		failed.emit("HTTP_REQUEST_FAILED")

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
	_was_connected = false
	_action_pending = false
	var ws_url := api_url.replace("https://", "wss://").replace("http://", "ws://") + "/ws"
	var err := _peer.connect_to_url(ws_url)
	if err != OK:
		failed.emit("WS_CONNECT_FAILED")

func _process(_delta: float) -> void:
	_peer.poll()
	var state := _peer.get_ready_state()
	if state == WebSocketPeer.STATE_OPEN:
		_was_connected = true
		while _peer.get_available_packet_count() > 0:
			var message: Variant = JSON.parse_string(_peer.get_packet().get_string_from_utf8())
			if message is Dictionary:
				_handle(message)
	elif state == WebSocketPeer.STATE_CLOSED and _was_connected:
		_was_connected = false
		_authorized = false
		_action_pending = false
		disconnected.emit()

func _handle(message: Dictionary) -> void:
	var data: Variant = message.get("data")
	match message.get("type"):
		"hello":
			if not data is Dictionary or data.get("rulesVersion") != RULES_VERSION:
				failed.emit("UPDATE_REQUIRED")
				_peer.close()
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
			_action_pending = false
			match_changed.emit(match_state)
		"rating":
			rating_changed.emit(data)
		"profile":
			profile = data
			profile_changed.emit(profile)
		"error":
			_action_pending = false
			failed.emit(str(data.get("code", "UNKNOWN_ERROR")))

func _send(message: Dictionary) -> bool:
	if _peer.get_ready_state() != WebSocketPeer.STATE_OPEN:
		return false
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
	if not _authorized or _action_pending or match_state.get("phase") != "prep":
		return false
	var me: Dictionary = match_state.players[int(match_state.me)]
	var command := args.duplicate()
	command["type"] = kind
	command["turn"] = int(match_state.round)
	command["revision"] = int(me.revision)
	_action_pending = _send({"type":"action", "action":command})
	return _action_pending

func disconnect_session() -> void:
	_peer.close()
	_authorized = false
	_action_pending = false
