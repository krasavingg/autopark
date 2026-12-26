extends SceneTree
func _initialize(): call_deferred("run")
func tap(g,point:Vector2):
	for pressed in [true,false]:
		var event=InputEventMouseButton.new()
		event.button_index=MOUSE_BUTTON_LEFT
		event.pressed=pressed
		event.position=g.to_global(point)
		g._unhandled_input(event)
func run():
	var g=load("res://main.tscn").instantiate()
	root.add_child(g)
	g.profile.sound=false
	g.net.configure("http://127.0.0.1:1")
	g.name_edit.text="Кадет"
	g.act("nickname",0)
	assert(g.profile.terms_version==1)
	g.act("welcome_skip",0)
	await process_frame
	g.panel="safety"
	g.redraw()
	await process_frame
	assert(g.buttons.any(func(b):return b[1]=="legal_link"))
	g.panel="recover"
	g.redraw()
	assert(g.name_edit.secret and g.name_edit.max_length==32)
	g.close()
	g.start()
	g.panel=""
	g.reaction_rng.seed=1234
	g._reaction_tick()
	var before=g.clock
	g.opened=true
	g.redraw()
	await process_frame
	assert(g.supply_visible())
	var lane=g._reaction_lane_point(g.MATCHUP_X,103.0)
	var half=g.REACTION_LANE_SIZE*.5
	assert(g.SUPPLY_RIGHT<lane.x-half and lane.x+half<g.MATCHUP_X)
	assert(g.buttons.filter(func(b):return b[1] in ["buy","roll","xp","freeze","store_close"]).all(func(b):return b[0].end.x<=g.SUPPLY_RIGHT))
	var history=[0,3000]
	assert(g._reaction_wait(history,6000)==54000)
	assert(g._reaction_wait(history,60000)==0 and history==[3000])
	var point=g.hq_point(false)
	assert(g.buttons.any(func(b):return b[1]=="reaction_toggle" and b[0].has_point(point)))
	tap(g,point)
	assert(g.reaction_open and not g.paused())
	await process_frame
	var sticker_buttons=g.buttons.filter(func(b):return b[1]=="reaction_send")
	assert(sticker_buttons.size()==6)
	assert(sticker_buttons.map(func(b):return b[2])==[0,1,2,3,4,5])
	assert(sticker_buttons.all(func(b):return b[0].size.y>=64))
	for i in sticker_buttons.size():
		var center=sticker_buttons[i][0].get_center()
		assert(absf(center.distance_to(point)-g.REACTION_ARC_RADIUS)<0.1)
		assert(center.y<point.y)
		assert(sticker_buttons[i][0].position.y>306 and sticker_buttons[i][0].end.y<g.h-97)
		for j in range(i+1,sticker_buttons.size()):
			assert(not sticker_buttons[i][0].intersects(sticker_buttons[j][0]))
	assert(sticker_buttons[2][0].position.y<sticker_buttons[0][0].position.y)
	var atlas=g.REACTION_ATLAS
	assert(atlas.get_width()%3==0 and atlas.get_height()%2==0)
	assert(atlas.get_image().get_pixel(0,0).a<0.1)
	var choice=g.buttons.filter(func(b):return b[1]=="reaction_send" and b[2]==2)[0]
	tap(g,choice[0].get_center())
	assert(not g.reaction_open and g.reaction_marks.has(0) and g.reaction_marks[0].idx==2)
	# A second click cannot bypass the 3s cooldown, and a third cannot
	# bypass the 60s sliding window.
	g.act("reaction_toggle",0)
	await process_frame
	assert(not g.buttons.any(func(b):return b[1]=="reaction_send"))
	assert(g.buttons.filter(func(b):return b[1]=="reaction_noop").size()==6)
	assert(g.buttons.any(func(b):return b[1]=="reaction_mute"))
	assert(g.buttons.any(func(b):return b[1]=="reaction_close"))
	g._send_reaction(3)
	assert(g.reaction_history.size()==1)
	g.reaction_history[0]=Time.get_ticks_msec()-3100
	g._send_reaction(3)
	assert(g.reaction_history.size()==2)
	g._send_reaction(4)
	assert(g.reaction_history.size()==2 and g.reaction_marks[0].idx==3)
	g.reaction_open=false
	g.tick(0.1)
	assert(g.clock<before)
	for i in 50:
		g.bot_reaction_next=0
		g._reaction_tick()
		if g.reaction_marks.keys().any(func(k):return k>0):break
	assert(g.reaction_marks.keys().any(func(k):return k>0))
	g.act("reaction_mute",0)
	assert(g.reaction_marks.is_empty() and not g.profile.reactions_enabled)
	g.act("reaction_mute",0)
	assert(g.profile.reactions_enabled)
	g.act("store_close",0)
	await process_frame
	tap(g,g.hq_point(false))
	assert(g.reaction_open)
	g.act("watch",1)
	await process_frame
	assert(not g.reaction_open and not g.buttons.any(func(b):return b[1]=="reaction_toggle"))
	g.act("watch",0)
	g.players[0].slots[0]={"i":0,"star":1}
	g.launch()
	g.panel=""
	g.redraw()
	await process_frame
	assert(g.mode=="battle")
	g.reaction_history.clear()
	tap(g,g.hq_point(false))
	assert(g.reaction_open and not g.paused())
	await process_frame
	assert(g.buttons.filter(func(b):return b[1]=="reaction_send").size()==6)
	g.act("reaction_close",0)
	assert(not g.reaction_open)
	print("PASS: radial reaction picker and compact cooldown, lane, shop, HQ taps, rolling window, bots and uninterrupted timer")
	g.queue_free()
	await process_frame
	quit()
