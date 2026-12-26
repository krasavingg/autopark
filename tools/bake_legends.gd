extends SceneTree
# Run in a graphical Godot session with --path Tankobattler --script ../tools/bake_legends.gd
const View=preload("res://legend_view.gd")
func _initialize(): call_deferred("run")
func run():
	var v=View.new()
	root.add_child(v)
	for i in [5,11,17]:
		var atlas=Image.create(640,1280,false,Image.FORMAT_RGBA8)
		for kit in [false,true]:
			v.size=Vector2i(320,320)
			for j in 16:
				v.display(i,PI/2-j*TAU/16,true,kit)
				await RenderingServer.frame_post_draw
				var img=v.get_texture().get_image()
				img.resize(160,160,Image.INTERPOLATE_LANCZOS)
				img.fix_alpha_edges()
				var cell=Vector2i(j%4,j/4+4*int(kit))
				atlas.blit_rect(img,Rect2i(0,0,160,160),cell*160)
		var result=atlas.save_webp("res://assets/legends/skin%d.webp"%i,true,.93)
		if result!=OK:
			push_error("Bake failed: %s"%error_string(result))
			quit(1)
			return
		print("Baked ",i)
	quit()
