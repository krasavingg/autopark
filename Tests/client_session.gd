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
	if g.panel=="welcome": g.act("welcome_skip",0)
	g.act("panel","rank")
	return g

func run():
	var g=open_game()
	if not check(g.name_edit.visible and g.name_edit.text.is_empty(),"no offline default"):return
	for bad in ["","  ","я","  КОМАНДИР  "]:
		g.online_login(bad)
		if not check(not g.online_busy and g.net.token.is_empty() and g.online_needs_name(),"reject "+bad):return
	var saved=[]
	g.net.guest_created.connect(func():
		saved.append(not g.net.is_authorized() and FileAccess.get_file_as_string(g.online_session_path)==g.net.token))
	g.online_login("  Иртыш  ")
	if not check(await wait_login(g) and saved==[true],"durable before socket auth"):return
	var id=g.online_profile.id
	var token=g.net.token
	if not check(g.online_profile.name=="Иртыш" and not g.name_edit.visible,"saved name"):return
	g._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	g.net.disconnect_session()
	g._online_disconnected(1006)
	await process_frame
	if not check(not g.name_edit.visible and not g.buttons.any(func(b):return b[1]=="online_login"),"no duplicate signup during outage"):return
	g.online_login("Дубликат")
	g._notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	if not check(await wait_login(g) and g.net.token==token and g.online_profile.id==id and g.online_profile.name=="Иртыш","same profile on resume"):return
	g.net.disconnect_session()
	g.queue_free()
	await process_frame
	g=open_game()
	if not check(not g.name_edit.visible and await wait_login(g) and g.net.token==token and g.online_profile.id==id and g.online_profile.name=="Иртыш","cold launch from disk"):return
	g._online_profile_changed({"id":id,"name":"Командир"})
	g.online_join()
	await process_frame
	if not check(g.panel=="rank" and g.name_edit.visible and not g.buttons.any(func(b):return b[1]=="online_join"),"legacy profile must choose name"):return
	g.net.disconnect_session()
	g._online_disconnected(4003)
	if not check(g.net.token.is_empty() and not FileAccess.file_exists(g.online_session_path),"invalidated session cleared"):return
	g.queue_free()
	await process_frame
	print("PASS: nickname required, HTTP persistence, disconnect, resume, cold launch, legacy name, revocation")
	quit(0)
