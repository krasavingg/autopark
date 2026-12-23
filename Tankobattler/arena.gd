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

static func tank(node,index:int,at:Vector2,size:float,heading:float,tint=Color.WHITE,shadow=true,rank=1,marks=0):
	# A front, rear and mirrored side view keep tracks under the hull when turning.
	size*=1.0+.085*(rank-1)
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
	# Reuse the atlas alpha so the painted bands follow each hull, including side views.
	if rank>1:
		var accent=Color("59dfff") if rank==2 else Color("ffbd42")
		var detail=clampf(88.0/size,.54,1.0)
		if size>100: accent=accent.lerp(Color("c9c8b2"),.21)
		var plate=Color("3a5159") if rank==2 else Color("6e5435")
		var edge=Color("101e26")
		var count=2 if rank==2 else 3
		for j in count:
			var a=.46+(j-(count-1)*.5)*.115
			var origin=Vector2(a,0)
			var length=Vector2(.073*detail,1)
			node.draw_texture_rect_region(tex,Rect2(dst.position+origin*extent,length*extent),Rect2(src.position+origin*src.size,length*src.size),Color(accent*1.75,.78 if size>100 else 1.0))
		# Bolted reactive side skirts. Follow the same local axis as the atlas region.
		var k=size/100.0
		for flank in ([-1,1] if not side else [1]):
			var base=Vector2(-6,12) if side else Vector2(flank*25,9)
			node.draw_set_transform(at+((base*k)*flip).rotated(angle),angle+(PI/2 if side else 0.0),Vector2.ONE*k)
			for j in (5 if side else 4):
				var top=(-27 if side else -20)+j*11
				node.draw_rect(Rect2(-6,top,12,11),edge)
				node.draw_rect(Rect2(-5,top+1,10,9),plate)
				node.draw_rect(Rect2(-5,top+1,10,3),accent)
				if size>90:
					node.draw_rect(Rect2(-4,top+4,7,5),plate.lightened(.18))
					node.draw_line(Vector2(4,top+4),Vector2(4,top+9),Color("263038"),1)
					for px in [-3,2]:
						node.draw_circle(Vector2(px,top+7),.9,edge)
						node.draw_circle(Vector2(px,top+6.7),.54,Color("acbaba"))
		node.draw_set_transform(at,angle,flip)
		# High contrast turret flash remains legible on a 42px reserve card.
		k*=detail
		for n in rank-1:
			var y=(n*9-4)*k
			var path=PackedVector2Array([Vector2(-12*k,y),Vector2(0,y-6*k),Vector2(12*k,y)])
			node.draw_polyline(path,edge,8*k,true)
			node.draw_polyline(path,accent,5*k,true)
	for j in marks:
		var strip=Rect2(.24+j*.042,-.053,.018,.042) if side else Rect2(-.045,-.36+j*.05,.09,.028)
		node.draw_rect(Rect2(strip.position*size,strip.size*size),Color.WHITE)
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
