extends RefCounted
## Presentation-only copy of one authoritative battle. Never decides damage.
const C=preload("res://catalog.gd")
var units=[]
var traces=[]
var time=0.0
var result=null
var last_skill=""
var last_tick=-1

func age_fx(dt):
	for i in range(traces.size()-1,-1,-1):
		traces[i].age+=dt
		if traces[i].age>=traces[i].life: traces.remove_at(i)

func point_from(raw,flip):
	var p=Vector2(float(raw.x),float(raw.y))
	return Vector2(4,5)-p if flip else p

func apply(snapshot,flip):
	var tick=int(snapshot.tick)
	var fresh=tick>last_tick
	var contiguous=last_tick>=0 and tick-last_tick<=3
	var previous={}
	for u in units: previous[u.uid]=u
	var updated=[]
	var by_uid={}
	time=tick*.1
	for src in snapshot.units:
		var u=src.duplicate()
		u.uid=int(src.uid)
		u.i=int(src.i)
		u.star=int(src.star)
		u.side=1-int(src.side) if flip else int(src.side)
		u.p=point_from(src.p,flip)
		u.angle=float(src.angle)+(PI if flip else 0.0)
		u.stun=0.0
		var prev=previous.get(u.uid)
		u.old=prev.p if fresh and contiguous and prev else u.p
		u.old_angle=prev.angle if fresh and contiguous and prev else u.angle
		u.down_at=time if prev and prev.hp>0 and u.hp<=0 else (prev.get("down_at",-10.0) if prev else -10.0)
		updated.append(u)
		by_uid[u.uid]=u
	units=updated
	result=null if snapshot.result==null else int(snapshot.result)*(-1 if flip else 1)
	if fresh:
		for shot in snapshot.get("shots",[]):
			var a=point_from(shot.from,flip)
			var b=point_from(shot.to,flip)
			var duration=clampf(.145+.075*a.distance_to(b),.10,.55)
			traces.append({"age":0.0,"life":duration+.25,"flight":duration,"from":a,"to":b,"arc":shot.arc})
		for cast in snapshot.get("casts",[]):
			var a=point_from(cast.from,flip)
			var caster=by_uid.get(int(cast.uid),{"p":a,"angle":0.0})
			var targets=cast.targets.map(func(v):return point_from(v,flip))
			traces.append({"age":0.0,"life":1.17,"id":cast.id,"from":a,"caster":caster,"targets":targets})
			if C.ABILITIES.has(cast.id): last_skill=C.ABILITIES[cast.id].name
		if traces.size()>64: traces=traces.slice(-64)
	last_tick=tick
	return fresh
