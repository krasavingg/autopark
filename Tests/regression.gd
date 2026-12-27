extends SceneTree
func _initialize():
	call_deferred("run")
func run():
	var g=load("res://main.tscn").instantiate()
	root.add_child(g)
	g.start()
	var p=g.players[0]
	p.coins=100
	for i in 8: assert(g.buy(p,i%4))
	assert(g.buy(p,0))
	assert(p.slots.count({"i":0,"star":2})==1)
	assert(p.slots.count({"i":0,"star":1})==0)
	assert(p.coins==85)
	print("PASS full reserve merge")
	g.show_panel("odds")
	await process_frame
	await process_frame
	g.act("panel","catalog")
	await process_frame
	await process_frame
	for i in g.C.roster.size():
		g.info=i
		g.show_panel("preview")
		await process_frame
		await process_frame
		var b=g.Fight.new()
		b.add_side([{"i":i,"star":1}],0)
		b.add_side([{"i":0,"star":1}],1)
		b.units[0].hp*=.5
		b.units[0].rage=100
		b.units[1].p=Vector2(0,2)
		b.step()
		assert(b.events.size()==1)
	print("PASS 36 casts + previews")
	g.close()
	g.start()
	var samples=[]
	var teams=[]
	for k in 4:
		var team=[]
		for j in 8: team.append({"i":(j+4*k)%g.C.roster.size(),"star":2})
		teams.append(team)
	for trial in 10:
		var fields=[]
		for pair in 2:
			var b=g.Fight.new()
			b.add_side(teams[pair*2],0)
			b.add_side(teams[pair*2+1],1)
			fields.append(b)
		for j in 100:
			var us=Time.get_ticks_usec()
			for sim in fields: sim.step()
			samples.append(Time.get_ticks_usec()-us)
	samples.sort()
	print("1000 paired steps, microseconds median ",samples[500]," p95 ",samples[950])
	g.queue_free()
	await process_frame
	quit()
