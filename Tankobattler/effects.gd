extends RefCounted
# Visuals only. All positions are in the canvas coordinate system.
const Winter=preload("res://new_year.gd")
const Visuals=preload("res://visual_theme.gd")
var winter=false
const gold=Color("ffd255")
const fire=Color("ff7542")
const mint=Color("55ffb1")
const ice=Color("80edff")
const white=Color("fff9de")
const violet=Color("d59aff")
var layer
var light
var fade=1.0

func bind(node,texture):
	layer=node
	light=texture

func line(a,b,c,w=2.0,alpha=1.0):
	layer.draw_line(a,b,Color(c,alpha*fade),w,true)

func arc(p,r,c,w=2.0,a=0.0,length=TAU,alpha=1.0):
	if r>.1 and length>.01: layer.draw_arc(p,r,a,a+length,28,Color(c,alpha*fade),w,true)

func glow(p,r,c,alpha=1.0):
	layer.draw_texture_rect(light,Rect2(p-Vector2.ONE*r,Vector2.ONE*2*r),false,Color(c,alpha*fade))

func cross(p,r,c):
	line(p-Vector2.RIGHT*r,p+Vector2.RIGHT*r,c,3)
	line(p-Vector2.UP*r,p+Vector2.UP*r,c,3)

func phase(t,start,duration):
	return clampf((t-start)/duration,0,1)

func sparks(p,t,c,count=9,r=34.0):
	if t<=0 or t>=1: return
	if winter:
		Winter.powder(layer,p,t,r,count,fade)
		return
	glow(p,24*(1-t),c,1-t)
	# Textured burst with expanding smoke; also used by impact abilities.
	if t<.58: Visuals.effect(layer,1,p,r*(.5+t*1.6),(1-t/.58)*.76*fade,p.x*.013)
	Visuals.effect(layer,2,p+Vector2(0,-t*11),r*(.8+t*1.3),.40*(1-t)*fade,p.y*.02)
	for i in count:
		var v=Vector2.from_angle(2.4*i+p.x*.03)*r*(.58+.42*absf(sin(i*12.7)))
		var head=p+v*sqrt(t)+Vector2(0,12*t*t)
		line(head,head-v*.23,c,2,1-t)

func bolt(src,dst,t,c,lift=0.0,w=3.0):
	if t<=0 or t>=1: return
	if winter:
		Winter.snowball(layer,src,dst,t,lift,clampf(w*.30,.85,1.55),fade)
		return
	var head=src.lerp(dst,t)+Vector2.UP*4*lift*t*(1-t)
	var dir=(dst-src+Vector2.UP*4*lift*(1-2*t)).normalized()
	line(head-dir*21,head,c,w,.75)
	line(head-dir*8,head,white,w*.64)
	glow(head,14,c)

func shell(src,dst,t,artillery=false,heavy=false):
	fade=1
	var dir=src.direction_to(dst)
	var start=src+dir*minf(32,src.distance_to(dst)*.33)
	var col=fire if heavy else gold
	var lift=minf(77.0,src.distance_to(dst)*.27) if artillery else (29.0 if heavy else 0.0)
	if winter:
		if t<1.0:
			for j in range(1,7 if artillery else 4):
				var trail_t=maxf(0,t-j*.045)
				var trail=start.lerp(dst,trail_t)+Vector2.UP*4*lift*trail_t*(1-trail_t)
				Visuals.effect(layer,2,trail,9+j*2,.4*(1.0-j/7.0),j*.6,Color("d2e8fa"))
		else:
			var age=clampf(t-1.0,0.0,1.0)
			Visuals.effect(layer,2,dst+Vector2.UP*age*10,(75 if artillery or heavy else 49)*(1+age),.78*(1-age),dst.x*.02,Color("ebf6ff"))
		Winter.snowball(layer,start,dst,t,lift,1.45 if heavy else 1.0)
		return
	if t<1:
		if t<.32:
			glow(start,40,col,1-t/.32)
			Visuals.effect(layer,3,start+dir*11,48+12*t,1-t/.32,dir.angle())
		# Analytic trail along the projectile's arc: no extra physics or emitters.
		for i in range(1,8 if artillery else 4):
			var past=maxf(0,t-i*.046)
			var q=start.lerp(dst,past)+Vector2.UP*4*lift*past*(1-past)
			Visuals.effect(layer,2,q,9+i*3,.27*(1-i/9.0),i*.7)
		var pos=start.lerp(dst,t)+Vector2.UP*4*lift*t*(1-t)
		var v=(dst-start+Vector2.UP*4*lift*(1-2*t)).normalized()
		var size=1.35 if heavy else 1.0
		for i in 5:
			var q=pos-v*(10+i*4)*size
			layer.draw_circle(q,(4-i*.62)*size,Color(col,(5-i)*.12))
		glow(pos,17*size,col,.9)
		var n=v.orthogonal()*3.4*size
		var back=pos-v*9*size
		layer.draw_colored_polygon(PackedVector2Array([pos+v*6*size,pos+n,back+n,back-n,pos-n]),gold)
		line(back-n*.5,pos-n*.5,white,2.3)
		line(back+n*.8,pos+n*.8,fire,1.8)
		return
	var u=clampf(t-1,0,1)
	var radius=78 if heavy or artillery else 49
	glow(dst,radius*1.2,fire,1-u)
	Visuals.effect(layer,1,dst,radius*(.85+1.25*sqrt(u)),(1-u)*.98,dst.x*.012)
	Visuals.effect(layer,2,dst+Vector2(0,-u*16),radius*(.75+u*1.65),.62*(1-u),dst.y*.014)
	sparks(dst,u,gold,9,radius)

func skill(id,src,targets,t,body,angle=0.0):
	if t>=1: return
	fade=minf(1,(1-t)*5)
	var dst=targets[0] if targets.size() else src
	# Share effect families across machines with the same firing pattern.
	id={"leo1":"m48","luchs":"bmp1","pzh":"t90","leo4":"m60","berge":"m113","leo7":"t55",
		"cent":"t55","fv":"m113","as90":"plz","chief":"m60","warrior":"bmp1","chall":"abrams",
		"amx50":"type59","amx10":"bmp1","caesar":"m109","amx30":"t90","dcl":"wz","leclerc":"type99"}.get(id,id)
	match id:
		"t55":
			var r=38-24*phase(t,0,.35)
			arc(dst,r,gold)
			for i in 4:
				var v=Vector2.from_angle(i*PI/2)
				line(dst+v*(r-8),dst+v*(r+7),white)
			bolt(src,dst,phase(t,.23,.18),gold)
			sparks(dst,phase(t,.41,.5),gold,12)
		"bmp1":
			arc(src,68*t,ice,2,0,TAU,1-t)
			line(src,src+Vector2.from_angle(t*TAU)*45,ice)
			for i in 4: line(dst+Vector2.from_angle(i*PI/2)*23,dst+Vector2.from_angle((i+1)*PI/2)*23,fire)
			line(dst+Vector2(-16,30*t-15),dst+Vector2(16,30*t-15),white)
		"isu":
			bolt(src,dst,phase(t,0,.34),fire,28,6)
			var u=phase(t,.34,.66)
			if u>0:
				glow(dst,52,fire,1-u)
				arc(dst,6+68*sqrt(u),fire,6-5*u,0,TAU,1-u)
				for p in targets: sparks(p,u,gold,12,53)
		"t72":
			for i in 8:
				var a=i*TAU/8+(1-phase(t,0,.5))*.75
				arc(body,26+15*(1-phase(t,0,.4)),ice,6,a,.56)
				arc(body,34,white,1.3,a,.56)
		"brem":
			line(body,dst,mint,2)
			var mark=dst+Vector2.UP*43*(1-phase(t,0,.6))
			for i in 3: arc(mark+Vector2.UP*i*5,12+i*4,mint,2,t*4,4)
			cross(mark,8,white)
		"t90","bradley":
			var rapid=id=="bradley"
			for i in targets.size():
				var delay=i*(.2 if rapid else .32)
				var duration=.2 if rapid else .24
				bolt(src+Vector2((i-1)*5 if rapid else i*12-6,0),targets[i],phase(t,delay,duration),gold if rapid else fire,0,2 if rapid else 5)
				sparks(targets[i],phase(t,delay+duration,.22 if rapid else .38),gold if rapid or i==0 else fire,5 if rapid else 8)
		"m48":
			var u=phase(t,.29,.64)
			bolt(src,dst,phase(t,0,.29),white,0,5)
			for side in [-1,1]:
				var p=dst+Vector2(side*(8+22*u),12*u*u)
				arc(p,15,gold,5,-1.35 if side==1 else PI-1.35,2.7,1-u)
				line(p-Vector2(4,11),p+Vector2(4,11),fire,2,1-u)
			sparks(dst,u,white,5)
		"m113":
			line(body,dst,mint,5,.42)
			glow(body.lerp(dst,t),15,mint)
			for i in 3: cross(dst+Vector2((i-1)*14,16-47*fmod(t+i/3.0,1)),6,mint)
		"m109":
			for i in maxi(3,targets.size()):
				var p=targets[i] if i<targets.size() else dst+Vector2(-16 if i==1 else 16,5)
				bolt(src,p,phase(t,i*.055,.32),gold,58+i*4)
				sparks(p,phase(t,i*.055+.32,.37),fire,7,32)
		"m60":
			for side in [-1,1]:
				for i in 4:
					var p=body+Vector2.RIGHT*side*(18+6*i+15*(1-phase(t,i*.06,.32)))
					line(p+Vector2.UP*(21-i*4),p+Vector2.DOWN*(21-i*4),white if i%2 else ice,4)
		"abrams":
			for i in targets.size():
				var p=targets[i]
				if i:
					line(src,p,ice,2,.75)
					glow(src.lerp(p,phase(t,0,.45)),12,ice)
				var r=(25 if i else 34)*phase(t,i*.09,.3)
				for j in 6: line(p+Vector2.from_angle(j*PI/3+PI/6)*r,p+Vector2.from_angle((j+1)*PI/3+PI/6)*r,ice,3)
		"type59":
			bolt(src,dst,phase(t,0,.2),violet)
			sparks(dst,phase(t,.2,.48),violet)
			if t>.2:
				for i in 3:
					var a=t*TAU+i*TAU/3
					cross(dst+Vector2(22*cos(a),-22+8*sin(a)),4,gold)
		"type63":
			var dir=Vector2.DOWN.rotated(angle)
			for i in [-1,0,1]:
				var p=body+dir.orthogonal()*9*i
				var dist=14+fposmod(t*3+i*.3,1)*26
				line(p+dir*dist,p+dir*(dist+21),ice,4)
				glow(p+dir*15,11,ice)
		"plz":
			bolt(src,dst,phase(t,0,.25),violet,38)
			if t>.22:
				for p in targets:
					arc(p,28,violet,2,-t*3,5)
					for i in range(-2,3):
						var y=i*9
						var x=sqrt(525-y*y)
						line(p+Vector2(-x,y),p+Vector2(x,y),violet,2,.56)
		"type96":
			for i in 2:
				var a=t*TAU*1.6+i*PI
				arc(body,28,mint,4,a,2.1)
				glow(body+Vector2.from_angle(a+2.1)*28,12,gold)
			cross(body+Vector2.UP*30*t,8,mint)
		"wz":
			for i in targets.size():
				var p=targets[i]
				line(body,p,mint,2)
				glow(body.lerp(p,fmod(t*2+i*.5,1)),11,mint)
				cross(p,8,white)
				arc(p,19,mint,2,-PI/2,TAU*t)
		"type99":
			bolt(src,dst,phase(t,0,.27),fire,0,5)
			sparks(dst,phase(t,.27,.44),fire)
			if targets.size()>1:
				line(dst,targets[1],gold,2,sin(PI*phase(t,.26,.64)))
				bolt(dst,targets[1],phase(t,.28,.29),gold,18)
				sparks(targets[1],phase(t,.57,.4),gold)
	fade=1
