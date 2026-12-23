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
	g.act("career_check",0)
	assert(g.radio.playing and g.radio.stream.get_length()>0)
	g.act("career_option","voice")
	assert(not g.radio.playing)
	g.act("career_course",0)
	var steps=[["buy1",7],["buy2","buy0"],["buy3",3],["save","xp"],["buy4",2]]
	for j in 5:
		for action in steps[j]:
			await process_frame
			assert(g.buttons.any(func(b):return b[1]=="career_answer" and b[2]==action))
			g.act("career_answer",action)
		assert(g.drill_stage==2)
		g.act("career_answer","next")
	assert(g.drill.slots[7].star==2 and g.drill.lv==3 and g.drill.coins==8)
	for i in 350:
		g.update_course(.1)
		if i%15==0: await process_frame
		if g.lesson==5: break
	assert(g.lesson==5 and g.exercise.result>0)
	assert(0 in g.career.d.medals)
	for tab in 5:
		g.act("career_tab",tab)
		await process_frame
		for b in g.buttons: assert(Rect2(g.left,0,576-g.left,g.h).encloses(b[0]))
		if tab==0:
			g.act("career_paint",0)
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
	g.resume()
	assert(g.panel=="orders" and g.choices[1]==choice)
	g.act("career_order",choice)
	assert(g.panel=="" and g.orders[0]==[choice])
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
	print("PASS: winter, medals, hangar, course, doctrine resume, report, deduplication")
	g.queue_free()
	await process_frame
	quit()
