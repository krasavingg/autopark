extends SceneTree
var g
func _initialize():
	call_deferred("test")
func frames():
	await process_frame
	await process_frame
func tap(x,y):
	await frames()
	for down in [true,false]:
		var e=InputEventMouseButton.new()
		e.position=g.to_global(Vector2(x,y))
		e.button_index=MOUSE_BUTTON_LEFT
		e.pressed=down
		g._unhandled_input(e)
func test():
	g=load("res://main.tscn").instantiate()
	root.add_child(g)
	g.net.configure("http://127.0.0.1:1")
	g.name_edit.text="Комбат"
	g.act("nickname",0)
	g.act("welcome_skip",0)
	await frames()
	print("size ",g.h)
	for panel in ["friends","rank","help","catalog","card","preview"]:
		g.show_panel(panel)
		await frames()
	g.close()
	await frames()
	g.start(true)
	for step in 2: g.act("guide_next",0)
	g.close()
	await frames()
	for i in 2:
		g.act("buy",i)
		assert(g.selected==15)
		await frames()
		var target=g.buttons.filter(func(b):return b[1]=="slot" and b[2]==i)[0][0].get_center()
		await tap(target.x,target.y)
	assert(g.count_field(g.players[0])==2)
	for step in 2: g.act("guide_next",0)
	for panel in ["syn","odds","catalog","history","enemy","help"]:
		g.show_panel(panel)
		await frames()
	g.close()
	await frames()
	var ready=g.buttons.filter(func(b):return b[1]=="battle")[0][0].get_center()
	await tap(ready.x,ready.y)
	assert(g.mode=="battle")
	for j in 35:
		g.tick(.1)
		await process_frame
	g.act("watch",1)
	await frames()
	g.tick(.1)
	g.act("watch",0)
	await frames()
	for step in 500:
		if g.mode!="battle": break
		g.tick(.1)
	await frames()
	assert(g.mode=="result")
	g.resume()
	assert(g.mode=="result" and g.panel=="result")
	await frames()
	g.act("journal",0)
	await frames()
	g.close()
	await frames()
	g.act("next",0)
	await frames()
	g.resume()
	assert(g.turn==2)
	g.clock=.01
	g.tick(.1)
	assert(g.mode=="battle")
	for j in 450: g.tick(.1)
	assert(g.mode=="result")
	g.resume()
	assert(g.mode=="result" and g.panel=="result")
	await frames()
	var code=g.profile.code()
	g.profile.me.id="local12345"
	print(g.profile.add(code))
	assert(g.profile.ranked())
	g.start(false,g.profile.ranked(),true)
	g.show_panel("enemy")
	await frames()
	print("UI, timer, save, code, duel PASS")
	var start=Time.get_ticks_usec()
	var rounds=0
	for k in 6:
		g.start()
		for j in 80:
			g.ai(g.players[0])
			g.launch(true)
			for step in 500:
				if g.mode!="battle": break
				g.tick(.1)
			assert(g.mode in ["result","end"])
			rounds+=1
			if g.mode=="end": break
			g.act("next",0)
		print("game ",k," ",g.mode," ",g.turn)
		assert(g.mode=="end")
	print("PASS ",rounds," rounds ",(Time.get_ticks_usec()-start)/1000,"ms")
	g.music.stop()
	g.fx.stop()
	g.impact.stop()
	g.queue_free()
	await create_timer(.4).timeout
	quit()
