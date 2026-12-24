extends SceneTree
# Integration test with a disposable memory API, isolated XDG_DATA_HOME.
var games=[]
func _initialize(): call_deferred("run")
func wait_for(check:Callable):
	var until=Time.get_ticks_msec()+6000
	while Time.get_ticks_msec()<until:
		if check.call(): return true
		await process_frame
	return false
func run():
	for i in 4:
		var g=load("res://main.tscn").instantiate()
		g.profile.me.name="Командир"
		g.profile.rank_cache={}
		g.profile.signup_key=""
		g.profile.taught=false
		root.add_child(g)
		g.online_session_path="user://social_%d.dat"%i
		g.name_edit.text="Social %d"%i
		g.act("nickname",0)
		g.act("welcome_skip",0)
		g.act("panel","friends")
		games.append(g)
	assert(await wait_for(func():return games.all(func(g):return g.net.is_authorized() and g.net.supports_party)))
	var a=games[0]
	var b=games[1]
	var c=games[2]
	await process_frame
	assert(not a.buttons.any(func(button):return button[1] in ["copy","paste","duel"]))
	a.name_edit.text=b.net.profile.name
	a.act("friend_add",0)
	assert(await wait_for(func():return a.contacts.get("outgoing",[]).size()==1))
	assert(await wait_for(func():return b.inbox.any(func(n):return n.kind=="friend_request")))
	b.act("panel","notifications")
	assert(await wait_for(func():return b.inbox_unread==1))
	await process_frame
	assert(b.buttons.any(func(button):return button[1]=="inbox_read_all"))
	b.act("inbox_open",b.inbox[0])
	assert(b.panel=="friends" and b.social_tab==2)
	assert(await wait_for(func():return b.inbox_unread==0 and b.contacts.get("incoming",[]).size()==1))
	b.act("friend_change",["add",a.net.profile.name,a.net.profile.id])
	assert(await wait_for(func():return b.contacts.get("friends",[]).size()==1))
	a.net.social()
	assert(await wait_for(func():return a.contacts.get("friends",[]).size()==1))
	await process_frame
	assert(a.buttons.any(func(button):return button[1]=="friend_party"))
	a.act("friend_note",a.contacts.friends[0])
	a.name_edit.text="Коллега"
	a.act("friend_note_save",0)
	assert(await wait_for(func():return a.contacts.friends[0].get("note")=="Коллега"))
	a.act("friend_chat",a.contacts.friends[0])
	b.act("friend_chat",b.contacts.friends[0])
	await process_frame
	a.name_edit.text="Привет! Проверяем чат друзей."
	a.act("friend_send",0)
	assert(await wait_for(func():return a.friend_messages.size()==1 and b.friend_messages.size()==1))
	assert(await wait_for(func():return b.inbox.any(func(n):return n.kind=="direct_message")))
	a.act("friend_back",0)
	b.act("friend_back",0)
	a.act("friend_party",["invite",b.net.profile.id])
	assert(await wait_for(func():return b.net.party_state.get("invite") is Dictionary))
	b.act("friend_party",["accept",a.net.profile.id])
	assert(await wait_for(func():return a.net.party_state.get("members",[]).size()==2))
	a.act("online_join",0)
	assert(await wait_for(func():return a.panel=="online_queue" and b.panel=="online_queue" and b.online_found==2))
	c.act("panel","rank")
	games[3].act("panel","rank")
	c.act("online_join",0)
	games[3].act("online_join",0)
	assert(await wait_for(func():return games.all(func(g):return g.online_active and g.mode=="prep")))
	assert(games.all(func(g):return g.online_id==a.online_id))
	print("PASS: redesigned friends, requests, private notes, direct chat, group invitation and four-player match")
	for g in games: g.queue_free()
	await process_frame
	quit()
