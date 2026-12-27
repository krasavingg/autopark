extends "res://legend_model.gd"
## Fronts. Native hangar meshes and source geometry for the battlefield atlas.
## Dimensions are stylised for readability at mobile scale.
# length, beam, pairs of road wheels (negative for tyres), turret x, roof,
# turret length, turret width, muzzle x, bore radius, barrel rise, base coat.
const CHASSIS={
	18:[6.65,3.25,7,.08,2.36,3.16,2.72,5.96,.098,.14,"849163"],
	19:[6.50,2.75,-4,.12,2.12,1.63,1.65,2.63,.071,.20,"97a570"],
	20:[7.48,3.48,7,-1.25,2.95,4.41,3.12,6.18,.15,1.60,"657650"],
	21:[7.06,3.54,7,-.16,2.58,4.24,3.11,6.06,.125,.15,"708255"],
	22:[7.10,3.55,7,0.,2.41,0.,0.,0.,0.,0.,"92905d"],
	23:[7.30,3.75,7,-.09,2.71,4.43,3.30,6.33,.133,.10,"5c704c"],
	24:[6.74,3.38,6,.02,2.56,3.21,2.66,5.92,.106,.19,"af9567"],
	25:[5.36,2.83,5,0.,2.03,0.,0.,0.,0.,0.,"c3ab7e"],
	26:[7.12,3.49,6,-1.18,3.12,3.83,3.05,5.58,.155,1.1,"a98a57"],
	27:[7.02,3.54,6,-.14,2.43,3.94,3.06,6.28,.114,.16,"a59269"],
	28:[6.04,3.02,6,-.48,2.58,2.09,2.06,3.52,.076,.32,"c9ac72"],
	29:[7.56,3.67,6,-.38,2.68,4.02,3.12,6.04,.147,.17,"ab946a"],
	30:[6.94,3.42,8,.13,2.96,3.13,2.84,6.22,.129,.27,"72858c"],
	31:[5.90,2.89,-3,-.12,2.41,2.66,2.28,5.42,.096,.13,"798884"],
	32:[8.37,2.60,-3,0.,2.52,0.,0.,0.,0.,0.,"788284"],
	33:[6.48,3.07,5,.17,2.36,3.22,2.66,5.55,.113,.12,"687d87"],
	34:[7.25,3.51,6,0.,2.44,0.,0.,0.,0.,0.,"8a9899"],
	35:[6.98,3.62,6,-.16,2.54,4.27,3.19,6.18,.129,.11,"667a83"]
}
var serial:int
var tier:int
var accent:Color

func suspension(l,w,axles):
	var wheels=axles<0
	var n=absi(axles)
	for s in [-1,1]:
		var z=s*(w*.5-.34)
		var r=.57 if wheels else minf(.47,(l-1.2)/n*.48)
		if not wheels:
			box(0,.62,z,l-.16,1.07,.65,RUBBER,.16,.99)
			for k in 31:
				var x=lerpf(-l*.47,l*.47,k/30.)
				box(x,.12,z,l/39.,.15,.72,IRON)
				box(x,1.14,z,l/37.,.095,.73,STEEL)
		for k in n:
			var x=lerpf(-l*.5+.78,l*.5-.78,float(k)/(n-1))
			if serial==32: x=[-3.1,-1.62,2.89][k]
			wheel(x,.6,z,r,.7,RUBBER)
			wheel(x,.6,z+s*.36,r*.74,.066,dark)
			wheel(x,.6,z+s*.397,r*.54,.042,hull)
			wheel(x,.6,z+s*.43,r*.26,.073,IRON)
			if wheels:
				for t in 14:
					var u=Vector2.from_angle(t*TAU/14)
					wheel(x+r*.92*u.x,.60+r*.92*u.y,z,.072,.69,RUBBER.lightened(.08))
		if serial!=32:
			box(0,1.22,z,l*.97,.12,.81,trim,.05)
			if not wheels:
				for j in 6:
					box((j-2.5)*l*.155,1.07,z+s*.39,l*.15,.43 if tier<2 else .67,.12,hull if j%3 else dark,.04)
			for j in 2:
				box(l*.44-j*.17,1.37,z,.12,.1,.26,WHITE if j==0 else IRON)
				box(-l*.478,1.24,z,.06,.09,.21,Color("be4a37"))

func deck(l,w,tyres):
	box(0,1.,0,l-.32,.78,w-.84,dark,.32,.93)
	box(-.1,1.41,0,l-.26,.42,w-.35,hull,.37,.9,.045)
	plate(Vector3(l*.41,1.39,0),Vector3(l*.18,-.51,0),Vector3.FORWARD*(w-.67),.095,trim)
	var grill=1 if serial in [20,26,28] else -1
	for s in [-1,1]:
		box(grill*l*.35,1.62,s*w*.19,1.1,.066,.84,IRON,.065)
		for j in 7:
			box(grill*l*.35+(j-3)*.14,1.665,s*w*.19,.065,.055,.75,dark)
		if tyres: box(-l*.26,1.35,s*(w*.5-.08),1.03,.3,.25,dark,.07)
		if tier>=2:
			for j in 5:
				box((j-2)*l*.168,1.38,s*(w*.5+.04),l*.16,.41,.24,trim,.095,.88,.06)
		if tier>=3:
			for j in 3:
				box(l*.30,1.59,s*(.49+j*.29),.88,.21,.255,trim,.05,.88)
			box(-l*.39,1.8,s*.92,.99,.39,.55,CLOTH,.06)
	disk(l*.296,1.62,.54,.35,.06,dark)
	box(l*.296,1.73,.54,.19,.13,.4,GLASS)

func cannon(d):
	var x=d[3]
	var y=d[4]
	var l=d[5]
	var w=d[6]
	var h=y-1.65
	var round_top=serial in [18,24,27,30,33]
	var spg=serial in [20,26]
	disk(x,1.6,0,w*.402,.19,IRON)
	if round_top:
		box(x,1.78+h*.28,0,l,h*.58,w,hull,w*.33,.87,.025)
		box(x-.1,y-h*.23,0,l*.91,h*.51,w*.87,trim,w*.29,.75,.07)
	else:
		box(x,1.66+h*.5,0,l,h,w,hull,.18 if spg else .41,.92 if spg else .82,.064)
	if serial==30:
		# Elevated oscillating turret with a rear magazine.
		box(x-.62,y-.21,0,3.25,.54,2.15,hull,.44,.85,.045)
		for j in 6: box(x-1.54,y+.076,(j-2.5)*.26,.68,.087,.19,dark)
	for s in [-1,1]:
		if serial in [23,29,35]:
			wing([[x-.39,.72],[x+l*.46,.23],[x+l*.61,.38],[x+l*.33,w*.48],[x-.47,w*.54]],s,1.74,h*.76,trim,.77,-.08)
		if serial==21: box(x+.88,2.13,s*.85,1.31,.67,1.31,trim,.09,.93)
		if serial==24: box(x-.53,y-.28,s*w*.448,1.18,.57,.34,dark,.07)
		if serial==28: box(x-.4,y-.25,s*.95,1.16,.42,.32,trim,.08)
		if serial in [27,33]:
			box(x+.47,y-.35,s*w*.435,.76,.49,.43,IRON,.08)
			box(x+.87,y-.35,s*w*.435,.05,.32,.31,GLASS)
		if serial==35:
			for a in 4: box(x-.97+.26*a,y-.37,s*1.49,.23,.6,.34,dark,.04)
		if spg:
			for j in 5: box(x-1.24+j*.56,y-.48,s*(w*.46),.42,.72,.16,dark if j%2 else trim,.05)
		for j in (6 if tier==3 else 3):
			var a=Vector3(x+l*.17-j*.135,y-.34,s*w*.39)
			rod(a,a+Vector3(.14,.24,s*.19),.072,IRON)
		if tier>=2: box(x-.63,y-.22,s*(w*.46),l*.37,.46,.41,hull,.095,.86)
		box(x-l*.49,y-.38,s*.33,.21,.48,.57,CLOTH,.04)
		rod(Vector3(x-l*.31,y-.08,s*.58),Vector3(x-l*.37,y+.65,s*.62),.022,IRON)
	var r=d[8]
	var axis=Vector3(d[7]-x-l*.36,d[9],0)
	var start=Vector3(x+l*.36,y-h*.45,0)
	box(start.x,start.y,0,.83,h*.66,w*.31,dark,.17)
	rod(start,start+axis,r,IRON)
	rod(start,start+axis*.39,r*1.7,hull,r*1.39)
	rod(start+axis*.41,start+axis*.82,r*1.17,trim)
	for j in [0.43,.78,.93]: rod(start+axis*j,start+axis*(j+.035),r*1.31,dark)
	if serial in [18,24,30,31,33] or spg:
		rod(start+axis*.92,start+axis,r*1.52,STEEL)
		for j in 3: rod(start+axis*(.93+j*.024),start+axis*(.94+j*.024),r*1.54,IRON)
	rod(start+axis,start+axis*1.006,r*.75,RUBBER)
	disk(x-.34,y,0.46,.39,.15,IRON)
	disk(x-.34,y+.15,.46,.33,.07,trim)
	disk(x+.1,y,-.45,.29,.092,dark)
	box(x+.42,y+.11,-.45,.23,.25,.51,GLASS,.04)
	if serial in [23,29,35] or tier==3:
		box(x-.6,y+.36,.43,.62,.21,.31,IRON)
		rod(Vector3(x-.45,y+.36,.43),Vector3(x+.88,y+.36,.43),.042,STEEL)
		box(x-.57,y+.37,.7,.26,.3,.19,dark)
	if serial==19: box(x-.55,y+.23,0,.25,.44,.61,GLASS)
	box(x-.08,y+.023,0,.86,.048,.126,accent)

func recovery(l,w):
	var side=1 if serial==22 else -1
	box(-.38,2,0,4.47,.85,2.62,hull,.3,.91,.04)
	box(.7,2.52,-side*.65,.86,.26,.78,GLASS,.07)
	disk(-.83,2.41,side*.81,.5,.29,dark)
	var a=Vector3(-.83,2.76,side*.81)
	var b=Vector3(l*.49,2.25,side*.81)
	rod(a,b,.245,trim,.17,6)
	rod(a+Vector3(0,-.31,.13),b+Vector3(0,-.33,.13),.062,STEEL)
	rod(b,b+Vector3.DOWN*.59,.057,IRON)
	box(b.x,1.69,b.z,.23,.23,.21,accent)
	box(l*.5,.64,0,.35,1.03,w+.21,IRON,.08)
	for j in 10: box(l*.5+.17,.59,(j-4.5)*w*.1,.09,.71,.079,trim)
	for j in 2:
		wheel(-1.34+j*1.56,2.07,-1.31*side,.46,.26,RUBBER)
		wheel(-1.34+j*1.56,2.07,-1.45*side,.29,.09,trim)
	if serial==34: box(-2.53,2,0,1.18,1.22,3.18,CLOTH,.16)

func truck(l,w):
	box(0,1.12,0,l,.38,2.17,dark,.15)
	box(2.81,1.96,0,2.45,1.66,w,hull,.16,.91,.05)
	box(3.98,2.29,0,.09,.65,2.03,GLASS)
	box(4.04,2.29,0,.083,.68,.091,trim)
	box(4.06,1.48,0,.12,.3,1.55,IRON)
	for s in [-1,1]:
		box(3.2,2.3,s*1.24,.97,.56,.09,GLASS)
		box(-1.96,1.44,s*1.03,2.37,.59,.43,hull,.09)
		rod(Vector3(-3.35,1.2,s*.86),Vector3(-4,.49,s*1.35),.15,STEEL)
		box(-3.93,.48,s*1.34,.49,.37,.7,dark)
		for j in 4: box(-2.84+j*.53,1.8,s*.98,.22,.16,.31,trim)
		if tier>1: box(2.39,1.83,s*1.31,1.37,.68,.18,trim,.09)
		if tier==3: box(1.87,2.57,s*.9,.72,.33,.66,CLOTH)
	disk(-2.63,1.39,0,.91,.77,hull)
	rod(Vector3(-3.16,1.99,0),Vector3(3.55,3.36,0),.15,dark,.099)
	rod(Vector3(-3.16,2.0,0),Vector3(-.03,2.65,0),.24,trim,.17)
	rod(Vector3(3.16,3.28,0),Vector3(3.67,3.39,0),.18,IRON)

func build(i:int,with_kit=true,rank=1):
	serial=i
	tier=rank
	var d=CHASSIS[i]
	hull=Color(d[10])
	dark=hull.darkened(.25)
	trim=hull.lightened(.18)
	accent=[Color("f4c444"),Color("db7048"),Color("79cfea")][(i-18)/6]
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	suspension(d[0],d[1],d[2])
	if i==32: truck(d[0],d[1])
	else:
		deck(d[0],d[1],d[2]<0)
		if i in [22,34]: recovery(d[0],d[1])
		elif i==25:
			box(-.43,1.87,0,4.1,.73,2.51,hull,.23,.93,.03)
			for j in [-1,1]: disk(-.6,2.24,j*.52,.46,.085,dark)
			disk(.92,2.26,0,.46,.23,trim)
			rod(Vector3(.97,2.55,0),Vector3(2.5,2.57,0),.056,IRON)
			box(-2.48,1.4,0,.24,1.63,1.54,dark,.05)
		else: cannon(d)
	var mat=ShaderMaterial.new()
	mat.shader=preload("res://armor.gdshader")
	mat.set_shader_parameter("pattern",[5,11,17][(i-18)/6])
	surface.set_material(mat)
	surface.index()
	return surface.commit()
