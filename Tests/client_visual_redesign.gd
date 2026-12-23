extends SceneTree
# Regression coverage for the textured HUD and both preparation geometries.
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
	if not check(Visuals.ICONS.size()==36 and Visuals.ATLAS.get_size()==Vector2(768,768),"all 36 icon cells"): return
	var areas=[]
	for i in 18:
		var r=Visuals.vehicle_region(i)
		if not check(Rect2(Vector2.ZERO,Visuals.VEHICLES.get_size()).encloses(r) and not areas.has(r),"unique vehicle atlas cell"): return
		areas.append(r)
	g=load("res://main.tscn").instantiate()
	root.add_child(g)
	g.act("welcome_skip",0)
	g.start()
	g.players[0].lv=5
	g.players[0].slots.fill(null)
	g.players[0].slots[15]={"i":4,"star":1}
	for dims in [Vector2(1080,612),Vector2(1480,680)]:
		g.fit(Rect2(Vector2.ZERO,dims))
		g.act("store_open",0)
		await process_frame
		var narrow=g.cell_w
		if not check(button("store_close") and not g.wide_prep(),"open shop"):return
		g.act("store_close",0)
		await process_frame
		if not check(g.wide_prep() and g.cell_w>narrow and button("store_open") and button("battle"),"expanded preparation and action buttons"):return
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
	print("PASS: 36 textured icons, 18 vehicle cells, shop and wide preparation at two aspect ratios, 23 hitboxes, drag both ways, HUD and HQ")
	g.queue_free()
	await process_frame
	quit(0)
