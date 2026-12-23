extends RefCounted
## Pure client-side seasonal presentation. No combat state, hit testing,
## RNG used by the game, save data or network protocol is modified.
# 23 Dec 2026 00:00 MSK through 10 Jan 2027 23:59:59 MSK.
const START_UNIX=1797973200
const END_UNIX=1799614800
const ROOT="res://assets/new_year/"
var enabled=false
var elapsed=0.0
var hero:Texture2D
var terrain:Texture2D
var tree:Texture2D
var santa_idle:Texture2D
var santa_wave:Texture2D
var throw_sound:AudioStream
var impact_sound:AudioStream
var flakes=[]

static func active_at(unix_time:float)->bool:
	return unix_time>=START_UNIX and unix_time<END_UNIX

func sync_date(unix_time:float)->bool:
	var want=active_at(unix_time)
	if want==enabled: return false
	enabled=want
	if enabled:
		if hero==null:
			hero=load(ROOT+"hero.webp")
			terrain=load(ROOT+"terrain.webp")
			tree=load(ROOT+"tree.webp")
			santa_idle=load(ROOT+"ded_moroz_idle.webp")
			santa_wave=load(ROOT+"ded_moroz_wave.webp")
			throw_sound=load(ROOT+"snow_throw.wav")
			impact_sound=load(ROOT+"snow_impact.wav")
			# Independent deterministic particles; do not touch global game RNG.
			var random=RandomNumberGenerator.new()
			random.seed=20261223
			for i in 92:
				flakes.append([random.randf(),random.randf(),random.randf_range(24,78),random.randf_range(.8,2.4),random.randf_range(.26,.75),random.randf_range(0,TAU)])
		elapsed=0.0
	return true

func advance(dt:float):
	if enabled: elapsed+=minf(dt,.15)

func cover_rect(texture:Texture2D,area:Rect2,vertical_anchor=.5)->Rect2:
	var size=texture.get_size()
	var zoom=maxf(area.size.x/size.x,area.size.y/size.y)
	var crop=area.size/zoom
	return Rect2(Vector2((size.x-crop.x)*.5,(size.y-crop.y)*vertical_anchor),crop)

func draw_tree(canvas,center:Vector2,height:float):
	if not enabled or tree==null: return
	var width=height*tree.get_width()/float(tree.get_height())
	canvas.draw_texture_rect(tree,Rect2(center-Vector2(width*.5,height),Vector2(width,height)),false)

func draw_santa(canvas,feet:Vector2,height:float):
	if not enabled or santa_idle==null or santa_wave==null: return
	# A slow breathing motion plus a periodic wave. Both poses share a
	# matching transparent canvas/foot anchor, so there is no position jump.
	var phase=fposmod(elapsed,7.5)
	var waving=phase>=3.8 and phase<5.4
	var texture=santa_wave if waving else santa_idle
	var width=height*texture.get_width()/float(texture.get_height())
	var bob=sin(elapsed*2.35)*1.1
	var angle=sin(elapsed*1.65)*.025
	if waving: angle+=sin((phase-3.8)*9.0)*.035
	canvas.draw_set_transform(feet+Vector2(0,bob),angle)
	canvas.draw_texture_rect(texture,Rect2(-width*.5,-height,width,height),false)
	canvas.draw_set_transform(Vector2.ZERO)

func draw_snow(canvas,area:Rect2):
	if not enabled or not area.has_area(): return
	# Only the illustration/battlefield is snowed on, never the buttons,
	# shop, HP badges or modal. Snow is a draw-only node.
	for f in flakes:
		var y=fposmod(f[1]*area.size.y+elapsed*f[2],area.size.y)
		var x=fposmod(f[0]*area.size.x+elapsed*(8+f[2]*.16)+sin(elapsed*.65+f[5])*11,area.size.x)
		if x<3 or x>area.size.x-3 or y<3 or y>area.size.y-3: continue
		var point=area.position+Vector2(x,y)
		canvas.draw_circle(point,f[3],Color(.95,.98,1,f[4]),true,-1,true)

static func powder(canvas,point:Vector2,t:float,radius:float=35.0,count:int=12,alpha:float=1.0):
	if t<0 or t>=1: return
	var progress=sqrt(maxf(0,t))
	var opacity=(1-t)*alpha
	canvas.draw_circle(point,5+radius*.26*progress,Color(.86,.95,1,.25*opacity),true,-1,true)
	for j in count:
		var direction=Vector2.from_angle(j*2.399)
		var distance=radius*progress*(.46+.54*absf(sin(j*11.7)))
		var p=point+direction*distance+Vector2(0,9*t*t)
		canvas.draw_circle(p,1.3+2.8*(1-t)*absf(cos(j*3.1)),Color(.94,.98,1,opacity),true,-1,true)

static func snowball(canvas,src:Vector2,dst:Vector2,t:float,lift:float=0.0,size:float=1.0,alpha:float=1.0):
	if t<0 or t>=2: return
	if t>=1:
		powder(canvas,dst,t-1,33*size,12,alpha)
		return
	var head=src.lerp(dst,t)+Vector2.UP*4*lift*t*(1-t)
	var velocity=(dst-src+Vector2.UP*4*lift*(1-2*t)).normalized()
	for i in 4:
		var tail=head-velocity*(8+i*5)*size
		canvas.draw_circle(tail,(2.7-i*.48)*size,Color(.89,.97,1,(4-i)*.12*alpha),true,-1,true)
	# A rounded, shaded snowball, not a reskinned light beam.
	canvas.draw_circle(head+Vector2(1.3,1.7)*size,6.8*size,Color(.38,.57,.72,.68*alpha),true,-1,true)
	canvas.draw_circle(head,6.2*size,Color(.94,.98,1,alpha),true,-1,true)
	canvas.draw_circle(head+Vector2(-1.7,-2.0)*size,2.7*size,Color(1,1,1,alpha),true,-1,true)
