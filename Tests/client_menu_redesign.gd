extends SceneTree
# Run with isolated user data. Covers real draw-generated hitboxes and
# catalog navigation without a server or modification of player economy.
var g
func _initialize(): call_deferred("run")
func check(ok,message):
	if not ok:
		printerr("FAIL: "+message)
		quit(1)
	return ok
func button(key,arg=null):
	return g.buttons.any(func(b):return b[1]==key and (arg==null or b[2]==arg))
func safe_buttons():
	var area=Rect2(g.left,0,576-g.left,g.h)
	return g.buttons.all(func(b):return area.encloses(b[0]))
func run():
	g=load("res://main.tscn").instantiate()
	root.add_child(g)
	g.net.configure("http://127.0.0.1:1")
	g.name_edit.text="Offline QA"
	g.act("nickname",0)
	g.act("welcome_skip",0)
	g.net.token=""
	for dims in [Vector2(853,479),Vector2(1080,612),Vector2(1480,680)]:
		g.fit(Rect2(Vector2.ZERO,dims))
		g.close()
		await process_frame
		if not check(button("panel","rank") and button("new") and button("panel","library") and not button("panel","help") and safe_buttons(),"ranked CTA, one route to rules, safe main menu"):return
		if not check(button("panel","account"),"profile shortcut"):return
		g.show_panel("account")
		await process_frame
		if not check(not g.name_edit.visible and safe_buttons(),"profile card"):return
		var security=g.buttons.filter(func(b):return b[1]=="safety_open")[0][0]
		var cross=g.buttons.filter(func(b):return b[1]=="close")[0][0]
		if not check(security.end.x<cross.position.x and security.end.y<g.modal.position.y+174+79 and absf(security.get_center().y-cross.get_center().y)<2,"security fits header"):return
		g.act("safety_open",0)
		await process_frame
		if not check(g.panel=="safety","open safety"):return
		g.close()
		g.show_panel("rank")
		await process_frame
		if not check(not g.name_edit.visible and not button("online_login") and safe_buttons(),"no duplicate name prompt"):return
		g.panel="online_queue"
		g.online_found=2
		g.online_deadline=Time.get_ticks_msec()+30000
		g.redraw()
		await process_frame
		if not check(button("online_cancel") and not g.name_edit.visible and safe_buttons(),"queue layout and cancel"):return
		g.panel="rank"
		g.show_panel("library")
		await process_frame
		if not check(button("panel","catalog") and button("panel","schools") and button("panel","economy") and button("panel","help") and safe_buttons(),"knowledge navigation"):return
		g.show_panel("catalog")
		for nation in g.C.NATIONS:
			g.act("catalog_nation",nation)
			await process_frame
			var entries=g.buttons.filter(func(b):return b[1]=="inspect")
			if not check(entries.size()==6 and entries.all(func(b):return g.C.roster[b[2]].nation==nation) and safe_buttons(),"six models and current school"):return
			g.act("inspect",entries[0][2])
			await process_frame
			if not check(g.panel=="card" and button("rank_view",3) and button("panel","preview") and safe_buttons(),"knowledge unit detail"):return
			g.act("rank_view",3)
			g.show_panel("preview")
			await process_frame
			if not check(button("panel","card") and safe_buttons(),"ability demo"):return
			g.close()
			g.close()
			await process_frame
			if not check(g.panel=="catalog" and g.catalog_nation==nation,"return to same school"):return
		for section in ["schools","economy","help"]:
			g.show_panel(section)
			await process_frame
			if not check(safe_buttons() and button("panel","library"),"section "+section):return
		g.close()
		await process_frame
	g.start()
	g.act("options",0)
	await process_frame
	if not check(button("music") and button("sound") and button("menu") and button("local_leave") and button("close") and safe_buttons(),"offline pause, save, exit and resume"):return
	g.act("local_leave",0)
	await process_frame
	if not check(button("local_confirm_leave") and safe_buttons(),"destructive confirmation"):return
	g.close()
	if not check(g.mode=="prep" and g.panel=="","cancel exit"):return
	print("PASS: new menus, ranked login/queue, knowledge sections, 36 models, rank and preview navigation, pause and exit")
	g.music.stop()
	g.fx.stop()
	g.impact.stop()
	g.queue_free()
	await process_frame
	quit(0)
