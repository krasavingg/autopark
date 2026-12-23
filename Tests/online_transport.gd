extends SceneTree
# Run with Godot 4.8 and the NestJS memory-mode test server.
const Client = preload("res://online_client.gd")
var clients: Array = []
var error_text := ""

func _initialize() -> void:
	call_deferred("run")

func wait_until(condition: Callable, timeout_ms: int = 10000) -> bool:
	var deadline := Time.get_ticks_msec() + timeout_ms
	while Time.get_ticks_msec() < deadline and error_text.is_empty():
		if condition.call():
			return true
		await process_frame
	return false

func abort(message: String) -> void:
	printerr(message + " " + error_text)
	quit(1)

func run() -> void:
	var url := OS.get_environment("TANK_TEST_URL")
	if url.is_empty():
		url = "http://127.0.0.1:3100"
	for i in range(4):
		var client = Client.new()
		root.add_child(client)
		clients.append(client)
		client.failed.connect(func(code): error_text = code)
		client.authenticated.connect(func(_profile): client.join_queue())
		client.configure(url)
		client.guest_login("Godot QA " + str(i))
	if not await wait_until(func(): return clients.all(func(c): return not c.match_state.is_empty())):
		abort("No match")
		return
	var match_id = clients[0].match_state.id
	for client in clients:
		if client.match_state.id != match_id or client.match_state.players.any(func(p): return p.bot):
			abort("Unexpected room")
			return
	var first = clients[0]
	var own: Dictionary = first.match_state.players[int(first.match_state.me)]
	var revision := int(own.revision)
	var coins := int(own.coins)
	if not first.action("buy", {"slot":0}):
		abort("Cannot send action")
		return
	if not await wait_until(func(): return int(first.match_state.players[int(first.match_state.me)].revision) > revision):
		abort("No purchase acknowledgment")
		return
	if int(first.match_state.players[int(first.match_state.me)].coins) >= coins:
		abort("Purchase did not reduce coins")
		return
	for client in clients:
		client.disconnect_session()
	print("PASS: Godot HTTP login, 4 real WebSocket connections, room, authoritative purchase")
	quit(0)
