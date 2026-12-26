extends SubViewport
const Model=preload("res://legend_model.gd")
var tank=MeshInstance3D.new()
var camera=Camera3D.new()
var selected=-1
var last_angle=-100.0
func _init():
	size=Vector2i(1056,520)
	own_world_3d=true
	transparent_bg=true
	render_target_update_mode=SubViewport.UPDATE_DISABLED
	msaa_3d=Viewport.MSAA_4X
	add_child(tank)
	add_child(camera)
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.keep_aspect=Camera3D.KEEP_WIDTH
	camera.size=12.4
	camera.environment=Environment.new()
	camera.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	camera.environment.ambient_light_color=Color("dae7ff")
	camera.environment.ambient_light_energy=.38
	add_lamp(Vector3(-48,37,0),Color("fff1d2"),1.04,true)
	add_lamp(Vector3(-26,-137,0),Color("a3dcff"),1.22,false)
	add_lamp(Vector3(-30,132,0),Color("ffb880"),.34,false)

func add_lamp(rot,col,power,shadows):
	var light=DirectionalLight3D.new()
	light.rotation_degrees=rot
	light.light_color=col
	light.light_energy=power
	light.shadow_enabled=shadows
	light.directional_shadow_mode=DirectionalLight3D.SHADOW_ORTHOGONAL
	light.directional_shadow_max_distance=36
	light.shadow_bias=.046
	add_child(light)

func display(i:int,angle:float,board=false):
	if selected!=i:
		tank.mesh=Model.new().build(i)
		selected=i
	elif last_angle==angle: return
	last_angle=angle
	tank.rotation.y=angle
	var focus=Vector3(.92,1.56,0).rotated(Vector3.UP,angle)
	var direction=Vector3(0,1.35,1) if board else Vector3(0,.40,1)
	camera.position=focus+direction.normalized()*20
	camera.look_at(focus)
	if board: camera.size=11.55
	else: camera.size=12.0+2.55*absf(sin(angle))
	render_target_update_mode=SubViewport.UPDATE_ONCE
