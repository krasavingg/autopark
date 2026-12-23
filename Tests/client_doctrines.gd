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
		# Simulate separate devices in this test's isolated user directory.
		var g=load("res://main.tscn").instantiate()
		g.profile.me.name="Командир"
		g.profile.rank_cache={}
		g.profile.signup_key=""
		g.profile.taught=false
		root.add_child(g)
		g.online_session_path="user://online_qa_%d.dat"%i
		g.net.token=""
		g.net.failed.connect(func(code):error_text=code)
		games.append(g)
		if not check(g.panel=="identify","first launch needs a name"):return
		g.name_edit.text="QA Player %d"%i
		g.act("nickname",0)
		if not check(g.panel=="welcome","onboarding follows naming"):return
		g.act("welcome_skip",0)
		g.act("panel","rank")
	if not check(await wait_until(func():return games.all(func(g):return g.net.is_authorized())), "login"): return
	for g in games: g.act("online_join",0)
	if not check(await wait_until(func():return games.all(func(g):return g.mode=="prep" and g.online_active)),"match start"):return
	for g in games:
		g.act("buy",0)
		if not check(await wait_until(func():return g.players[0].slots[15]!=null),"buy"): return
		g.net.action("move",{"from":15,"to":2})
		if not check(await wait_until(func():return g.players[0].slots[2]!=null),"move"): return
	for round_no in range(1,4):
		for g in games: g.act("battle",0)
		if not check(await wait_until(func():return games.all(func(g):return g.mode=="prep" and g.turn==round_no+1),48000),"next round"): return
	var draft=games[0].choices.duplicate()
	for j in 4:
		var g=games[j]
		if not check(g.panel=="orders" and draft.size()==3 and g.choices==draft and g.career.d.rounds==3,"shared draft"):return
		var selected=draft[j%3]
		g.act("career_order",selected)
		if not check(await wait_until(func():return g.panel=="" and g.orders[0]==[selected]),"confirmed"):return
	var first=games[0]
	var token=first.net.token
	first.net.disconnect_session()
	first.net.connect_session(token)
	if not check(await wait_until(func():return first.net.is_authorized() and first.orders[0]==[draft[0]] and first.choices.is_empty()),"order survives reconnect"):return
	for g in games:
		g.net.disconnect_session()
		g.queue_free()
	await process_frame
	print("PASS: four clients, common online draft, independent choices, reconnect")
	quit()
