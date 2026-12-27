extends SceneTree
const C=preload("res://catalog.gd")
const Fight=preload("res://battle.gd")
func _initialize(): call_deferred("run")
func run():
	seed(707)
	var g=load("res://main.tscn").instantiate()
	root.add_child(g)
	g.profile.sound=false
	g.panel=""
	assert(C.roster.size()==36 and C.NATIONS.size()==6)
	for j in 6:
		var key=C.NATIONS.keys()[j]
		var group=C.NATIONS[key]
		var field=[]
		for k in 6: field.append({"i":j*6+k,"star":1})
		var a=((j+1)%6)*6
		field.append({"i":a,"star":1})
		field.append({"i":a,"star":2})
		assert(Fight.bonus(field,"nation",key,group)==group.values[2])
		field[7].i=a+1
		assert(Fight.bonus(field,"nation",key,group)==group.combined)
	var seen={}
	for n in 240:
		g.start()
		var keys=g.armies.duplicate()
		keys.sort()
		seen[",".join(keys)]=true
		var counts=[0,0,0,0,0,0]
		for d in C.roster:
			if d.nation in keys: counts[d.cost]+=1
		assert(counts==[0,6,3,3,3,3])
		for j in g.BUILDS.size():
			for i in g.available_build(j): assert(C.roster[i].nation in keys)
		for i in g.shop: assert(C.roster[i].nation in keys)
		for p in g.players:
			for u in p.slots:
				if u: assert(C.roster[u.i].nation in keys)
	assert(seen.size()==20)
	var draw=g.armies.duplicate()
	g.save()
	g.select_armies()
	g.resume()
	assert(g.armies==draw)
	assert(g.online_styles().size()==36)
	for i in C.roster.size():
		for star in [1,2,3]:
			assert(g.price({"i":i,"star":star})==C.roster[i].cost+2*(star-1))
		var f=Fight.new()
		f.add_side([{"i":i,"star":1}],0)
		f.add_side([{"i":0,"star":1}],1)
		f.units[0].rage=100
		f.units[1].p=f.units[0].p+Vector2.UP
		f.units[0].hp*=.5
		f.step()
		assert(f.casts.size()>0 and f.casts[0].id==C.roster[i].id)
		for tick in 355:
			if f.result!=null: break
			f.step()
		assert(f.result!=null)
		g.info=i
		g.tank_idx=i
		g.catalog_nation=C.roster[i].nation
		g.panel="catalog"
		g.redraw()
		await process_frame
	for screen in ["schools","economy","career","syn"]:
		g.panel=screen
		g.redraw()
		await process_frame
	g.panel="syn"
	g.redraw()
	await process_frame
	g.panel=""
	g.redraw()
	await process_frame
	print("FRONTS OK: 20 drafts, 36 abilities, 108 prices, save and resume")
	quit()
