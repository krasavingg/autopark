extends RefCounted
## +X forward, +Y up, Z across. One indexed surface per vehicle.
const SCHEMES={
	5: ["Ветеран","6c7051","625f43","debd81"],
	11: ["Буря в пустыне","968c72","c8a572","ecc589"],
	17: ["Спецрезерв","5d6b52","4a5855","a7c7bc"]
}
const RUBBER=Color("2a2926")
const IRON=Color("474640")
const STEEL=Color("827b6b")
const GLASS=Color("233639")
const CLOTH=Color("8b7453")
const WHITE=Color("dcd4b6")
var hull:Color
var dark:Color
var trim:Color
var field:bool
var rng=RandomNumberGenerator.new()
var surface=SurfaceTool.new()
func face(a:Vector3,b:Vector3,c:Vector3,col:Color):
	var norm=(b-a).cross(c-a).normalized()
	if norm.is_zero_approx(): return
	for p in [a,c,b]:
		surface.set_normal(norm)
		surface.set_color(Color(col,1.0 if col in [hull,trim,dark] else 0.0))
		surface.add_vertex(p)

func quad(a,b,c,d,col):
	face(a,b,c,col)
	face(a,c,d,col)

# Rings progress counterclockwise in the x,z plane (normal -Y).
func extrude(outline:Array,y:float,h:float,col:Color,taper=1.0,offset=0.0,bevel=.0):
	var center=Vector2.ZERO
	for v in outline: center+=Vector2(v[0],v[1])
	center/=outline.size()
	var rings=[]
	for level in ([[0.,1.],[.79,taper],[1.,taper-bevel]] if bevel>0 else [[0.,1.],[1.,taper]]):
		var ring=[]
		for v in outline:
			var p=center+(Vector2(v[0],v[1])-center)*level[1]
			ring.append(Vector3(p.x+offset*level[0],y+h*level[0],p.y))
		rings.append(ring)
	for k in range(1,outline.size()-1):
		face(rings[0][0],rings[0][k],rings[0][k+1],col.darkened(.21))
		face(rings[-1][0],rings[-1][k+1],rings[-1][k],col)
	for j in range(1,rings.size()):
		var low=rings[j-1]
		var high=rings[j]
		for k in low.size():
			quad(low[k-1],high[k-1],high[k],low[k],col.lightened(.13) if j==2 else col)

func box(x,y,z,l,h,w,col,cut=0.,taper=1.,bevel=0.):
	var a=x-l*.5
	var b=x+l*.5
	var u=z-w*.5
	var v=z+w*.5
	var c=minf(cut,minf(l,w)*.48)
	var ring=[[a,u],[b,u],[b,v],[a,v]] if c<=0 else [[a+c,u],[b-c,u],[b,u+c],[b,v-c],[b-c,v],[a+c,v],[a,v-c],[a,u+c]]
	extrude(ring,y-h*.5,h,col,taper,0,bevel)

func rod(a:Vector3,b:Vector3,r:float,col:Color,r2=-1.,sides=12):
	var axis=(b-a).normalized()
	var u=axis.cross(Vector3.UP if absf(axis.y)<.98 else Vector3.FORWARD).normalized()
	var v=axis.cross(u)
	var prev=u
	for j in range(1,sides+1):
		var next=cos(TAU*j/sides)*u+sin(TAU*j/sides)*v
		var rr=r if r2<0 else r2
		quad(a+prev*r,a+next*r,b+next*rr,b+prev*rr,col)
		face(a,a+next*r,a+prev*r,col)
		face(b,b+prev*rr,b+next*rr,col)
		prev=next

func disk(x,y,z,r,h,col):
	rod(Vector3(x,y,z),Vector3(x,y+h,z),r,col,-1.,16)

func wheel(x,y,z,r,depth,col):
	rod(Vector3(x,y,z-depth*.5),Vector3(x,y,z+depth*.5),r,col,-1.,16)

func wing(points:Array,side:int,y,h,col,scale_top=1.,shift=0.):
	var ring=points.duplicate(true)
	for p in ring: p[1]*=side
	var area=0.
	for j in ring.size(): area+=ring[j-1][0]*ring[j][1]-ring[j][0]*ring[j-1][1]
	if area<0: ring.reverse()
	extrude(ring,y,h,col,scale_top,shift)

# A plate in an arbitrary local basis. Its long and short edges may slope.
func plate(p:Vector3,u:Vector3,v:Vector3,h:float,col:Color):
	var n=u.cross(v).normalized()*h
	var a=p-(u+v)*.5
	var b=a+u
	var c=b+v
	var d=a+v
	quad(a,d,c,b,col)
	quad(a+n,b+n,c+n,d+n,col)
	for pair in [[a,b],[b,c],[c,d],[d,a]]:
		quad(pair[0],pair[1],pair[1]+n,pair[0]+n,col.darkened(.16))

func running_gear(i,s):
	var z=1.48*s
	var count=7 if i==11 else 6
	var r=.405 if count==7 else .46
	var metal=Color("645a49") if field else IRON
	for k in count:
		var x=lerpf(-2.51,2.4,float(k)/(count-1))
		wheel(x,.57,z,r,.69,RUBBER)
		wheel(x,.57,z+s*.348,r*.8,.055,dark)
		wheel(x,.57,z+s*.38,r*.69,.03,hull)
		wheel(x,.57,z+s*.406,r*.34,.066,dark)
		wheel(x,.57,z+s*.45,r*.21,.054,trim)
		for j in 8:
			var p=Vector2.from_angle(j*PI/4)*r*.48
			rod(Vector3(x+p.x,.57+p.y,z+s*.396),Vector3(x+p.x,.57+p.y,z+s*.421),.027,metal,-1,6)
	for end in [-1,1]:
		wheel(end*3.0,.76,z,.374,.67,metal)
		wheel(end*3.0,.76,z+s*.353,.30,.043,dark)
		wheel(end*3.0,.76,z+s*.388,.17,.054,STEEL)
	# Individual shoes on a continuous path around the idler and sprocket.
	var path=[]
	for k in 27: path.append(Vector2(-2.66+k*.2,.069))
	for k in 10: path.append(Vector2(2.94+.49*sin(k*PI/9),.67-.55*cos(k*PI/9)))
	for k in 28: path.append(Vector2(2.70-k*.2,1.22))
	for k in 10: path.append(Vector2(-2.94-.49*sin(k*PI/9),.67+.55*cos(k*PI/9)))
	for k in path.size():
		var a=path[k-1]
		var b=path[k]
		var p=Vector3((a.x+b.x)*.5,(a.y+b.y)*.5,z)
		var u=Vector3(b.x-a.x,b.y-a.y,0)
		var n=u.cross(Vector3.BACK).normalized()
		plate(p-n*.05,u,Vector3.BACK*.78,.105,metal)
		plate(p+n*.055,u*.62,Vector3.BACK*.58,.038,RUBBER)
		rod(p+u*.44-Vector3.BACK*.41,p+u*.44+Vector3.BACK*.41,.036,STEEL,-1,5)

func chassis(i):
	box(-.28,.82,0,6.03,.86,2.65,dark,.24)
	box(-.68,1.31,0,5.63,.43,2.65,hull,.14,.98,.021)
	# Upper glacis, lower nose and the driver's hatch.
	var slope=Vector3(1.59,-.48,0)
	plate(Vector3(2.65,1.21,0),slope,Vector3.FORWARD*2.52,.11,hull)
	plate(Vector3(3.06,.77,0),Vector3(.78,.54,0),Vector3.FORWARD*2.38,.1,dark)
	disk(1.72,1.51,0,.378,.09,dark)
	disk(1.72,1.60,0,.322,.035,hull)
	box(2.01,1.64,0,.134,.13,.47,dark,.02)
	box(2.08,1.66,0,.02,.079,.35,GLASS)
	for s in [-1,1]:
		running_gear(i,s)
		box(-.21,1.305,1.51*s,6.65,.17,.936,dark,.08)
		plate(Vector3(3.23,1.24,1.52*s),Vector3(.52,-.30,0),Vector3.FORWARD*.9,.09,hull)
		plate(Vector3(3.49,.96,1.52*s),Vector3(.056,-.35,0),Vector3.FORWARD*.88,.04,RUBBER)
		for k in 7:
			var x=-3.03+k*.937
			box(x,1.111,1.944*s,.919,.625,.102,dark,.02)
			box(x,1.407,1.535*s,.914,.155,.827,hull,.047,.99,.023)
			box(x-.32,1.497,1.566*s,.092,.044,.65,trim)
			for j in [-1,1]:
				disk(x+.31,1.481,s*(1.548+j*.275),.034,.029,STEEL)
			var reinforced=field and (i!=5 or k>=2)
			if reinforced or i==11:
				box(x,1.136,2.03*s,.893,.604,.174,hull,.034,.965,.026)
				if reinforced:
					for j in [-1,1]:
						box(x+j*.219,1.15,2.14*s,.419,.51,.089,trim if i==17 else hull,.03,.96,.04)
			for j in [-1,1]:
				wheel(x+.34*j,1.31,(2.19 if reinforced else (2.12 if i==11 else 2.0))*s,.037,.036,STEEL)
		for k in 3:
			var u=(k+.5)/3.
			for j in (3 if i!=11 else 1):
				var center=Vector3(1.86,1.48,s*(.214+.41*j))+slope*u+Vector3.UP*.115
				if i!=11: plate(center,slope*.32,Vector3.FORWARD*.39,.068,hull)
			box(-3.16+.407*k,1.553,.63*s,.387,.058,1.143,dark,.015)
			for j in 5: box(-3.31+.407*k+.073*j,1.594,.63*s,.033,.036,1.04,trim)
		rod(Vector3(3.057,1.428,1.34*s),Vector3(3.25,1.428,1.34*s),.125,dark)
		rod(Vector3(3.25,1.428,1.34*s),Vector3(3.26,1.428,1.34*s),.086,WHITE)
		rod(Vector3(2.98,.8,.93*s),Vector3(3.35,.86,.93*s),.066,STEEL)
		box(-3.477,1.451,1.54*s,.074,.105,.32,Color("713627"))
		if field and i==5:
			for k in 3:
				plate(Vector3(3.246,1.264,s*(.16+.29*k)),slope*.22,Vector3.FORWARD*.26,.059,IRON)
	disk(-.19,1.5,0,1.31,.16,IRON)

func turret(i):
	var shape
	if i==5:
		shape=[[-1.88,-.82],[-1.04,-1.38],[.34,-1.32],[1.55,-.62],[1.55,.62],[.34,1.32],[-1.04,1.38],[-1.88,.82]]
	elif i==11:
		shape=[[-2.64,-1.32],[.55,-1.64],[1.85,-1.08],[1.91,.54],[.84,1.61],[-2.64,1.32]]
	else:
		shape=[[-2.19,-1.07],[-.76,-1.44],[.12,-1.48],[1.86,-.49],[1.86,.49],[.12,1.48],[-.76,1.44],[-2.19,1.07]]
	extrude(shape,1.63,.32,dark,1.04)
	extrude(shape,1.93,.62,hull,.876,-.18,.032)
	for s in [-1,1]:
		if i==5:
			# Fan of separate wedge-shaped armour cassettes and the optical windows.
			for k in 5:
				var a=.37+.239*k
				var n=Vector3(cos(a),0,s*sin(a))
				var p=n*1.393+Vector3(-.14,2.423,0)
				var u=Vector3(-sin(a),0,s*cos(a))*.375*s
				plate(p,u,n*.59-Vector3.UP*.43,.118,hull)
				plate(p-Vector3.UP*.66,u,n*.54+Vector3.UP*.24,.09,dark)
				for j in [-1,1]:
					disk(p.x+u.x*.34*j,p.y+.153,p.z+u.z*.34*j,.029,.024,STEEL)
			box(1.48,2.143,s*.604,.63,.528,.49,hull,.037,.97,.034)
			box(1.803,2.143,s*.604,.045,.396,.413,RUBBER)
			box(1.83,2.143,s*.604,.016,.321,.329,Color("52282a"))
			box(-1.35,2.015,s*1.108,.88,.479,.655,hull,.095,.99,.037)
		elif i==11:
			wing([[-2.72,.87],[.48,1.05],[.45,1.64],[-2.61,1.57]],s,1.89,.478,hull,.965,-.056)
			box(-1.73,2.552,.606*s,1.22,.065,.981,trim,.04)
			for k in 5: box(-1.06,2.593,(.255+k*.162)*s,.079,.049,.097,dark)
			for k in 3:
				rod(Vector3(-2.62,1.94+k*.189,1.623*s),Vector3(-.46,1.94+k*.189,1.68*s),.029,IRON,-1,6)
		else:
			for k in 3:
				var x=2.267-k*.65
				var z=.33+k*.405
				wing([[x,z],[x-.635,z+.39],[x-1.42,z+.244],[x-.84,z-.175]],s,1.967,.52,hull,.84,-.35)
				wing([[x,z],[x-.635,z+.39],[x-1.42,z+.244],[x-.84,z-.175]],s,1.794,.17,dark,.99,.04)
			for k in 4:
				box(-.46-k*.461,2.167,1.46*s,.437,.596,.399,hull,.042,.92,.026)
				box(-.48-k*.461,2.48,1.462*s,.285,.038,.251,trim)
			if field:
				wing([[2.53,.39],[.26,1.88],[-.37,1.74],[1.52,.46]],s,1.959,.384,dark,.83,-.27)
				for j in 3: box(-.63-j*.526,2.092,1.739*s,.5,.5,.245,trim,.019,.88)
		for j in 4:
			var p=Vector3(.013-.208*j,2.18,s*(1.56 if i==5 else 1.71))
			var end=p+Vector3(.12,.217+.045*(j%2),s*.139)
			rod(p,end,.096,IRON)
			rod(end,end+(end-p)*.08,.076,RUBBER)
		# Twin hatches with separate periscopes.
		var cx=-.633 if s>0 else -.268
		var z=.611*s
		disk(cx,2.528,z,.466,.106,dark)
		disk(cx,2.63,z,.407,.071,trim)
		disk(cx,2.7,z,.338,.043,hull)
		for j in 7:
			var a=j*TAU/7.
			disk(cx+.373*cos(a),2.697,z+.373*sin(a),.024,.029,STEEL)
		box(cx-.244,2.761,z,.09,.062,.357,dark)
		var xx=-1.24 if i==5 else -1.958
		disk(xx,2.502,.73*s,.082,.173,IRON)
		rod(Vector3(xx,2.65,.73*s),Vector3(xx-.119,3.911 if s<0 else 3.48,.73*s),.018,IRON,.009,5)
	var h=.613 if i==11 else .36
	box(.52,2.521+h/2,-.55,.496,h,.524,dark,.043,.903,.028)
	box(.76,2.508+h*.69,-.55,.04,.17,.367,GLASS)
	box(.785,2.528+h*.69,-.55,.012,.056,.25,Color("568182"))
	disk(-.239,2.59,.48,.118,.334,IRON)
	box(-.031,2.981,.48,.656,.191,.167,IRON,.029)
	box(.296,2.992,.48,.04,.235,.204,dark)
	box(-.284,3.092,.48,.142,.094,.108,RUBBER)
	box(-.036,2.967,.745,.4,.34,.347,dark,.038,.97,.058)
	rod(Vector3(.284,3.01,.48),Vector3(1.151,3.01,.48),.043,RUBBER)
	rod(Vector3(1.12,3.01,.48),Vector3(1.234,3.01,.48),.062,IRON)
	if i==17:
		box(-1.476,2.757,0,.57,.427,.675,dark,.051)
		box(-1.174,2.821,0,.054,.21,.558,GLASS)

func barrel(i):
	var y=2.088
	box(1.578,y,0,.851,.668,.691,dark,.079,.93,.033)
	for part in [[1.87,2.215,.281,dark],[2.215,3.56,.171,hull],[3.56,4.118,.211,trim],[4.118,6.213,.142,hull],[6.213,6.376,.169,dark],[6.376,6.39,.112,RUBBER]]:
		rod(Vector3(part[0],y,0),Vector3(part[1],y,0),part[2],part[3],-1,18)
	for x in [2.28,2.64,3.45,4.24,5.08,6.12]:
		rod(Vector3(x,y,0),Vector3(x+.034,y,0),.186 if x<3.51 else .151,dark)
	if i==11: box(6.216,y+.16,0,.267,.131,.239,dark,.027)
	if field:
		for j in 2:
			var x=5.614+j*.207
			rod(Vector3(x,y,0),Vector3(x+.103,y,0),.146,WHITE if i==5 else IRON,-1,18)

func pack(x,y,z,length):
	box(x,y,z,length,.41,.429,CLOTH,.086,.92,.07)
	for k in [-1,1]:
		box(x+length*.29*k,y,z,.058,.426,.44,IRON,.016,.92)
		box(x+length*.29*k,y+.22,z,.084,.013,.081,STEEL)

# White stencil on the exposed flank. Segments are raised slightly off the plate.
func stencil(p:Vector3):
	for j in 2:
		var z=p+Vector3.RIGHT*.197*j
		for k in ([0,1,2] if j==0 else [0]):
			box(z.x,z.y-.137*k,z.z,.148,.037,.012,WHITE)
		box(z.x+.059,z.y-.071,z.z,.034,.135,.014,WHITE)
		box(z.x+(-.059 if j==0 else .059),z.y-.201,z.z,.034,.135,.014,WHITE)

func field_kit(i):
	var rear=-2.71 if i==11 else -1.88
	var stop=rear-.71
	for s in [-1,1]:
		for k in 4:
			var y=1.927+.192*k
			rod(Vector3(stop,y,1.455*s),Vector3(rear+.68,y,1.455*s),.024,IRON,-1,6)
			if s==1: rod(Vector3(stop,y,-1.455),Vector3(stop,y,1.455),.024,IRON,-1,6)
		for k in 3:
			var x=stop+.67*k
			rod(Vector3(x,1.872,1.45*s),Vector3(x,2.533,1.45*s),.034,dark,-1,6)
		pack(rear-.34,2.19,s*.907,.583)
	box(rear-.37,1.912,0,.745,.112,2.847,dark)
	if i==5:
		rod(Vector3(-2.093,2.507,-.694),Vector3(-2.093,2.507,.517),.249,CLOTH)
		for z in [-.493,.281]:
			rod(Vector3(-2.093,2.507,z),Vector3(-2.093,2.507,z+.074),.259,IRON)
		pack(-1.7,2.114,-1.618,.719)
		box(.636,2.073,1.518,.57,.44,.066,dark,.022)
		stencil(Vector3(.532,2.218,1.56))
		netting()
	elif i==11:
		# Canvas bags, strapped tarpaulins, fuel cans and side identification chevrons.
		for s in [-1,1]:
			for k in 3: pack(-2.21+.675*k,2.12,s*1.72,.635)
			for k in 2:
				var p=Vector3(1.116,1.29,2.198*s)
				var u=Vector3(.32 if k else -.32,-.314,0)
				plate(p+u*.5,u,Vector3(.065 if k else -.065,.066,0),.008,WHITE)
		for k in 3:
			var z=(k-1)*.371
			box(-3.04,2.29,z,.437,.676,.324,dark,.034,.98,.035)
			box(-3.041,2.672,z,.231,.059,.088,IRON)
		rod(Vector3(-2.413,2.779,-1.267),Vector3(-2.413,2.779,.406),.242,CLOTH)
		for z in [-1.04,.037]: rod(Vector3(-2.413,2.779,z),Vector3(-2.413,2.779,z+.074),.25,dark)
	else:
		box(-2.486,2.334,0,.577,.624,1.271,dark,.064,.926,.06)
		for j in 7: box(-2.5,2.652,.148*(j-3),.442,.05,.058,IRON)
		for s in [-1,1]:
			for j in 3:
				box(-1.07-j*.375,2.62,s*1.05,.34,.261,.437,trim,.03,.969,.054)

# Deterministic two-sided scrim strips follow the shoulder and the gun sleeve.
func netting():
	for j in 620:
		var gun=j<109
		var a=rng.randf_range(0,TAU) if gun else rng.randf_range(.71,3.91)
		var u=rng.randf()
		var p:Vector3
		var tangent:Vector3
		if gun:
			p=Vector3(2.17+1.23*u,2.088+.21*sin(a),.21*cos(a))
			tangent=Vector3.RIGHT
		else:
			var r=.83+u*1.12
			p=Vector3(cos(a)*r-.265,2.776-.98*pow(u,3),sin(a)*r)
			tangent=Vector3(-sin(a),0,cos(a))
		var t=tangent*rng.randf_range(.054,.145)
		var v=Vector3(rng.randf_range(-.107,.107),rng.randf_range(-.242,-.081),rng.randf_range(-.115,.115))
		var c=Color(["8b855d","a69a6b","635f40","494e36","716c4d"][j%5])
		var b=p+t+Vector3.UP*.068
		var tip=p+v+t*.45
		quad(p-t,b,tip,p+v-t*.58,c)
		quad(p+v-t*.58,tip,b,p-t,c)

func build(i:int,with_kit=true,rank=1):
	field=with_kit
	rng.seed=527
	hull=Color(SCHEMES[i][2 if field else 1])
	dark=hull.darkened(.29)
	trim=hull.lightened(.113)
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	chassis(i)
	turret(i)
	barrel(i)
	if field: field_kit(i)
	for k in rank-1:
		var x=4.534+k*.193
		rod(Vector3(x,2.088,0),Vector3(x+.099,2.088,0),.149,WHITE,-1,18)
	var mat=ShaderMaterial.new()
	mat.shader=preload("res://armor.gdshader")
	mat.set_shader_parameter("pattern",i if field else 0)
	surface.set_material(mat)
	surface.index()
	return surface.commit()
