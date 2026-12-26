extends SceneTree
func _initialize(): call_deferred("run")

func hit(g,key):
	return g.buttons.filter(func(b):return b[1]==key)[0][0].get_center()

func pointer(g,point,down):
	var e=InputEventMouseButton.new()
	e.button_index=MOUSE_BUTTON_LEFT
	e.position=g.to_global(point)
	e.pressed=down
	g._unhandled_input(e)

func tap(g,point):
	pointer(g,point,true)
	pointer(g,point,false)

func run():
	var g=load("res://main.tscn").instantiate()
	root.add_child(g)
	g.net.configure("http://127.0.0.1:1")
	g.profile.sound=false
	g.profile.music=false
	g.name_edit.text="Тест доктрин"
	g.act("nickname",0)
	g.act("welcome_skip",0)
	g.start()
	g.turn=3
	g.players[0].slots[7]={"i":1,"star":1}
	g.launch()
	for i in 600:
		g.tick(.1)
		if g.mode!="battle": break
	await process_frame
	assert(g.panel=="result")
	tap(g,hit(g,"career_report"))
	g._set_reaction(0,2)
	await process_frame
	await process_frame
	assert(g.panel=="report" and g.buttons.any(func(b):return b[1]=="close"))
	tap(g,hit(g,"close"))
	await process_frame
	tap(g,hit(g,"next"))
	await process_frame
	g.queue_redraw()
	await process_frame
	assert(g.panel=="orders" and g.buttons.size()==3 and g.buttons.all(func(b):return b[1]=="career_order"))
	var chosen=g.choices[1]
	tap(g,g.buttons[1][0].get_center())
	assert(g.panel=="" and g.orders[0]==[chosen])
	await process_frame
	tap(g,hit(g,"career_report"))
	assert(g.panel=="report" and g.career.number==3)
	# The server changes rounds while a finger is still on the old report button.
	var players=[]
	for i in 4:
		players.append({"id":str(i),"name":"Player","bot":false,"slots":[],"ready":false,"hp":40,"lv":3})
	var state={"id":"qa","me":0,"round":8,"phase":"result","serverTime":0,"deadline":4000,"results":null,"players":players,"pairs":[[0,1],[2,3]],"stock":null}
	g.online_active=true
	g.online_id="qa"
	g.career.number=8
	g._online_state(state)
	await process_frame
	var old=hit(g,"career_report")
	pointer(g,old,true)
	state.merge({"phase":"prep","round":9,"choices":[1,2,3],"deadline":54000},true)
	g._online_state(state)
	pointer(g,old,false)
	await process_frame
	assert(g.panel=="orders" and g.buttons.size()==3)
	g.close()
	assert(g.panel=="orders")
	state.choices=[]
	state.orders=[2]
	g._online_state(state)
	assert(g.panel=="" and g.orders[0]==[2])
	g.act("career_report",0)
	state.choices=[4,5,6]
	g._online_state(state)
	assert(g.panel=="orders")
	g.panel="leave_confirm"
	g._online_state(state)
	assert(g.panel=="leave_confirm")
	g.close()
	assert(g.panel=="orders")
	g.queue_free()
	await process_frame
	print("PASS: round report, live reactions, offline selection and ranked doctrine transitions")
	quit()
