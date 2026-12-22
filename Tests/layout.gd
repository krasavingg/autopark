extends SceneTree
func _initialize():
	call_deferred("test")
func test():
	var g=load("res://main.tscn").instantiate()
	root.add_child(g)
	g.start()
	for height in [900,960,1024,1152,1248,1280]:
		g.h=float(height)
		g.row=(g.h-450)/6
		g.prep_action("slot",15)
		g.opened=true
		g.redraw()
		await process_frame
		await process_frame
		var slots=g.buttons.filter(func(b):return b[1]=="slot")
		assert(slots.size()==23)
		assert(g.buttons.filter(func(b):return b[1]=="buy").size()==5)
		for a in g.buttons:
			assert(a[0].end.x<=576 and a[0].end.y<=height)
			for b in g.buttons:
				if a!=b: assert(not b[0].has_point(a[0].get_center()),str([a,b]))
		print("PASS 576x",height," ",g.buttons.size()," targets")
	g.queue_free()
	await process_frame
	quit()
