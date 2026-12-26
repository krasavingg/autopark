extends SceneTree
# Run in a graphical Godot session with --path Tankobattler --script ../tools/bake_legends.gd
const View=preload("res://legend_view.gd")
func _initialize(): call_deferred("run")
func run():
	var v=View.new()
	root.add_child(v)
	for i in [5,11,17]:
		v.size=Vector2i(1400,690)
		v.display(i,-.53)
		await RenderingServer.frame_post_draw
		v.get_texture().get_image().save_png("res://../hero%d.png"%i)
		var atlas=Image.create(640,640,false,Image.FORMAT_RGBA8)
		v.size=Vector2i(320,320)
		for j in 16:
			v.display(i,PI/2-j*TAU/16,true)
			await RenderingServer.frame_post_draw
			var img=v.get_texture().get_image()
			img.resize(160,160,Image.INTERPOLATE_LANCZOS)
			img.fix_alpha_edges()
			atlas.blit_rect(img,Rect2i(0,0,160,160),Vector2i(j%4,j/4)*160)
		atlas.save_webp("res://assets/legends/skin%d.webp"%i,true,.91)
		print("Baked ",i)
	quit()
