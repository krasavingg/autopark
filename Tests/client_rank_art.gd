extends SceneTree
func _initialize(): call_deferred("run")
func run():
	for rank in preload("res://arena.gd").UPGRADES:
		for tex in rank:
			var atlas=tex.get_image()
			assert(atlas.get_size()==Vector2i(1536,768))
			for i in 18:
				var used=atlas.get_region(Rect2i(i%6*256,i/6*256,256,256)).get_used_rect()
				assert(used.size.x>90 and used.size.y>90 and used.position.x>0 and used.position.y>0)
	var g=load("res://main.tscn").instantiate()
	root.add_child(g)
	g.career.d.voice=false
	g.net.configure("http://127.0.0.1:1")
	g.name_edit.text="Комбат"
	g.act("nickname",0)
	g.act("welcome_skip",0)
	g.start()
	for i in 4: g.players[i].hp=[1,50,9,9][i]
	g.redraw()
	await process_frame
	assert(g.standings()==[1,2,3,0])
	assert(range(4).map(g.standing_number)==["4","1","2","2"])
	var rows=g.buttons.filter(func(b):return b[1]=="watch")
	assert(rows.size()==g.pairs.size())
	for i in g.pairs.size(): assert(rows.any(func(b):return b[2]==i))
	g.players[1].hp=0
	assert(g.standings()==[2,3,0,1] and g.standing_number(1)=="–")
	g.online_active=true
	g.online_global=[2,3,1,0]
	assert(g.standings()==[3,2,0,1])
	g.online_active=false
	g.queue_free()
	await create_timer(.25).timeout
	print("PASS: rank sprites, HP standings and watch targets")
	quit()
