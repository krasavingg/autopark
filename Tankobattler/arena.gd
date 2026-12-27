extends RefCounted
## Pure display geometry. The simulation always uses its original 5 x 6 board.
const SUMMER=preload("res://assets/arena/foothills.png")
const WINTER=preload("res://assets/arena/snow_pass.png")
const HQ=preload("res://assets/arena/bunker.png")
const REAR=preload("res://assets/arena/rear.png")
const FRONT=preload("res://assets/arena/front.png")
const FLANK=preload("res://assets/arena/flank.png")
const UPGRADES=[
	[preload("res://assets/arena/rear2.webp"),preload("res://assets/arena/front2.webp"),preload("res://assets/arena/flank2.webp")],
	[preload("res://assets/arena/rear3.webp"),preload("res://assets/arena/front3.webp"),preload("res://assets/arena/flank3.webp")]
]
const LEGEND_ATLAS={
	5:preload("res://assets/legends/skin5.webp"),
	11:preload("res://assets/legends/skin11.webp"),
	17:preload("res://assets/legends/skin17.webp")
}

const FRONT_ATLAS=[
	preload("res://assets/fronts/vehicle18.webp"),
	preload("res://assets/fronts/vehicle19.webp"),
	preload("res://assets/fronts/vehicle20.webp"),
	preload("res://assets/fronts/vehicle21.webp"),
	preload("res://assets/fronts/vehicle22.webp"),
	preload("res://assets/fronts/vehicle23.webp"),
	preload("res://assets/fronts/vehicle24.webp"),
	preload("res://assets/fronts/vehicle25.webp"),
	preload("res://assets/fronts/vehicle26.webp"),
	preload("res://assets/fronts/vehicle27.webp"),
	preload("res://assets/fronts/vehicle28.webp"),
	preload("res://assets/fronts/vehicle29.webp"),
	preload("res://assets/fronts/vehicle30.webp"),
	preload("res://assets/fronts/vehicle31.webp"),
	preload("res://assets/fronts/vehicle32.webp"),
	preload("res://assets/fronts/vehicle33.webp"),
	preload("res://assets/fronts/vehicle34.webp"),
	preload("res://assets/fronts/vehicle35.webp"),
]
static func front_tank(node,i,at,size,heading,rank,marks,tint,shadow):
	var frame=posmod(roundi(heading/(TAU/16.0)),16)
	var src=Rect2(frame%4*128,(frame/4+4*(clampi(rank,1,3)-1))*128,128,128)
	draw_frame(node,FRONT_ATLAS[i-18],src,at,size,heading,rank,marks,tint,shadow)

static func legend(node,i,at,size,heading,rank=1,marks=0,tint=Color.WHITE,kit=true,shadow=true):
	var step=TAU/16.0
	var frame=roundi(heading/step)
	# Upper atlas half holds the factory model, lower half its field kit.
	var src=Rect2(posmod(frame,4)*160,(posmod(frame,16)/4+4*int(kit))*160,160,160)
	draw_frame(node,LEGEND_ATLAS[i],src,at,size,heading,rank,marks,tint,shadow)

static func draw_frame(node,atlas,src,at,size,heading,rank,marks,tint,shadow):
	var step=TAU/16.0
	var frame=roundi(heading/step)
	var span=size*1.14*(1.0+.085*(rank-1))
	var dst=Rect2(-span*.5,-span*.5,span,span)
	var angle=heading-frame*step
	if shadow:
		node.draw_set_transform(at+Vector2(.065,.085)*size,angle)
		node.draw_texture_rect_region(atlas,dst,src,Color(0,0,0,.49*tint.a))
	node.draw_set_transform(at,angle)
	node.draw_texture_rect_region(atlas,dst,src,tint)
	if marks:
		node.draw_set_transform(at,heading)
		for j in marks: node.draw_rect(Rect2(-span*.04,span*(-.30+j*.044),span*.08,span*.02),Color.WHITE)
	node.draw_set_transform(Vector2.ZERO)

const COLUMN=[167,455,743,1033,1328,1625]
const LATERAL=[156,445,736,1027,1312,1610]

static func region(i:int,direction:int)->Rect2:
	var col=i%6
	var row=i/6
	if direction==2:
		return Rect2(LATERAL[col]-142,[74,347,628][row],284,204)
	if direction==1:
		return Rect2(COLUMN[col]-119,[34,321,603][row],238,[280,262,269][row])
	return Rect2(COLUMN[col]-119,[0,296,589][row],238,[292,291,294][row])

static func depth(y:float)->float:
	return clampf((y+.5)/6.0,0.0,1.0)

static func project(p:Vector2,origin:Vector2,cell:Vector2)->Vector2:
	var z=depth(p.y)
	var perspective=lerpf(.82,1.0,z)
	return origin+Vector2(cell.x*(2.5+(p.x-2.0)*perspective),cell.y*6.0*z)

static func size_at(y:float)->float:
	return lerpf(63.0,78.0,depth(y))

static func tank(node,index:int,at:Vector2,size:float,heading:float,tint=Color.WHITE,shadow=true,rank=1,marks=0):
	if index>=18:
		front_tank(node,index,at,size,heading,rank,marks,tint,shadow)
		return
	if index in LEGEND_ATLAS:
		legend(node,index,at,size,heading,rank,marks,tint,false,shadow)
		return
	# A front, rear and mirrored side view keep tracks under the hull when turning.
	size*=1.0+.085*(rank-1)
	var yaw=wrapf(heading,-PI,PI)
	var side=absf(sin(yaw))>.755
	var direction=2 if side else (1 if cos(yaw)<0 else 0)
	var tex=FLANK if side else (FRONT if direction==1 else REAR)
	var src=region(index,direction)
	if rank>=2:
		tex=UPGRADES[mini(rank,3)-2][direction]
		src=Rect2(index%6*256,index/6*256,256,256)
	var extent=src.size*(size/(src.size.x if side else src.size.y))
	var angle=wrapf(yaw-(signf(yaw)*PI*.5 if side else (PI if direction==1 else 0.0)),-PI,PI)
	var flip=Vector2(-1,1) if side and yaw<0 else Vector2.ONE
	var dst=Rect2(-extent*.5,extent)
	if shadow:
		node.draw_set_transform(at+Vector2(.115,.115)*size,angle,flip)
		node.draw_texture_rect_region(tex,dst,src,Color(0,0,0,.4*tint.a))
	node.draw_set_transform(at,angle,flip)
	node.draw_texture_rect_region(tex,dst,src,tint)
	for j in marks:
		var strip=Rect2(.24+j*.042,-.053,.018,.042) if side else Rect2(-.045,-.36+j*.05,.09,.028)
		node.draw_rect(Rect2(strip.position*size,strip.size*size),Color.WHITE)
	node.draw_set_transform(Vector2.ZERO)

static func bunker(node,center:Vector2,width:float,accent:Color,health:float=1.0):
	var size=Vector2(width,width*.63)
	var area=Rect2(center-size*.5,size)
	node.draw_texture_rect(HQ,Rect2(area.position+Vector2(7,5),size),false,Color(0,0,0,.45))
	node.draw_texture_rect(HQ,area,false,Color.WHITE)
	# Paint the faction marker on the roof, leaving the gate unobscured.
	var top=center+Vector2(0,-width*.082)
	node.draw_line(top-Vector2(width*.33,0),top+Vector2(width*.33,0),Color("191916"),5,true)
	node.draw_line(top-Vector2(width*.32,0),top+Vector2(width*(.64*clampf(health,0,1)-.32),0),accent,3.5,true)
