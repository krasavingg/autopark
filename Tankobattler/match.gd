extends Node2D
const C=preload("res://catalog.gd")
const Fight=preload("res://battle.gd")
const SAVE="user://operation.dat"
const PLANS=["m48 type59 m60 m109 bradley abrams t72 t90","t55 bmp1 isu t72 brem type96 t90 type99","type59 type63 plz type96 wz t72 type99 abrams","m48 type96 isu m109 t72 wz t90 abrams"]
const ROTATION=[[[0,1],[2,3]],[[0,2],[3,1]],[[0,3],[1,2]]]
var profile=preload("res://profile.gd").new()
var names=["Вы","Барс","Буран","Искра"]
var players=[]
var shop=[]
var armies=["ru","us","cn"]

func select_armies():
	var bag=C.NATIONS.keys()
	bag.shuffle()
	armies=bag.slice(0,3)

func army_plan(style):
	var ids=[]
	for key in PLANS[style].split(" "):
		for i in 18:
			if C.roster[i].id==key:
				ids.append(C.roster[C.NATIONS.keys().find(armies[i/6])*6+i%6].id)
				break
	return ids

func legal_snapshot(board):
	var out=board.duplicate(true)
	for i in out.size():
		var u=out[i]
		if u and C.roster[u.i].nation not in armies:
			var slot=C.NATIONS.keys().filter(func(n):return n not in armies).find(C.roster[u.i].nation)
			u.i=C.NATIONS.keys().find(armies[slot])*6+u.i%6
	return out
var frozen=false
var turn=1
var selected=-1
var mode="menu"
var msg=""
var msg_age=0.0
var elapsed=0.0
var pairs=[]
var fields=[]
var strikes=[]
var strike_delays=[]
const SALVO_DELAY=1.45
const SALVO_DURATION=3.15
var view=0
var opened=true
var clock=30.0
var history=[]
var scouting=[]
var upgrade_time=[]
var advances=[]
var guide=0
var result_wait=0.0
var menu_open=false
const Doctrine=preload("res://doctrines.gd")
var career=preload("res://career.gd").new()
var operation=""
var trial=false
var orders=[[],[],[],[]]
var choices=[]

func offer_orders():
	if not trial or turn not in [4,9,15]: return
	var pool=range(Doctrine.ITEMS.size())
	pool.shuffle()
	choices=pool.filter(func(i):return i not in orders[0]).slice(0,3)
	panel="orders"

func select_order(i, automatic=false):
	if not trial or mode!="prep" or (panel!="orders" and not automatic) or i not in choices: return
	orders[0].append(i)
	for side in range(1,players.size()):
		if players[side].hp<=0: continue
		var valid=choices.filter(func(j):return j not in orders[side])
		orders[side].append(valid.pick_random())
	choices=[]
	if panel=="orders": panel=""
	save()
	refresh.emit()


func offline():
	return not ranked and not rival

func paused():
	if mode=="prep" and not choices.is_empty(): return false
	return offline() and (menu_open or (mode=="prep" and panel!="" and not tutorial))

func seen(id):
	if mode=="prep" and id!=0:
		if id<scouting.size(): return scouting[id]
		var empty=[]
		empty.resize(23)
		return empty
	return players[id].slots

func capture_scouting():
	scouting=[]
	upgrade_time=[]
	advances=[]
	for p in players:
		var snapshot=p.slots.duplicate(true)
		if turn==1: snapshot.fill(null)
		scouting.append(snapshot)
		upgrade_time.append(0.0)
		advances.append({})

func report_upgrades():
	for i in range(1,players.size()):
		if players[i].hp<=0: continue
		var p=players[i]
		var event={"level":p.lv>p.get("prior_level",2),"two":0,"three":0}
		p.prior_level=p.lv
		var old=scouting[i].duplicate()
		for u in p.slots:
			if not u or u.star<2: continue
			if old.has(u): old.erase(u)
			elif u.star==2: event.two+=1
			else: event.three+=1
		advances[i]=event
		if event.level or event.two or event.three: upgrade_time[i]=5.0

var tutorial=false
var course_active=false
var rival=null
var ranked=false
const NICKS=preload("res://nicknames.gd")
const WAIT_MS=120000
var deadline=0
var remaining=0
var candidates=[]

func collect_opponents():
	candidates=profile.friends.filter(func(f):return not f.snaps.is_empty())
	candidates.sort_custom(func(a,b):return abs(a.rating-profile.me.rating)<abs(b.rating-profile.me.rating))
	candidates=candidates.slice(0,3)
	
func begin_queue():
	collect_opponents()
	remaining=120
	deadline=Time.get_ticks_msec()+WAIT_MS
	panel="queue"
	refresh.emit()
	if candidates.size()==3: complete_queue()

func poll_queue(now):
	if panel!="queue" or not active: return
	if now>=deadline:
		complete_queue()
		return
	var seconds=ceili((deadline-now)/1000.0)
	if remaining!=seconds:
		collect_opponents()
		if candidates.size()==3:
			complete_queue()
			return
		remaining=seconds
		refresh.emit()

func complete_queue():
	if panel!="queue": return
	panel=""
	start(false,null,true,candidates)
	candidates=[]

func seat_type(i):
	if i==0: return "Вы"
	if players[i].has("ghost_profile") or rival: return "Снимок"
	return "Бот"

var report=[]
var panel=""
var page=0
var info=0
var finish_text=""
var fx=AudioStreamPlayer.new()
var music=AudioStreamPlayer.new()
var impact=AudioStreamPlayer.new()
var rng=RandomNumberGenerator.new()
var last_damage=0
var active=true
var latest_save=0
signal refresh

func save():
	if course_active: return
	if mode not in ["prep","result"]: return
	var data={}
	for key in ["armies","operation","trial","orders","choices","scouting","guide","players","shop","frozen","turn","pairs","clock","history","tutorial","rival","ranked","names","opened","mode","last_damage","report","finish_text"]: data[key]=get(key)
	var file=FileAccess.open(SAVE,FileAccess.WRITE)
	if file: file.store_var(data)
	latest_save=ceili(clock)

func resume():
	career.clear_report()
	trial=false
	orders=[[],[],[],[]]
	choices=[]
	operation=str(Time.get_unix_time_from_system())
	scouting=[]
	upgrade_time=[]
	advances=[]
	menu_open=false
	guide=0
	result_wait=4.0
	var data=FileAccess.open(SAVE,FileAccess.READ).get_var()
	armies=["ru","us","cn"]
	for key in data: set(key,data[key])
	for p in players:
		if not p.has("prior_level"): p.prior_level=p.lv
	if tutorial:
		if not data.has("guide"): guide=4 if count_field(players[0])>=2 else (3 if count_field(players[0]) else 2)
		if players[0].slots.slice(15).count(null)<8:
			opened=false
			for i in range(15,23):
				if players[0].slots[i]: selected=i
	selected=-1
	view=0
	panel=""
	if mode=="prep" and not choices.is_empty(): panel="orders"
	if mode=="result":
		panel="result"
		fields=[]
		strikes=[]
		strike_delays=[]
		for pair in pairs:
			fields.append({"time":0.0,"result":last_damage})
			strikes.append(0.0)
			strike_delays.append(0.0)
	refresh.emit()

func start(teach=false,friend=null,rating=false,local_seats=[]):
	career.clear_report()
	operation=str(Time.get_unix_time_from_system())+"-"+str(Time.get_ticks_usec())
	trial=not teach and not friend and not rating
	orders=[[],[],[],[]]
	choices=[]
	tutorial=teach
	if teach or course_active: armies=["ru","us","cn"]
	else: select_armies()
	menu_open=false
	guide=0
	rival=friend
	ranked=rating
	names=["Вы","Барс","Буран","Искра"] if not friend else ["Вы",friend.name]
	players=[]
	history=[]
	var styles=[0,1,2,3]
	styles.shuffle()
	for k in names.size():
		var slots=[]
		slots.resize(23)
		players.append({"hp":50,"coins":7,"lv":2,"xp":0,"slots":slots,"streak":0,"plan":army_plan(styles[k])})
	if ranked and not rival:
		var pool=NICKS.POOL.duplicate()
		pool.shuffle()
		var used=[profile.me.name.to_lower(),"вы"]
		for f in local_seats: used.append(f.name.to_lower())
		for i in range(1,4):
			if i<=local_seats.size():
				var opponent=local_seats[i-1]
				players[i].ghost_profile=opponent
				names[i]=opponent.name
			else:
				var nick=pool.pop_back()
				while nick.to_lower() in used: nick=pool.pop_back()
				names[i]=nick
				used.append(nick.to_lower())
	turn=1
	frozen=false
	prepare()

func stock_left():
	var stock=[]
	for d in C.roster: stock.append([0,24,18,15,12,10][d.cost] if d.nation in armies else 0)
	for q in players:
		if q.hp>0 and not q.has("ghost_profile"):
			for u in q.slots:
				if u: stock[u.i]-=[0,1,3,9][u.star]
	return stock

func offers(p):
	var stock=stock_left()
	if rival:
		for i in stock.size(): stock[i]=int(C.roster[i].nation in armies)
	if not is_same(p,players[0]):
		for i in shop:
			if i>=0: stock[i]-=1
	var cards=[]
	for k in 5:
		var weights=PackedFloat32Array()
		for tier in 5:
			var available=false
			for i in stock.size():
				if stock[i]>0 and C.roster[i].cost==tier+1 and cards.count(i)<3: available=true
			weights.append(C.SHOP_ODDS[str(p.lv)][tier] if available else 0)
		
		if weights.count(0.0)==5:
			cards.append(-1)
			continue
		var cost=1+rng.rand_weighted(weights)
		weights.resize(C.roster.size())
		for i in stock.size():
			weights[i]=maxi(0,stock[i]) if C.roster[i].cost==cost and cards.count(i)<3 else 0
		var pick=rng.rand_weighted(weights)
		if not rival: stock[pick]-=1
		cards.append(pick)
	return cards

func xp(p,n):
	if p.lv==8: return
	p.xp+=n
	while p.lv<8 and p.xp>=C.XP_REQ[str(p.lv)]:
		p.xp-=C.XP_REQ[str(p.lv)]
		p.lv+=1
		if p.lv==8: p.xp=0

func count_field(p):
	return 15-p.slots.slice(0,15).count(null)

func buy(p,i):
	if i<0 or p.coins<C.roster[i].cost: return false
	var slot=p.slots.find(null,15)
	if slot<0:
		if p.slots.count({"i":i,"star":1})<2: return false
		slot=23
		p.slots.append(null)
	p.slots[slot]={"i":i,"star":1}
	p.coins-=C.roster[i].cost
	for star in [1,2]:
		var ids=[]
		for j in p.slots.size():
			var u=p.slots[j]
			if u and u.i==i and u.star==star: ids.append(j)
		if ids.size()<3: break
		p.slots[ids[0]].star+=1
		p.slots[ids[1]]=null
		p.slots[ids[2]]=null
	if p.slots.size()>23: p.slots.resize(23)
	return true

func priority(p,i):
	var index=p.plan.find(C.roster[i].id)
	return 0 if index<0 else 10-index

func score(p,u):
	return [0,1,1.65,2.65][u.star]*(1+.32*C.roster[u.i].cost)*(1+.025*priority(p,u.i))

func ai(p):
	var cards=offers(p)
	var bank=0 if p.hp<16 else mini(16,turn/3*8)
	var size=23-p.slots.count(null)
	if p.lv<mini(8,2+(turn+1)/2) and p.coins>=bank+3 and size>=p.lv:
		p.coins-=3
		xp(p,2)
	while true:
		var values={}
		for i in cards:
			if i>=0: values[i]=priority(p,i)+(12 if p.slots.any(func(u):return u and u.i==i) else 0)
		cards=cards.filter(func(i):return i>=0)
		cards.sort_custom(func(a,b):return values[a]>values[b])
		for i in cards:
			size=23-p.slots.count(null)
			if size>=p.lv and priority(p,i)==0: continue
			if size>=p.lv+2 and p.coins<C.roster[i].cost+bank: continue
			if size>=p.lv+6 and values[i]<12: continue
			if p.slots.has({"i":i,"star":3}): continue
			buy(p,i)
		if p.coins<bank+5 or turn==1: break
		p.coins-=2
		cards=offers(p)
	var army=p.slots.filter(func(u):return u!=null)
	army.sort_custom(func(a,b):return score(p,a)>score(p,b))
	p.slots.fill(null)
	for i in range(p.lv,army.size()): p.slots[15+i-p.lv]=army[i]
	var team=army.slice(0,p.lv)
	var types=["heavy","main","recon","support","artillery"]
	team.sort_custom(func(a,b):return types.find(C.roster[a.i].role)<types.find(C.roster[b.i].role))
	for u in team:
		var order=[14,10,12,13,11,8,6,7] if types.find(C.roster[u.i].role)>=3 else [7,9,5,8,6,12,14,10]
		for k in order:
			if not p.slots[k]:
				p.slots[k]=u
				break

func prepare():
	capture_scouting()
	mode="prep"
	selected=-1
	view=0
	opened=true
	panel=""
	clock=minf(60,27+turn*3)
	if not frozen: shop=offers(players[0])
	if tutorial: shop=[0,1,6,12,2]
	frozen=false
	if rival:
		var snap=rival.snaps[0]
		for s in rival.snaps:
			if s.round<=turn: snap=s
		players[1].slots=legal_snapshot(snap.board)
		pairs=[[0,1]]
	else:
		var live=[1,2,3].filter(func(i):return players[i].hp>0)
		for id in live:
			var p=players[id]
			if p.has("ghost_profile"):
				var snaps=p.ghost_profile.snaps
				var chosen=snaps[0]
				for s in snaps:
					if s.round<=turn: chosen=s
				p.slots=legal_snapshot(chosen.board)
		for j in live.size():
			var p=players[live[(turn-1+j)%live.size()]]
			if not p.has("ghost_profile"): ai(p)
		pairs=[[0,live[0]]] if live.size()==1 else ROTATION[(turn-1)%3].duplicate(true)
		for pair in pairs:
			if players[pair[0]].hp<=0: pair.reverse()
	report_upgrades()
	offer_orders()
	save()
	refresh.emit()

func price(u):
	return C.roster[u.i].cost+2*(u.star-1)

func notice(s):
	msg=s
	msg_age=2.2
	refresh.emit()

func launch(auto=false):
	var p=players[0]
	if not count_field(p):
		if not auto:
			notice("Сначала выставьте машину из резерва")
			return
		for i in range(15,23):
			if p.slots[i] and count_field(p)<p.lv:
				p.slots[p.slots.find(null)]=p.slots[i]
				p.slots[i]=null
	if not choices.is_empty(): select_order(choices[0],true)
	save()
	if not course_active: profile.remember(p.slots,turn)
	mode="battle"
	panel=("local_leave_confirm" if panel=="local_leave_confirm" else "options") if menu_open else ""
	selected=-1
	opened=false
	view=0
	elapsed=0.0
	fields=[]
	strikes=[]
	strike_delays=[]
	for pair in pairs:
		var sim=Fight.new()
		sim.add_side(players[pair[0]].slots,0)
		sim.add_side(players[pair[1]].slots,1)
		if trial:
			for side in 2: Doctrine.apply(sim,side,orders[pair[side]])
		fields.append(sim)
		strikes.append(-1.0)
		strike_delays.append(0.0)
	refresh.emit()

func settle(pair,delta):
	for i in pair:
		var p=players[i]
		if p.hp<=0: continue
		var score_delta=delta if i==pair[0] else -delta
		p.hp=maxi(0,p.hp+mini(0,score_delta))
		p.streak=maxi(0,p.streak)+1 if score_delta>0 else (mini(0,p.streak)-1 if score_delta<0 else 0)
		var interest=mini(3,p.coins/8)
		var bonus=(1 if score_delta>0 else 0)+(1 if p.streak>0 and p.streak%3==0 else 0)+clampi(-p.streak/2,0,3)
		p.coins+=5+interest+bonus
		if i==0: report=[5+interest+bonus,interest,bonus,int(p.lv<8)]
		xp(p,1)

func finish():
	if mode!="battle": return
	for j in fields.size():
		settle(pairs[j],fields[j].result)
	result_wait=4.0
	view=0
	mode="result"
	finish_text="Победа" if fields[0].result>0 else ("Ничья" if fields[0].result==0 else "Поражение")
	var won=players.slice(1).all(func(p):return p.hp<=0)
	if won or players[0].hp<=0:
		mode="end"
		finish_text="Победа в операции" if won else "Штаб разрушен"
		if ranked and rival:
			profile.games+=1
			profile.wins+=int(won)
			profile.me.rating+=roundi(24*(float(won)-1.0/(1+pow(10,(rival.rating-profile.me.rating)/400.0))))
			profile.save()
		if not course_active and FileAccess.file_exists(SAVE): DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	last_damage=fields[0].result
	if course_active and turn==2:
		career.grant(0)
		career.save()
		profile.taught=true
		profile.save()
	career.record(fields[0].units,false,turn,last_damage,players[0].hp,won,operation+"/"+str(turn),int(Time.get_unix_time_from_system()),course_active)
	save()
	if mode=="end": menu_open=false
	panel=("local_leave_confirm" if panel=="local_leave_confirm" else "options") if menu_open else "result"
	page=0
	refresh.emit()

func play_fx(stream):
	if profile.sound:
		fx.stream=stream
		fx.play()

func tick(dt):
	if panel=="queue":
		poll_queue(Time.get_ticks_msec())
		return
	if not active or paused(): return
	if mode=="result" and not offline():
		result_wait-=dt
		if result_wait<=0:
			turn+=1
			var previous_panel=panel
			prepare()
			if menu_open: panel="local_leave_confirm" if previous_panel=="local_leave_confirm" else "options"
			refresh.emit()
			return
	if mode in ["prep","battle"]:
		for i in upgrade_time.size(): upgrade_time[i]=maxf(0,upgrade_time[i]-dt)
	if msg_age>0:
		msg_age-=dt
		if msg_age<=0:
			msg=""
			refresh.emit()
	if mode=="prep" and not tutorial and not course_active:
		var before=ceili(clock)
		clock=maxf(0,clock-dt)
		if ceili(clock)!=before: refresh.emit()
		if latest_save-ceili(clock)>=5: save()
		if clock<=0: launch(true)
	if mode!="battle": return
	for sim in fields: sim.age_fx(dt)
	elapsed+=dt
	while elapsed>=.1:
		elapsed-=.1
		for j in fields.size():
			var sim=fields[j]
			if sim.result!=null: continue
			sim.step()
			sim.capture()
			if j==view and (sim.shots.size() or sim.casts.any(func(e):return C.ABILITIES[e.id].kind=="attack")) and not fx.playing: play_fx(preload("res://assets/audio/cannon.wav"))
			if sim.result!=null:
				strike_delays[j]=SALVO_DELAY
				refresh.emit()
	for j in strikes.size():
		# Resolve the final projectiles/ability effect first, then turn toward HQ.
		if strike_delays[j]>0.0:
			strike_delays[j]=maxf(0.0,strike_delays[j]-dt)
			if strike_delays[j]==0.0:
				strikes[j]=SALVO_DURATION if fields[j].result else 0.0
				if j==view and strikes[j]>0: play_fx(preload("res://assets/audio/salvo.wav"))
				refresh.emit()
			continue
		if strikes[j]<=0: continue
		var old=strikes[j]
		strikes[j]=maxf(0,old-dt)
		if j==view and floori((SALVO_DURATION-old)/1.05)<floori((SALVO_DURATION-strikes[j])/1.05): play_fx(preload("res://assets/audio/salvo.wav"))
		if strikes[j]==0: refresh.emit()
	if strikes.all(func(v):return v==0): finish()

