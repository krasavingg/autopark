extends SceneTree
func _initialize(): call_deferred("run")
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
	g.act("reaction_toggle",0)
	assert(g.reaction_open and not g.paused())
	g.act("reaction_send",2)
	assert(g.reaction_marks.has(0) and g.reaction_marks[0].idx==2)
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
	print("PASS: release UI, player and bot reactions, no pause or rules changes")
	g.queue_free()
	await process_frame
	quit()
