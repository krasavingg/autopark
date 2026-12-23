extends RefCounted
## Pure display geometry. The simulation always uses its original 5 x 6 board.
const SUMMER=preload("res://assets/arena/foothills.png")
const WINTER=preload("res://assets/arena/snow_pass.png")
const HQ=preload("res://assets/arena/bunker.png")
const REAR=preload("res://assets/arena/rear.png")
const FRONT=preload("res://assets/arena/front.png")
const FLANK=preload("res://assets/arena/flank.png")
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

static func tank(node,index:int,at:Vector2,size:float,heading:float,tint=Color.WHITE,shadow=true):
	# A front, rear and mirrored side view keep tracks under the hull when turning.
	var yaw=wrapf(heading,-PI,PI)
	var side=absf(sin(yaw))>.755
	var direction=2 if side else (1 if cos(yaw)<0 else 0)
	var tex=FLANK if side else (FRONT if direction==1 else REAR)
	var src=region(index,direction)
	var extent=src.size*(size/(src.size.x if side else src.size.y))
	var angle=wrapf(yaw-(signf(yaw)*PI*.5 if side else (PI if direction==1 else 0.0)),-PI,PI)
	var flip=Vector2(-1,1) if side and yaw<0 else Vector2.ONE
	var dst=Rect2(-extent*.5,extent)
	if shadow:
		node.draw_set_transform(at+Vector2(.115,.115)*size,angle,flip)
		node.draw_texture_rect_region(tex,dst,src,Color(0,0,0,.4*tint.a))
	node.draw_set_transform(at,angle,flip)
	node.draw_texture_rect_region(tex,dst,src,tint)
	node.draw_set_transform(Vector2.ZERO)

static func bunker(node,center:Vector2,width:float,accent:Color):
	var size=Vector2(width,width*.63)
	var area=Rect2(center-size*.5,size)
	node.draw_texture_rect(HQ,Rect2(area.position+Vector2(7,5),size),false,Color(0,0,0,.45))
	node.draw_texture_rect(HQ,area,false,Color.WHITE)
	# Paint the faction marker on the roof, leaving the gate unobscured.
	var top=center+Vector2(0,-width*.082)
	node.draw_line(top-Vector2(width*.33,0),top+Vector2(width*.33,0),Color("191916"),5,true)
	node.draw_line(top-Vector2(width*.32,0),top+Vector2(width*.32,0),accent,2.5,true)
