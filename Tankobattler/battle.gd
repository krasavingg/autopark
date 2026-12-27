extends RefCounted
const C = preload("res://catalog.gd")
var units = []
var shots = []
var casts=[]
var casting=null
var traces=[]

func age_fx(dt):
	for i in range(traces.size()-1,-1,-1):
		var e=traces[i]
		e.age+=dt
		if e.age>=e.life: traces.remove_at(i)

func capture():
	for shot in shots:
		var flight=clampf((.145+.075*shot[0].distance_to(shot[1])),.10,.55)
		traces.append({"age":0.0,"life":flight+.25,"flight":flight,"from":shot[0],"to":shot[1],"arc":shot[3]})
	for e in casts:
		e.age=0.0
		e.life=1.17
		traces.append(e)
	if traces.size()>64: traces=traces.slice(-64)

var time = 0.0
var result = null
var events=[]
var last_skill = ""

static func bonus(team, key, value, group):
	var types = {}
	for u in team:
		if u and C.roster[u.i][key] == value:
			types[u.i] = true
	if key=="nation" and types.size()==6 and group.has("combined"):
		var partners=team.filter(func(u):return u and C.roster[u.i].nation!=value)
		if partners.size()==2 and partners[0].i!=partners[1].i and C.roster[partners[0].i].nation==C.roster[partners[1].i].nation:
			return group.combined
	var v = 0.0
	for k in group.threshold.size():
		if types.size() >= group.threshold[k]:
			v = group.values[k]
	return v

func add_side(board,side):
	var team = board.slice(0,15)
	for slot in team.size():
		var card = team[slot]
		if not card: continue
		var d = C.roster[card.i]
		var n = bonus(team,"nation",d.nation,C.NATIONS[d.nation])
		var r = bonus(team,"role",d.role,C.ROLES[d.role])
		var mult = [0,1.0,1.65,2.65][card.star]
		var hp = d.hp*mult*(1+n if d.nation=="ru" else 1)
		var pos = Vector2(slot%5,3+slot/5)
		if side: pos = Vector2(4,5)-pos
		units.append(dict_unit(card,d,pos,side,hp,mult,n,r,team))

func dict_unit(card,d,pos,side,hp,mult,n,r,team):
	return {"i":card.i,"star":card.star,"side":side,"p":pos,"hp":hp,"maxhp":hp,
		"dmg":d.damage*mult*(1+n if d.nation=="us" else 1)*(1+r if d.role=="main" else 1),
		"armor":d.armor+(r if d.role=="heavy" else 0),"cd":randf_range(.22,.6),"healcd":1.0,"taken":0.0,"blocked":0.0,"kills":0,"repaired":0.0,"fired":0,"death":-1.0,"dealt":0.0,"aim":pos,"old":pos,"angle":PI if side else 0.0,"old_angle":PI if side else 0.0,"target_uid":-1,"avoid":0.0,"cast_at":-2.0,"uid":units.size(),"heal":mult*(23+4*d.cost)*(1+r),
		"reload":d.reload/(1+(n if d.nation=="cn" else 0)+(r if d.role=="recon" else 0)),
		"synergy":n,"last_hit":-1,"reserve":0.0,"spent":false,"role_bonus":r,"rage":15.0,"gain":1+bonus(team,"spirit","spirit",C.SPIRITS.spirit) if d.spirit else 1,
		"stun":0,"slow":0,"buff":0,"mark":0,"breach":0,"guard":0,"shield":0.0,"until":0,"aux":false,"parent_uid":-1,"expires":100}

func linked(a):
	for u in units:
		if u.uid!=a.uid and u.side==a.side and not u.aux and u.hp>0 and a.p.distance_squared_to(u.p)<=2.25: return true
	return false

func hit(a,b,factor):
	if b.hp<=0 or factor<=0: return
	var armor = clampf(b.armor+(.15 if b.guard>time else 0)-(.1 if b.breach>time else 0),0,.75)
	var nation=C.roster[a.i].nation
	if nation=="de" and a.last_hit==b.uid: factor*=1+a.synergy
	if nation=="fr" and a.synergy>0 and linked(a): factor*=1+a.synergy
	a.last_hit=b.uid
	var damage = a.dmg*factor*(1-armor)*(1.25 if b.mark>time else 1)
	var absorbed = minf(b.shield,damage)
	b.shield -= absorbed
	var extra=minf(b.reserve,damage-absorbed)
	b.reserve-=extra
	absorbed+=extra
	var lost=minf(b.hp,damage-absorbed)
	a.dealt+=lost
	b.taken+=lost
	b.blocked+=absorbed
	b.hp = maxf(0,b.hp-damage+absorbed)
	if not b.spent and b.hp>0 and b.hp<=b.maxhp*.5 and C.roster[b.i].nation=="gb":
		b.spent=true
		b.reserve=b.maxhp*b.synergy
	if b.hp<=0:
		b.down_at=time
		b.death=time
		if not b.aux: a.kills+=1
	b.rage += (4+30*(damage-absorbed)/b.maxhp)*b.gain
	if casting!=null: casting.targets.append(b.p)

func shield(u,f):
	if casting!=null: casting.targets.append(u.p)
	u.shield=maxf(u.shield,u.maxhp*f)
	u.until=time+4

func heal(a,u,v):
	a.repaired+=minf(v,u.maxhp-u.hp)
	if casting!=null: casting.targets.append(u.p)
	u.hp=minf(u.maxhp,u.hp+v)

func cast(a,b,foes,allies,wounded):
	var id=C.roster[a.i].id
	if id in ["m113","wz","berge","fv","dcl"] and wounded.is_empty(): return false
	if C.ABILITIES[id].kind=="defense" and a.hp>=a.maxhp*.9 and a.p.distance_to(b.p)>C.roster[a.i].range+1: return false
	a.rage=0
	a.cd=maxf(a.cd,.24)
	a.aim=b.p
	last_skill=C.roster[a.i].name+"   /   "+C.ABILITIES[id].name
	a.cast_at=time
	casting={"id":id,"from":a.p,"caster":a,"targets":[]}
	casts.append(casting)
	events.append("%.1f   %s   %s   %s"%[time,"▲" if a.side==0 else "▼",C.roster[a.i].name,C.ABILITIES[id].name])
	match id:
		"leo1":
			hit(a,b,1.8)
			b.breach=time+3
		"luchs":
			hit(a,b,.9)
			b.mark=time+3
		"pzh":
			hit(a,b,1.05)
			hit(a,b,1.05)
		"leo4":
			shield(a,.22)
			a.guard=time+3
		"berge":
			heal(a,wounded[0],wounded[0].maxhp*.28)
			wounded[0].stun=0
		"leo7": hit(a,b,2.4 if a.last_hit==b.uid else 1.7)
		"cent": hit(a,b,2.2 if b.hp>b.maxhp*.5 else 1.65)
		"fv":
			var v=wounded[0]
			heal(a,v,v.maxhp*(.35 if v.hp<v.maxhp*.5 else .2))
		"as90","caesar":
			var slow=id=="as90"
			for v in [b]+foes.filter(func(x):return x.uid!=b.uid):
				if v.p.distance_to(b.p)<=(1.4 if slow else 1.5):
					hit(a,v,(1.45 if v.uid==b.uid else .4) if slow else (1.3 if v.uid==b.uid else .5))
					if slow: v.slow=time+2
		"chief":
			shield(a,.2)
			a.guard=time+5
		"warrior":
			hit(a,b,1.55)
			b.slow=time+4
		"chall":
			shield(a,.24)
			var near=allies.filter(func(x):return x.uid!=a.uid and x.hp>0 and not x.aux)
			near.sort_custom(func(x,y):return x.p.distance_squared_to(a.p)<y.p.distance_squared_to(a.p))
			if near.size(): shield(near[0],.23)
		"amx50":
			hit(a,b,1.2)
			shield(a,.12)
		"amx10":
			hit(a,b,1)
			b.mark=time+2.5
			b.slow=time+1
		"amx30":
			hit(a,b,1)
			hit(a,b,1)
			a.buff=time+2
		"dcl":
			var near=wounded.duplicate()
			near.sort_custom(func(x,y):return x.p.distance_squared_to(a.p)<y.p.distance_squared_to(a.p))
			heal(a,near[0],near[0].maxhp*.3)
			shield(near[0],.09)
		"leclerc":
			hit(a,b,1.9)
			if linked(a): hit(a,b,.55)
		"t55": hit(a,b,2.2)
		"bmp1":
			hit(a,b,.8)
			b.mark=time+4
		"isu","m109","plz":
			var f={"isu":[1.6,.55],"m109":[1.35,.6],"plz":[1.15,.45]}[id]
			for v in [b]+foes.filter(func(x):return x!=b):
				if v.p.distance_to(b.p)<=1.4:
					hit(a,v,f[0] if v==b else f[1])
					if id=="plz": v.slow=time+3
		"t72": shield(a,.3)
		"m60":
			shield(a,.25)
			a.guard=time+4
		"abrams":
			shield(a,.3)
			var others=allies.filter(func(v):return v!=a and v.hp>0)
			others.sort_custom(func(x,y):return x.p.distance_to(a.p)<y.p.distance_to(a.p))
			for v in others.slice(0,2): shield(v,.14)
		"brem":
			for v in allies:
				if v.aux and v.parent_uid==a.uid and v.hp>0:
					casting.targets.append(v.p)
					casting=null
					v.expires=time+7
					a.repaired+=v.maxhp-v.hp
					v.hp=v.maxhp
					return true
			var bot=a.duplicate()
			bot.aux=true
			bot.parent_uid=a.uid
			bot.uid=units.size()
			bot.expires=time+7
			bot.maxhp=135*[0,1,1.65,2.65][a.star]
			bot.heal=42*[0,1,1.65,2.65][a.star]
			bot.healcd=.25
			bot.dealt=0
			for key in ["taken","blocked","kills","repaired","fired"]: bot[key]=0
			bot.hp=bot.maxhp
			bot.p.x+=.38 if a.p.x<2 else -.38
			bot.old=bot.p
			units.append(bot)
			casting.targets.append(bot.p)
		"t90","bradley":
			for k in (2 if id=="t90" else 3):
				for v in foes:
					if v.hp>0 and a.p.distance_to(v.p)<=C.roster[a.i].range:
						hit(a,v,1.1 if id=="t90" else .65)
						break
		"m48":
			hit(a,b,1.8)
			b.breach=time+4
		"m113","wz":
			for v in wounded.slice(0,1 if id=="m113" else 2): heal(a,v,v.maxhp*(.3 if id=="m113" else .25))
		"type59":
			hit(a,b,1.3)
			b.stun=time+1.5
		"type63","type96":
			a.buff=time+4
			if id=="type96": heal(a,a,a.maxhp*.22)
		"type99":
			hit(a,b,2.1)
			foes.sort_custom(func(x,y):return x.p.distance_to(b.p)<y.p.distance_to(b.p))
			for v in foes:
				if v!=b and v.p.distance_to(b.p)<=2.8:
					hit(a,v,.5)
					break
	casting=null
	return true

func step():
	if result!=null: return
	time+=.1
	shots.clear()
	casts.clear()
	var order=units.duplicate()
	if roundi(time*10)%2: order.reverse()
	for u in order:
		u.old=u.p
		u.old_angle=u.angle
		if u.until<=time: u.shield=0
		if u.expires<=time: u.hp=0
	var teams=[[],[]]
	for u in units:
		if u.hp>0: teams[u.side].append(u)
	for a in order:
		if a.hp<=0: continue
		var d=C.roster[a.i]
		var foes=teams[1-a.side].filter(func(v):return v.hp>0)
		if foes.is_empty(): continue
		var b=foes[0]
		for v in foes:
			if v.p.distance_squared_to(a.p)<b.p.distance_squared_to(a.p): b=v
		# Retain a nearby current target instead of swapping every 100 ms.
		for v in foes:
			if v.uid==a.target_uid and v.p.distance_to(a.p)<=b.p.distance_to(a.p)+.25:
				b=v
				break
		a.target_uid=b.uid
		if a.rage>=99 and d.id in ["bradley","t90"]:
			foes.sort_custom(func(x,y):return x.p.distance_squared_to(a.p)<y.p.distance_squared_to(a.p))
		var allies=teams[a.side]
		var wounded=allies.filter(func(v):return v.hp>0 and v.hp<v.maxhp and a.p.distance_to(v.p)<=3.2) if d.role=="support" else []
		wounded.sort_custom(func(x,y):return x.hp/x.maxhp<y.hp/y.maxhp)
		a.rage+=.7*a.gain
		a.healcd-=.1
		a.cd-=.1*(.65 if a.slow>time else 1)*((1.5 if d.id=="type63" else 1.35) if a.buff>time else 1)
		if a.stun>time: continue
		if d.role=="support" and a.healcd<=0:
			for v in wounded:
				if v!=a:
					heal(a,v,a.heal)
					a.healcd=1.05 if a.aux else 1.35
					break
		if a.aux: continue
		a.angle=lerp_angle(a.angle,a.p.direction_to(b.p).angle()+PI/2,.45)
		var near=a.p.distance_to(b.p)<=d.range
		if a.rage>=99.999 and (a.p.distance_to(b.p)<=d.range+.02 or C.ABILITIES[d.id].kind!="attack"):
			if cast(a,b,foes,allies,wounded): continue
		if not near:
			var walk={"recon":.118,"heavy":.063,"artillery":.056}.get(d.role,.078)
			var delta=a.p.direction_to(b.p)*minf(a.p.distance_to(b.p)-d.range+.025,walk*(1.3 if a.buff>time and d.id=="type63" else 1))
			var avoid_target=0.0
			for v in allies:
				if v!=a and v.hp>0:
					var closeness=clampf((.62-v.p.distance_to(a.p+delta))/.25,0.0,1.0)
					avoid_target=maxf(avoid_target,closeness*.8)
			a.avoid=lerpf(a.avoid,avoid_target,.35)
			var length=delta.length()
			delta=(delta+delta.orthogonal()*a.avoid*(1 if a.uid%2 else -1)).limit_length(length)
			a.p=(a.p+delta).clamp(Vector2(-.2,-.2),Vector2(4.2,5.2))
		elif a.cd<=0:
			a.cd=a.reload
			a.fired+=1
			shots.append([a.p,b.p,a.side,d.role=="artillery"])
			hit(a,b,randf_range(.91,1.09))
			a.rage+=18*a.gain
			if d.role=="artillery":
				for v in foes:
					if v!=b and b.p.distance_to(v.p)<1.15: hit(a,v,a.role_bonus)
	var stars=[0,0]
	var hp=[0.0,0.0]
	var total=[0.0,0.0]
	for u in units:
		if u.aux: continue
		total[u.side]+=u.maxhp
		hp[u.side]+=u.hp
		if u.hp>0: stars[u.side]+=u.star
	if time>=34.999 or stars.min()==0:
		var diff=hp[0]/maxf(total[0],1)-hp[1]/maxf(total[1],1)
		result=0 if absf(diff)<.01 and (stars.min()>0 or stars.max()==0) else (stars[0] if diff>0 else -stars[1])
