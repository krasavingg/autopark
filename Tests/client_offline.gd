extends SceneTree
var g
func _initialize():
	call_deferred("run")
func run():
	g=load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	assert(g.panel=="identify" and g.name_edit.visible)
	g.net.configure("http://127.0.0.1:1")
	g.name_edit.text="Offline QA"
	g.act("nickname",0)
	assert(g.panel=="welcome")
	g.act("welcome_skip",0)
	assert(g.profile.taught and g.panel=="")
	await process_frame
	assert(g.buttons.any(func(b):return b[1]=="max_channel"))
	g.profile.sound=false
	g.profile.music=false
	g.start()
	g.players[0].slots[7]={"i":5,"star":3}
	for p in g.players.slice(1):
		p.slots.fill(null)
		p.slots[7]={"i":0,"star":1}
	g.launch()
	var saw_delay=false
	var saw_salvo=false
	for i in 500:
		g.tick(.1)
		if g.mode!="battle": break
		if g.fields[0].result!=null and g.strikes[0]<0 and g.strike_delays[0]>0: saw_delay=true
		if g.strikes[0]>0:
			assert(g.strike_delays[0]==0.0)
			assert(g.fields[0].traces.is_empty())
			saw_salvo=true
	assert(saw_delay and saw_salvo)
	g._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	assert(not g.active)
	g._notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	assert(g.active and g.press.is_empty())
	print("PASS: onboarding, MAX button, final projectile delay, HQ barrage, lifecycle")
	g.queue_free()
	g=null
	await process_frame
	quit(0)
