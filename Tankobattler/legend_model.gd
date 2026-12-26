extends RefCounted
## Low-poly hangar models, in local axes +X forward, +Y up, Z across.
## Each colour group is baked into a single surface, independent of part count.
const SCHEMES={
	5:["Жар-птица","831626","eb3924","ffb741","ff620b","330f1d"],
	11:["Полярный волк","93aabc","e4e9ec","4086af","24eaff","20324b"],
	17:["Нефритовый дракон","007568","28bf97","ffce58","82ffd3","092f31"]
}
const RUBBER=Color("151924")
const IRON=Color("333e4b")
const STEEL=Color("718294")
const EDGE=Color("b1bec8")
var parts={}
var hull:Color
var accent:Color
var trim:Color
var lamp:Color
var dark:Color

func face(a:Vector3,b:Vector3,c:Vector3,col:Color):
	var key=col==lamp
	if not parts.has(key):
		var s=SurfaceTool.new()
		s.begin(Mesh.PRIMITIVE_TRIANGLES)
		parts[key]=s
	var surface=parts[key]
	var norm=(b-a).cross(c-a).normalized()
	if norm.is_zero_approx(): return
	for p in [a,c,b]:
		surface.set_normal(norm)
		surface.set_color(col)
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

func chassis(i):
	var wheels=7 if i==11 else 6
	box(-.14,.91,0,6.45,.95,3.04,IRON,.48,.94,.045)
	box(-.05,1.31,0,6.84,.53,3.58,dark,.31,.92,.034)
	for s in [-1,1]:
		var z=1.53*s
		box(-.12,.66,z,6.09,.98,.79,RUBBER,.25)
		for j in wheels:
			var x=lerpf(-2.66,2.52,float(j)/(wheels-1))
			var r=.42 if i==11 else .485
			wheel(x,.626,z,r,.79,RUBBER)
			wheel(x,.626,z+s*.404,r*.81,.05,IRON)
			wheel(x,.626,z+s*.441,r*.6,.046,dark)
			wheel(x,.626,z+s*.47,r*.34,.035,trim if j in [0,wheels-1] else STEEL)
			wheel(x,.626,z+s*.5,r*.17,.045,IRON)
			for k in 6:
				var pos=Vector2.from_angle(k*PI/3)*r*.52
				wheel(x+pos.x,.626+pos.y,z+s*.482,.032,.02,STEEL)
		for j in 28:
			var x=-3.07+.22*j
			box(x,.102,z,.18,.15,.87,IRON)
			box(x,.053,z,.116,.095,.64,RUBBER)
		for end in [-1,1]:
			for j in 10:
				var a=(j+.5)*PI/10
				var x=-.12+end*(2.94+.5*sin(a))
				var y=.67+.52*cos(a)
				box(x,y,z,.17,.165,.86,IRON)
				box(x+end*.08*sin(a),y+.08*cos(a),z,.086,.084,.56,STEEL)
		box(-.12,1.31,z,6.93,.19,1.01,STEEL,.16)
		for k in 7:
			var x=-2.98+k*.961
			box(x,1.18,s*1.98,.93,.60,.21,dark,.047,.98,.06)
			box(x+.03,1.27,s*2.087,.825,.39,.042,hull if k%3!=0 else accent)
			box(x,1.47,s*1.61,.91,.16,.89,hull,.064,.94,.04)
			box(x+.29,1.575,s*1.61,.066,.048,.73,trim)
			for j in [-1,1]: wheel(x+j*.31,1.35,s*2.116,.038,.03,STEEL)
		# Luminous running lights flank a wedge of glacis armour.
		box(3.27,1.46,1.46*s,.28,.35,.73,IRON,.09,.97,.05)
		box(3.432,1.48,1.46*s,.06,.147,.55,lamp)
		box(3.47,1.48,1.46*s,.052,.17,.05,IRON)
		box(-3.52,1.35,s*1.42,.27,.15,.39,trim)
		for j in 3:
			var tz=s*(.18+.32*j)
			box(3.21,1.14,tz,.234,.365,.282,IRON,.032)
			box(3.335,1.17,tz,.025,.225,.21,hull)
		rod(Vector3(3.17,.85,.77*s),Vector3(3.36,.85,.77*s),.135,STEEL)
		for k in 6:
			var x=-2.7+.966*k
			box(x,.972,2.088*s,.46,.085,.029,trim if k in [0,5] else STEEL)
		for k in 3:
			var x=-1.42+.96*k
			if i==5:
				rod(Vector3(x-.28,1.42,2.121*s),Vector3(x+.14,1.12,2.121*s),.048,trim,.011,5)
				rod(Vector3(x-.10,1.42,2.121*s),Vector3(x+.31,1.12,2.121*s),.044,trim,.01,5)
			elif i==11:
				box(x,1.27,2.128*s,.316,.305,.026,dark)
				box(x,1.27,2.153*s,.163,.167,.023,lamp)
			else:
				rod(Vector3(x-.29,1.25,2.129*s),Vector3(x,1.42,2.129*s),.044,trim,-1.,5)
				rod(Vector3(x,1.42,2.129*s),Vector3(x+.29,1.25,2.129*s),.044,trim,-1.,5)
		for k in 3:
			xplate(2.16+.42*k,s)
		for k in 9:
			box(-3.18+k*.138,1.639,.66*s,.077,.095,.9,IRON)
		box(-2.68,1.655,1.16*s,1.22,.065,.044,trim)
	box(-.03,1.594,0,6.4,.15,2.35,hull,.3,.985,.025)
	box(2.45,1.707,0,1.37,.11,.73,dark,.19)
	for k in 3:
		for s in [-1,1]:
			var x=3.12-.285*k
			wing([[x,0],[x-.2,.33],[x-.32,.33],[x-.12,0]],s,1.767,.025,trim if k==0 else accent)
	disk(0,1.65,0,1.46,.17,IRON)
	disk(0,1.82,0,1.435,.075,trim)
	disk(0,1.895,0,1.44,.095,dark)

func xplate(x,s):
	box(x,1.675,.794*s,.387,.128,.81,hull,.08,.92,.05)
	box(x+.118,1.746,.794*s,.05,.024,.72,accent)

func turret(i):
	var ring
	if i==5:
		ring=[[-1.85,-.83],[-1.10,-1.47],[.52,-1.55],[1.83,-.69],[1.9,.69],[.52,1.55],[-1.1,1.47],[-1.85,.83]]
	elif i==11:
		ring=[[-2.49,-1.28],[.60,-1.52],[2.12,-.93],[2.12,.93],[.60,1.52],[-2.49,1.28]]
	else:
		ring=[[-2.04,-.87],[-1.44,-1.43],[.06,-1.59],[2.36,-.62],[2.36,.62],[.06,1.59],[-1.44,1.43],[-2.04,.87]]
	extrude(ring,1.94,.76,dark,.86,-.14,.07)
	extrude(ring,2.25,.49,hull,.8,-.19,.06)
	for s in [-1,1]:
		var reach=2.44 if i==17 else (2.16 if i==11 else 1.94)
		wing([[reach,.33],[reach-.04,.82],[.29,1.78],[-.36,1.48],[-.15,.84]],s,2.04,.53,accent,.76,-.19)
		wing([[reach-.12,.41],[reach-.1,.72],[.28,1.69],[-.25,1.43],[.05,.9]],s,2.55,.15,trim,.85,-.04)
		wing([[reach-.18,.49],[reach-.14,.68],[.13,1.59],[-.2,1.49],[.01,1.06]],s,2.699,.06,dark)
		rod(Vector3(reach-.09,2.4,.80*s),Vector3(.32,2.4,s*1.78),.054,lamp,-1.,6)
		for k in 3:
			var x=.36+.39*k
			box(x,2.757,(1.365-.21*k)*s,.19,.076,.19,trim,.03)
		for k in 4:
			var x=-.34-k*.29
			rod(Vector3(x,2.27,1.48*s),Vector3(x+.09,2.58,1.76*s),.125,IRON)
			rod(Vector3(x+.09,2.58,1.76*s),Vector3(x+.11,2.63,1.80*s),.123,trim)
			rod(Vector3(x+.11,2.63,1.80*s),Vector3(x+.12,2.64,1.81*s),.09,RUBBER)
		box(1.59,2.55,.55*s,.48,.38,.45,IRON,.074,.97,.065)
		box(1.841,2.575,.55*s,.06,.185,.34,lamp)
		if i==5:
			# Brass-edged overlapping flight feathers.
			for k in 4:
				var x=-.22-.30*k
				var z=1.09-.17*k
				var tip=-1.98-.26*k
				wing([[x+.55,z-.05],[x+.22,z+.45],[tip,z+1.02],[tip+.36,z+.43]],s,2.66+.084*k,.151,trim,.86,-.18)
				wing([[x+.34,z+.09],[x+.13,z+.38],[tip+.09,z+.91],[tip+.45,z+.48]],s,2.811+.084*k,.061,accent if k%2==0 else hull,.91,-.085)
				rod(Vector3(x+.04,2.89+.084*k,(z+.27)*s),Vector3(tip+.41,2.89+.084*k,(z+.69)*s),.038,lamp,.009,6)
		elif i==11:
			box(-1.27,2.67,1.19*s,2.34,.4,.76,hull,.145,.92,.045)
			for k in 4:
				box(-.53-k*.5,2.9,s*1.21,.38,.1,.59,dark,.05)
				box(-.58-k*.5,2.96,s*1.24,.12,.033,.44,lamp)
			wing([[1.72,.38],[.54,1.32],[-.47,1.59],[.04,.88]],s,2.78,.12,accent,.94)
			wing([[1.73,.46],[.89,1.06],[.28,1.14],[.64,.72]],s,2.903,.049,dark)
			wing([[1.38,.64],[.83,.96],[.51,.99],[.84,.81]],s,2.953,.025,lamp)
			wing([[-.1,.71],[-.65,1.23],[-1.45,1.54],[-1.05,.82]],s,2.92,.47,hull,.32,-.54)
		else:
			for k in 5:
				var x=.45-.48*k
				wing([[x+.43,.77],[x,1.34],[x-.88,1.74],[x-.45,.79]],s,2.59+k*.049,.244,trim,.92,-.21)
				wing([[x+.32,.85],[x-.10,1.30],[x-1.,1.64],[x-.59,.86]],s,2.835+k*.049,.072,hull if k%2 else accent,.91,-.06)
			rod(Vector3(.29,2.91,.73*s),Vector3(-.75,3.28,1.21*s),.215,trim,.144,7)
			rod(Vector3(-.75,3.28,1.21*s),Vector3(-2.71,3.47,1.39*s),.154,trim,.006,7)
			rod(Vector3(-1.17,3.32,1.26*s),Vector3(-1.91,3.56,1.71*s),.099,trim,.003,7)
	# Cupola, optics and rear radio module.
	disk(-.56,2.74,.19,.69,.156,IRON)
	disk(-.56,2.89,.19,.59,.126,trim)
	disk(-.56,3.01,.19,.456,.067,dark)
	for j in 6:
		var a=TAU*j/6
		disk(-.56+.522*cos(a),3.02,.19+.522*sin(a),.037,.04,STEEL)
	box(-.48,3.145,.19,.48,.15,.20,IRON,.033)
	box(.15,2.95,-.46,.49,.42,.49,dark,.081,.9,.05)
	box(.38,2.99,-.46,.06,.177,.34,lamp)
	for x in [-1.76,-1.5]:
		disk(x,2.63,-.52,.109,.33,STEEL)
		rod(Vector3(x,2.93,-.52),Vector3(x-.24,3.87 if x< -1.6 else 3.58,-.52),.029,IRON,.012,6)

func barrel(i):
	var y=2.39
	box(1.67,y,0,1.27,.91,.91,IRON,.18,.89,.06)
	var sections=[[1.95,2.42,.372,hull],[2.4,2.54,.369,trim],[2.54,3.29,.252,IRON],[3.29,3.88,.31,dark],[3.88,4.01,.29,trim],[4.,5.72,.196,hull],[5.72,6.21,.266,IRON],[6.21,6.39,.269,trim]]
	for section in sections:
		rod(Vector3(section[0],y,0),Vector3(section[1],y,0),section[2],section[3],-1.,12)
	for x in [2.67,2.88,3.09,4.23,5.51]:
		rod(Vector3(x,y,0),Vector3(x+.064,y,0),.265 if x<3.2 else .21,STEEL)
	for s in [-1,1]:
		box(4.81,y,.194*s,1.22,.062,.032,lamp)
	if i==11: box(5.96,y,0,.59,.6,.62,dark,.085,.975,.064)
	rod(Vector3(6.39,y,0),Vector3(6.41,y,0),.183,RUBBER)
	rod(Vector3(6.412,y,0),Vector3(6.422,y,0),.119,lamp)

func build(i:int):
	parts.clear()
	var scheme=SCHEMES[i]
	hull=Color(scheme[1])
	accent=Color(scheme[2])
	trim=Color(scheme[3])
	lamp=Color(scheme[4])
	dark=Color(scheme[5])
	chassis(i)
	turret(i)
	barrel(i)
	var mesh=ArrayMesh.new()
	for emissive in parts:
		var st=parts[emissive]
		var mat=StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo=true
		mat.vertex_color_is_srgb=true
		mat.metallic=.32
		mat.roughness=.42
		if emissive:
			mat.emission_enabled=true
			mat.emission=lamp
			mat.emission_energy_multiplier=1.18
		st.set_material(mat)
		st.index()
		st.commit(mesh)
	parts.clear()
	return mesh
