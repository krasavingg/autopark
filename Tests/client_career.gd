extends SceneTree
func _initialize(): call_deferred("run")
func run():
	var g=load("res://main.tscn").instantiate()
	root.add_child(g)
	g.profile.sound=false
	g.net.configure("http://127.0.0.1:1")
	g.name_edit.text="Кадет"
	g.act("nickname",0)
	g.act("welcome_skip",0)
	await process_frame
	assert(not g.buttons.any(func(b):return b[1]=="teach"))
	assert(g.buttons.any(func(b):return b[1]=="career_course"))
	# Disabled narration is now removed from runtime. Legacy saved preference
	# remains harmless; no player or eager-loaded clip survives.
	assert(not g.get_property_list().any(func(p):return p.name=="radio"))
	g.career.d.voice=true
	g.act("career_option","voice")
	assert(g.career.d.voice)
	g.act("career_course",0)
	assert(g.course_active and g.wide_prep())
	for round_no in [1,2]:
		while g.mode=="prep":
			await process_frame
			var goal=g.course_goal()
			assert(g.buttons.any(func(b):return b[1]==goal[0]))
			if goal[0]=="slot":
				g.tap_slot(15)
				assert(g.panel=="card")
				g.act("card_move",0)
				g.tap_slot(goal[1])
			else: g.act(goal[0],goal[1])
		assert(g.mode=="battle")
		if round_no==1: assert(g.players[0].coins==8)
		for i in 500:
			g.tick(.1)
			if g.mode!="battle": break
		assert(g.mode=="result" and g.panel=="result" and g.career.rows.size()>0)
		await process_frame
		if round_no==1: assert(g.report[1]==1)
		assert(g.career.d.rounds==0 and not FileAccess.file_exists(g.SAVE))
		g.act("next",0)
	assert(not g.course_active and g.mode=="menu" and 0 in g.career.d.medals)
	for tab in 5:
		g.act("career_tab",tab)
		await process_frame
		for b in g.buttons: assert(Rect2(g.left,0,576-g.left,g.h).encloses(b[0]))
		if tab==0:
			g.act("career_paint",0)
			g.act("career_swatch",4)
			g.act("career_apply",0)
			assert(g.career.model(0).paint==0)
			await process_frame
			g.act("career_swatch",1)
			g.act("career_apply",0)
			g.act("career_rotate",0)
			await process_frame
			assert(g.career.model(0).paint==1)
	g.close()
	g.start()
	g.turn=4
	g.prepare()
	await process_frame
	assert(g.choices.size()==3 and g.panel=="orders")
	var choice=g.choices[1]
	assert(not g.paused())
	var before=g.clock
	g.tick(0.1)
	assert(is_equal_approx(g.clock,before-0.1))
	g.resume()
	assert(g.panel=="orders" and g.choices[1]==choice)
	before=g.clock
	g.act("career_order",choice)
	assert(g.panel=="" and g.orders[0]==[choice])
	assert(is_equal_approx(g.clock,before))
	g.opened=false
	g.selected=0
	g.players[0].slots[0]={"i":2,"star":3}
	g.players[0].slots[5]={"i":4,"star":2}
	await process_frame
	g.launch()
	for j in 500:
		g.tick(.1)
		if j%10==0: await process_frame
		if g.mode!="battle": break
	assert(g.career.number==4 and g.career.d.rounds==1)
	g.act("career_report",0)
	await process_frame
	g.act("page",1)
	await process_frame
	g.close()
	var c=load("res://career.gd").new()
	assert(c.d.rounds==1 and c.model(0).paint==1)
	c.record(g.fields[0].units,false,4,0,40,false,g.operation+"/4")
	assert(c.d.rounds==1)
	c.d.winter=498
	c.record(g.fields[0].units,false,5,0,40,false,"winter",g.Winter.END_UNIX-1)
	assert(c.d.rewards==5 and 10 in c.d.medals)
	var xp=c.d.winter
	c.record(g.fields[0].units,false,6,0,40,false,"post",g.Winter.END_UNIX)
	assert(c.d.winter==xp)
	g.start()
	g.turn=4
	g.prepare()
	var fallback=g.choices[0]
	g.clock=0.05
	g.tick(0.1)
	assert(g.mode=="battle" and g.panel=="" and g.choices.is_empty())
	assert(g.orders[0]==[fallback])
	for side in range(1,4): assert(g.orders[side].size()==1)
	print("PASS: winter, medals, hangar, course, doctrine timer/resume/timeout, report, deduplication")
	g.queue_free()
	await process_frame
	quit()

