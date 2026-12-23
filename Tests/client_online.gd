extends SceneTree
# Full native UI and transport smoke test. Use isolated XDG_DATA_HOME and memory server.
var games=[]
var error_text=""
func _initialize():
	call_deferred("run")
func wait_until(condition:Callable,timeout_ms:int=10000):
	var end=Time.get_ticks_msec()+timeout_ms
	while Time.get_ticks_msec()<end:
		if condition.call(): return true
		await process_frame
	return false
func check(condition:bool,message:String):
	if not condition:
		printerr("FAIL: "+message+" "+error_text)
		quit(1)
	return condition
func run():
	for i in 4:
		var g=load("res://main.tscn").instantiate()
		root.add_child(g)
		g.online_session_path="user://online_qa_%d.dat"%i
		g.net.token=""
		g.net.failed.connect(func(code):error_text=code)
		games.append(g)
		if i==0:
			if not check(g.panel=="welcome","first launch onboarding"): return
		g.act("welcome_skip",0)
		g.act("panel","rank")
		g.name_edit.text="QA Player %d"%i
		g.act("online_login",0)
	if not check(await wait_until(func():return games.all(func(g):return g.net.is_authorized())), "login"): return
	for g in games: g.act("online_join",0)
	if not check(await wait_until(func():return games.all(func(g):return g.mode=="prep" and g.online_active)),"match start"):return
	var id=games[0].online_id
	for g in games:
		if not check(g.online_id==id and g.pairs[0][0]==0 and g.players[0].slots.size()==23,"same match and own side"):return
		var coins=g.players[0].coins
		g.act("buy",0)
		if not check(await wait_until(func():return g.players[0].coins<coins),"purchase acknowledged"):return
		g.act("slot",15)
		g.act("slot",0)
		if not check(await wait_until(func():return g.players[0].slots[0]!=null),"placement acknowledged"):return
		g.act("battle",0)
	if not check(await wait_until(func():return games.all(func(g):return g.mode=="battle")), "battle via ready"):return
	var first=games[0]
	if not check(await wait_until(func():return first.fields[first.view].units.size()>=2),"battle snapshot"):return
	# Watch a neighboring battle, then own pair.
	first.act("watch",1)
	if not check(await wait_until(func():return first.view==1 and first.fields[1].units.size()>=2),"watch neighboring pair"):return
	first.act("watch",0)
	if not check(await wait_until(func():return first.view==0),"return own field"):return
	# Android lifecycle logic, and then reconnect with the same account.
	first._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	if not check(not first.active,"pause"):return
	first._notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	if not check(first.active,"resume"):return
	var token=first.net.token
	first.net.disconnect_session()
	first.net.connect_session(token)
	if not check(await wait_until(func():return first.net.is_authorized() and first.online_id==id),"reconnect same game"):return
	if not check(await wait_until(func():return games.all(func(g):return g.turn>=2 or g.mode in ["result","end"]),45000),"round result"):return
	for g in games:
		if not check(g.report.size()==4 and g.players[0].coins>=0,"server result applied"):return
	print("PASS: first launch, four native scenes, real room, purchase, move, ready, battle, watch, lifecycle, reconnect, round result")
	for g in games:
		g.net.disconnect_session()
		g.queue_free()
	games.clear()
	await process_frame
	quit(0)
