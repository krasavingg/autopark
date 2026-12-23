extends SceneTree
# Regression: legacy local ranked saves and duels display "match continues"
# but have online_active=false, so testing only the server room missed them.
func _initialize():
	call_deferred("run")
func check(condition:bool,message:String):
	if not condition:
		printerr("FAIL: "+message)
		quit(1)
	return condition
func button(g,key):
	return g.buttons.any(func(b):return b[1]==key)
func run():
	var g=load("res://main.tscn").instantiate()
	root.add_child(g)
	g.net.configure("http://127.0.0.1:1")
	g.name_edit.text="Offline QA"
	g.act("nickname",0)
	g.act("welcome_skip",0)
	g.start(false,null,true)
	if not check(not g.online_active and not g.offline(),"legacy local ranked mode"):return
	# Persist and reload the old-style ranked game.
	g.act("menu",0)
	g.act("resume",0)
	g.act("options",0)
	await process_frame
	if not check(button(g,"local_leave"),"resumed ranked preparation leave button"):return
	g.act("local_leave",0)
	await process_frame
	if not check(g.panel=="local_leave_confirm" and button(g,"local_confirm_leave"),"local confirmation"):return
	# Preparation timer ends while the confirmation is open.
	g.launch(true)
	await process_frame
	if not check(g.mode=="battle" and g.panel=="local_leave_confirm","confirmation persists into battle"):return
	g.close()
	if not check(g.mode=="battle" and g.panel=="","cancel does not leave"):return
	g.act("options",0)
	await process_frame
	if not check(button(g,"local_leave"),"local ranked battle leave button"):return
	g.act("local_leave",0)
	g.act("local_confirm_leave",0)
	if not check(g.mode=="menu" and not FileAccess.file_exists(g.SAVE),"local surrender deletes match save"):return
	# Offline PvE retains the separate save-and-exit option.
	g.start()
	g.act("options",0)
	await process_frame
	if not check(button(g,"local_leave") and button(g,"menu"),"offline prep has both actions"):return
	g.act("menu",0)
	if not check(g.mode=="menu" and FileAccess.file_exists(g.SAVE),"save and exit preserves PvE"):return
	g.act("resume",0)
	g.launch(true)
	g.act("options",0)
	await process_frame
	if not check(button(g,"local_leave"),"offline battle leave button"):return
	g.act("local_leave",0)
	g.act("local_confirm_leave",0)
	if not check(g.mode=="menu" and not FileAccess.file_exists(g.SAVE),"offline battle abandon"):return
	# A local friend duel also runs without an authoritative online session.
	var board=[]
	board.resize(23)
	board[0]={"i":0,"star":1}
	g.start(false,{"name":"Друг","rating":1000,"snaps":[{"round":1,"board":board}]})
	g.act("options",0)
	await process_frame
	if not check(button(g,"local_leave"),"friend duel leave button"):return
	g.act("local_leave",0)
	g.act("local_confirm_leave",0)
	if not check(g.mode=="menu" and not FileAccess.file_exists(g.SAVE),"duel abandon"):return
	g.start()
	g.launch(true)
	for sim in g.fields: sim.result=-1
	g.finish()
	await process_frame
	if not check(g.mode=="result" and button(g,"local_leave"),"local round result leave button"):return
	g.act("local_leave",0)
	g.act("local_confirm_leave",0)
	if not check(g.mode=="menu" and not FileAccess.file_exists(g.SAVE),"round result abandon"):return
	g.start()
	g.launch(true)
	g.players[0].hp=1
	for sim in g.fields: sim.result=-1
	g.finish()
	await process_frame
	if not check(g.mode=="end" and button(g,"menu"),"local defeat exit"):return
	g.act("menu",0)
	if not check(g.mode=="menu","local defeat returns to menu"):return
	print("PASS: legacy ranked resume, preparation, timed battle transition, cancel, surrender, offline save and exit, PvE battle, friend duel, result and defeat")
	g.queue_free()
	await process_frame
	quit(0)
