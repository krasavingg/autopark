extends SceneTree
# Real memory-server WebSocket room; an injected authoritative-looking snapshot
# separately exercises the defeat UI without waiting for many combat rounds.
var games=[]
func _initialize():
	call_deferred("run")
func wait_until(condition:Callable,timeout_ms:int=12000):
	var end=Time.get_ticks_msec()+timeout_ms
	while Time.get_ticks_msec()<end:
		if condition.call(): return true
		await process_frame
	return false
func check(condition:bool,message:String):
	if not condition:
		printerr("FAIL: "+message)
		quit(1)
	return condition
func button(g,key):
	return g.buttons.any(func(b):return b[1]==key)
func run():
	for i in 4:
		# Simulate separate devices in this test's isolated user directory.
		var g=load("res://main.tscn").instantiate()
		g.profile.me.name="Командир"
		g.profile.rank_cache={}
		g.profile.signup_key=""
		g.profile.taught=false
		root.add_child(g)
		g.online_session_path="user://leave_qa_%d.dat"%i
		g.net.token=""
		games.append(g)
		if not check(g.panel=="identify","first launch needs a name"):return
		g.name_edit.text="Leave QA %d"%i
		g.act("nickname",0)
		if not check(g.panel=="welcome","onboarding follows naming"):return
		g.act("welcome_skip",0)
		g.act("panel","rank")
	if not check(await wait_until(func():return games.all(func(g):return g.net.is_authorized())), "login"):return
	for g in games: g.act("online_join",0)
	if not check(await wait_until(func():return games.all(func(g):return g.online_active and g.mode=="prep")),"room"):return
	var first=games[0]
	var room=first.online_id
	var old=first.net.match_state.duplicate(true)
	first.act("options",0)
	await process_frame
	if not check(first.panel=="options" and button(first,"online_leave"),"leave button in menu"):return
	first.act("online_leave",0)
	await process_frame
	if not check(first.panel=="leave_confirm" and button(first,"online_confirm_leave"),"confirmation"):return
	first.close()
	if not check(first.panel=="" and first.online_active,"cancel does not leave"):return
	# Simulate a transient natural elimination snapshot from the server.
	var defeated=old.duplicate(true)
	defeated.players[int(defeated.me)].hp=0
	defeated.players[int(defeated.me)].eliminatedRound=1
	defeated.phase="result"
	first._online_state(defeated)
	await process_frame
	if not check(first.panel=="eliminated" and button(first,"online_confirm_leave") and button(first,"online_spectate"),"immediate defeat prompt"):return
	var next_round=defeated.duplicate(true)
	next_round.phase="prep"
	next_round.round=2
	first._online_state(next_round)
	if not check(first.panel=="eliminated","defeat prompt persists across rounds"):return
	first.act("online_spectate",0)
	if not check(first.panel=="","spectate stays in match"):return
	first._online_state(next_round)
	if not check(first.panel=="","no repeated elimination prompt"):return
	# Restore prep and start a real server battle. Keep the options window
	# open across the phase change to cover the missing-button report.
	first._online_state(old)
	for g in games:
		var coins=g.players[0].coins
		g.act("buy",0)
		if not check(await wait_until(func():return g.players[0].coins<coins),"purchase acknowledged"):return
		g.act("slot",15)
		g.act("slot",0)
		if not check(await wait_until(func():return g.players[0].slots[0]!=null),"placement acknowledged"):return
		g.act("battle",0)
		if g==first: g.act("options",0)
	if not check(await wait_until(func():return games.all(func(g):return g.mode=="battle")),"real battle started"):return
	await process_frame
	if not check(first.panel=="options" and button(first,"online_leave"),"menu and leave button survive real battle transition"):return
	first.act("online_leave",0)
	if not check(first.panel=="leave_confirm","real surrender confirmation"):return
	first.act("online_confirm_leave",0)
	if not check(first.panel=="leaving","wait for acknowledgement"):return
	if not check(await wait_until(func():return not first.online_active and first.mode=="menu"),"ack returns to main menu"):return
	first._online_state(old)
	if not check(first.mode=="menu" and not first.online_active,"late old snapshot ignored"):return
	if not check(await wait_until(func():return games[1].players.any(func(p):return p.id==first.online_profile.id and p.hp==0)),"other clients observe elimination"):return
	first.act("panel","rank")
	first.act("online_join",0)
	if not check(await wait_until(func():return first.panel=="online_queue" and first.net.queue_state is Dictionary),"new queue before old room ends"):return
	# Two additional exits finish the old room and persist the first player's
	# rating without replacing their queue screen.
	for idx in [1,2]:
		var g=games[idx]
		g.act("options",0)
		g.act("online_leave",0)
		g.act("online_confirm_leave",0)
		if not check(await wait_until(func():return not g.online_active),"additional exit"):return
	if not check(await wait_until(func():return first.online_profile.games==1),"rating profile after leave"):return
	if not check(first.panel=="online_queue" and first.mode=="menu","old result does not reopen room"):return
	if not check(await wait_until(func():return games[3].mode=="end"),"remaining winner sees match end"):return
	games[3].act("online_leave",0)
	if not check(await wait_until(func():return games[3].mode=="menu" and not games[3].online_active),"winner can leave"):return
	print("PASS: online leave button, confirmation, cancel, defeat prompt, spectate, server acknowledgement, immediate requeue, deferred rating, winner exit")
	for g in games:
		g.net.disconnect_session()
		g.queue_free()
	await process_frame
	quit(0)
