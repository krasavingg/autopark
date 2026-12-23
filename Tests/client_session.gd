extends SceneTree
# Run with isolated user:// and a local memory API. Never print the token.
func _initialize():
	call_deferred("run")

func check(condition:bool,message:String):
	if not condition:
		printerr("FAIL: "+message)
		quit(1)
	return condition

func wait_login(g):
	var end=Time.get_ticks_msec()+12000
	while not g.net.is_authorized() and Time.get_ticks_msec()<end:
		await process_frame
	return g.net.is_authorized()

func open_game():
	var g=load("res://main.tscn").instantiate()
	root.add_child(g)
	return g

func run():
	var g=open_game()
	g.close()
	g.act("new",0)
	if not check(g.panel=="identify" and g.name_edit.visible and g.name_edit.text.is_empty(),"no offline default or skip"):return
	for bad in ["","  ","я","  КОМАНДИР  ","а\u200bб","\u00a0\u00a0","\u00a0Командир\u00a0"]:
		g.submit_nickname(bad)
		if not check(not g.online_busy and g.net.token.is_empty() and g.panel=="identify","reject "+bad):return
	var saved=[]
	g.net.guest_created.connect(func():
		saved.append(not g.net.is_authorized() and FileAccess.get_file_as_string(g.online_session_path)==g.net.token))
	var api=g.net.api_url
	g.net.configure("http://127.0.0.1:1")
	g.submit_nickname("  Иртыш  ")
	if not check(g.panel=="welcome" and g.profile.me.name=="Иртыш","training available offline"):return
	g.act("welcome_skip",0)
	var deadline=Time.get_ticks_msec()+12000
	while g.online_busy and Time.get_ticks_msec()<deadline: await process_frame
	if not check(not g.profile.signup_key.is_empty() and g.net.token.is_empty(),"signup queued"):return
	g.net.configure(api)
	g.online_resume()
	deadline=Time.get_ticks_msec()+12000
	while g.online_busy and Time.get_ticks_msec()<deadline: await process_frame
	if not check(saved==[true] and not g.net.is_authorized() and g.profile.signup_key.is_empty(),"durable signup before ranked play, no open socket"):return
	g.show_panel("account")
	if not check(await wait_login(g),"open profile"):return
	var id=g.online_profile.id
	var token=g.net.token
	if not check(g.online_profile.name=="Иртыш" and not g.name_edit.visible,"saved name"):return
	g.show_panel("rename")
	g.submit_nickname("Командир")
	if not check(g.panel=="rename" and g.profile.me.name=="Иртыш","invalid rename"):return
	g.submit_nickname("Ангара")
	deadline=Time.get_ticks_msec()+5000
	while g.online_busy and Time.get_ticks_msec()<deadline: await process_frame
	if not check(g.panel=="account" and g.profile.me.name=="Ангара" and g.online_profile.id==id and g.profile.rank_cache.name=="Ангара" and g.net.token==token,"rename on the same account"):return
	g.show_panel("rank")
	g._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	g.net.disconnect_session()
	g._online_disconnected(1006)
	await process_frame
	if not check(not g.name_edit.visible and not g.buttons.any(func(b):return b[1]=="online_login"),"no duplicate signup during outage"):return
	g.submit_nickname("Дубликат")
	g._notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	if not check(await wait_login(g) and g.net.token==token and g.online_profile.id==id and g.online_profile.name=="Ангара","same profile on resume"):return
	g.net.disconnect_session()
	g.queue_free()
	await process_frame
	g=open_game()
	if not check(g.panel=="" and g.profile.me.name=="Ангара" and not g.name_edit.visible,"cached name skips prompt"):return
	g.show_panel("rank")
	if not check(await wait_login(g) and g.net.token==token and g.online_profile.id==id and g.online_profile.name=="Ангара","cold launch from disk"):return
	# Simulate upgrading from the old build, with a session but no name cache.
	g.net.disconnect_session()
	g.profile.rank_cache={}
	g.profile.me.name="Командир"
	g.profile.save()
	g.queue_free()
	await process_frame
	g=open_game()
	if not check(await wait_login(g) and g.panel=="" and g.profile.me.name=="Ангара" and g.online_profile.id==id,"restore old ranked profile before asking for a name"):return
	g.net.disconnect_session()
	g._online_disconnected(4003)
	if not check(g.net.token.is_empty() and not FileAccess.file_exists(g.online_session_path),"invalidated session cleared"):return
	g.queue_free()
	await process_frame
	print("PASS: name gate, offline signup, durable registration, rename, reconnect, cold launch, migration and revocation")
	quit(0)
