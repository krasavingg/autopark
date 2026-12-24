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
	var a=games[0]
	var b=games[1]
	a.show_panel("friends")
	b.show_panel("friends")
	if not check(await wait_until(func():return a.contacts.has("friends") and b.contacts.has("friends")),"friends connected"):return
	a.name_edit.text="qa player 1"
	a.act("friend_add",0)
	if not check(await wait_until(func():return a.contacts.outgoing.size()==1),"send request by nickname"):return
	b.act("friend_tab",2)
	if not check(await wait_until(func():return b.contacts.incoming.size()==1),"incoming request"):return
	var sender=b.contacts.incoming[0]
	b.act("friend_change",["add",sender.name,sender.id])
	if not check(await wait_until(func():return b.contacts.friends.size()==1),"accepted"):return
	a.act("friend_refresh",0)
	if not check(await wait_until(func():return a.contacts.friends.size()==1),"confirmed friendship"):return
	for client in [a,b]: client.act("panel","rank")
	for g in games: g.act("online_join",0)
	if not check(await wait_until(func():return games.all(func(g):return g.mode=="prep" and g.online_active)),"match start"):return
	var id=games[0].online_id
	var buyer=games[0]
	await process_frame
	if not check(buyer.chat.visible,"chat enabled by server"):return
	games[3].chat.mute.pressed.emit()
	buyer.chat.toggle()
	buyer.chat.submit("Всем привет!")
	if not check(await wait_until(func():return games[2].chat.lines.size()==1),"match chat delivered"):return
	if not check(games[2].chat.lines[0].ends_with("Всем привет!") and games[2].chat.unread==1 and games[3].chat.lines.is_empty(),"unread and muted"):return
	buyer.chat.toggle()
	if not check(not buyer.synergy_side(1).known,"enemy scouting unavailable in first preparation"):return
	# Buy and sell through the actual owned-unit card, waiting for the
	# authoritative slot and coin update rather than applying a client reward.
	var money=buyer.players[0].coins
	buyer.act("buy",0)
	if not check(await wait_until(func():return buyer.players[0].slots[15]!=null),"reserve purchase"):return
	buyer.tap_slot(15)
	await process_frame
	if not check(buyer.panel=="card" and buyer.buttons.any(func(b):return b[1]=="card_sell") and buyer.owned_card_valid(),"online owned card"):return
	buyer.act("card_sell",0)
	if not check(await wait_until(func():return buyer.players[0].slots[15]==null and buyer.players[0].coins==money),"server acknowledges card sale and coins"):return
	var starts={}
	for g in games:
		var slot=[0,3,7,14][int(g.net.match_state.me)]
		if not check(g.pairs.size()==2 and g.pairs[0][1]!=0 and not g.online_bye,"real own pair during preparation"):return
		if not check(g.online_id==id and g.pairs[0][0]==0 and g.players[0].slots.size()==23,"same match and own side"):return
		var coins=g.players[0].coins
		var offer=0
		while offer<g.shop.size() and g.shop[offer]<0: offer+=1
		g.act("buy",offer)
		if not check(await wait_until(func():return g.players[0].coins<coins),"purchase acknowledged"):return
		g.tap_slot(15)
		await process_frame
		if not check(g.panel=="card" and g.owned_card_valid(),"online card for purchased vehicle"):return
		g.act("card_move",0)
		g.tap_slot(slot)
		if not check(await wait_until(func():return g.players[0].slots[slot]!=null),"placement acknowledged"):return
		# The first battle packet may be followed by movement in the same frame.
		g.net.match_changed.connect(func(s):
			if s.phase=="battle" and not starts.has(g):
				var own=g.fields[g.view].units.filter(func(u):return u.side==0)
				starts[g]=g.view==0 and own.size()==1 and own[0].p==Vector2(slot%5,3+slot/5) and own[0].i==g.players[0].slots[slot].i)
		g.act("battle",0)
		if g!=games.back():
			if not check(await wait_until(func():return g.players[0].ready),"ready acknowledged"):return
			g.act("watch",1)
			if not check(g.view==1,"scout other pair before launch"):return
	if not check(await wait_until(func():return games.all(func(g):return g.mode=="battle")), "battle via ready"):return
	if not check(starts.size()==4 and not starts.values().has(false),"all four slots and tank models match on tick zero"):return
	var first=games[0]
	if not check(first.synergy_side(1).known and first.synergy_side(1).board.filter(func(u):return u!=null).size()==1,"enemy synergies use revealed battle composition"):return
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
		if not check(g.finish_text in ["Победа","Поражение","Ничья"],"participant result, not a bye"):return
		if not check(g.report.size()==4 and g.players[0].coins>=0,"server result applied"):return
		if not check(g.career.number==1 and g.career.rows.size()==2 and g.career.d.rounds==1,"personal report and progress"):return
	print("PASS: first launch, four native scenes, real room, purchase, move, ready, battle, watch, lifecycle, reconnect, round result")
	for g in games:
		g.net.disconnect_session()
		g.queue_free()
	games.clear()
	await process_frame
	quit(0)
