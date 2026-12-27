extends SceneTree
# godot --headless --path Tankobattler --script ../tools/front_meshes.gd -- /tmp/models.bin
const Vehicles=preload("res://front_vehicles.gd")
func _initialize():
	var out=FileAccess.open(OS.get_cmdline_user_args()[0],FileAccess.WRITE)
	for id in range(18,36):
		for rank in [1,2,3]:
			var mesh=Vehicles.new().build(id,false,rank)
			var arr=mesh.surface_get_arrays(0)
			var data=PackedFloat32Array()
			for idx in arr[Mesh.ARRAY_INDEX]:
				var pt=arr[Mesh.ARRAY_VERTEX][idx]
				var c=arr[Mesh.ARRAY_COLOR][idx]
				data.append_array(PackedFloat32Array([pt.x,pt.y,pt.z,c.r,c.g,c.b,c.a]))
			out.store_32(data.size()/7)
			out.store_buffer(data.to_byte_array())
	out.close()
	quit()
