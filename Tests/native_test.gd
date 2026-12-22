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
	await frames()
	print("size ",g.h)
	for panel in ["friends","rank","help","catalog","card","preview"]:
		g.show_panel(panel)
		await frames()
	g.close()
	g.start(true)
	await tap(55,315)
	assert(g.selected==15)
	await tap(230,517)
	await tap(144,315)
	await tap(330,516)
	assert(g.count_field(g.players[0])==2)
	for panel in ["syn","odds","catalog","history","enemy","help"]:
		g.show_panel(panel)
		await frames()
	g.close()
	await tap(401,856)
	assert(g.mode=="battle")
	for j in 35:
		g.tick(.1)
		await process_frame
	g.act("watch",1)
	await frames()
	g.skip()
	g.act("watch",0)
	await frames()
	if g.mode=="battle": g.skip()
	await frames()
	assert(g.mode=="result")
	g.resume()
	assert(g.mode=="result" and g.panel=="result")
	await frames()
	g.act("journal",0)
	await frames()
	g.close()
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
			while g.mode=="battle":
				g.view=1 if g.strikes[0]==0 else 0
				g.skip()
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
