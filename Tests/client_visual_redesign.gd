extends SceneTree
# Regression coverage for the textured HUD and both preparation geometries.
const Arena=preload("res://arena.gd")
const Visuals=preload("res://visual_theme.gd")
var g
func _initialize(): call_deferred("run")
func check(ok,message):
	if not ok:
		printerr("FAIL: "+message)
		quit(1)
	return ok
func button(key,arg=null):
	return g.buttons.any(func(b):return b[1]==key and (arg==null or b[2]==arg))
func click(pos,down):
	var e=InputEventMouseButton.new()
	e.position=g.to_global(pos)
	e.button_index=MOUSE_BUTTON_LEFT
	e.pressed=down
	g._unhandled_input(e)
func drag(src,dst):
	click(src,true)
	var e=InputEventMouseMotion.new()
	e.position=g.to_global(dst)
	g._unhandled_input(e)
	click(dst,false)
func run():
	if not check(Visuals.ICONS.size()==39 and Visuals.ATLAS.get_size()==Vector2(768,768),"all icons"): return
	for i in 18:
		var atlas=Arena.FRONT_ATLAS[i].get_image()
		for rank in range(1,4):
			var mesh=preload("res://front_vehicles.gd").new().build(i+18,false,rank)
			if not check(mesh.get_aabb().size.x>2,"front mesh"):return
			for j in 16:
				var frame=atlas.get_region(Rect2i(j%4*128,(j/4+4*(rank-1))*128,128,128))
				if not check(frame.get_used_rect().has_area(),"empty front frame"):return
	for direction in 3:
		var atlas=[Arena.REAR,Arena.FRONT,Arena.FLANK][direction]
		var frames=[]
		for i in 18:
			var crop=Arena.region(i,direction)
			if not check(Rect2(Vector2.ZERO,atlas.get_size()).encloses(crop) and not frames.any(func(other):return other.intersects(crop)),"54 distinct directional crops within textures"):return
			frames.append(crop)
	g=load("res://main.tscn").instantiate()
	root.add_child(g)
	g.net.configure("http://127.0.0.1:1")
	g.name_edit.text="Offline QA"
	g.act("nickname",0)
	g.act("welcome_skip",0)
	g.start()
	g.players[0].lv=5
	g.players[0].slots.fill(null)
	g.players[0].slots[15]={"i":4,"star":1}
	for dims in [Vector2(1080,612),Vector2(1480,680)]:
		g.fit(Rect2(Vector2.ZERO,dims))
		g.act("store_open",0)
		await process_frame
		var fixed=g.slot_rect(0)
		if not check(button("store_close") and g.wide_prep() and g.supply_visible(),"supply panel on the expanded field"):return
		for action in ["roll","xp","freeze","buy","battle"]:
			if not check(button(action),"shop action "+action):return
		for b in g.buttons:
			if b[1] in ["buy","roll","xp","freeze","store_close"] and b[0].position.y<g.h-97:
				if not check(b[0].end.y<=fixed.position.y,"shop never covers deployment"):return
		g.act("store_close",0)
		await process_frame
		if not check(g.wide_prep() and g.slot_rect(0)==fixed and not g.supply_visible() and button("store_open") and button("battle"),"expanded preparation and action buttons"):return
		for i in 23:
			var r=g.slot_rect(i)
			if not check(g.slot_at(r.get_center())==i and button("slot",i),"visible slot hitbox "+str(i)):return
			if not check(Rect2(g.left,0,576-g.left,g.h).encloses(r),"slot in safe area"):return
		drag(g.slot_rect(15).get_center(),g.slot_rect(0).get_center())
		if not check(g.players[0].slots[0]!=null and g.players[0].slots[15]==null,"drag in wide preparation"):return
		await process_frame
		drag(g.slot_rect(0).get_center(),g.slot_rect(15).get_center())
		if not check(g.players[0].slots[15]!=null and g.players[0].slots[0]==null,"drag back"):return
		g.act("store_open",0)
		await process_frame
		if not check(button("store_close") and g.slot_at(g.slot_rect(15).get_center())==15,"restore shop geometry"):return
	g.players[0].slots[0]=g.players[0].slots[15]
	g.players[0].slots[15]=null
	g.launch(true)
	await process_frame
	if not check(g.combat_layout() and g.hq_point(true).y<g.hq_point(false).y and button("watch",0) and button("watch",1),"wide battle, both HQ and spectator controls"):return
	for dims in [Vector2(1080,612),Vector2(1480,680)]:
		g.fit(Rect2(Vector2.ZERO,dims))
		await process_frame
		for y in [-.2,0.0,2.0,5.0,5.2]:
			for x in [-.2,0.0,2.0,4.0,4.2]:
				var p=g.point(Vector2(x,y))
				if not check(p.x>g.left+48 and p.x<405-48 and p.y>g.hq_point(true).y+80 and p.y<g.hq_point(false).y-84,"HUD safe projected centers"):return
		if not check(button("squad_card") and not button("buy"),"squad cards, no battle purchases"):return
	print("PASS: 54 vehicle views, projected field, supply overlay, 39 icons, 864 front frames, shop and wide preparation at two aspect ratios, 23 hitboxes, drag both ways, HUD and HQ")
	g.queue_free()
	await process_frame
	quit(0)
