extends RefCounted
const C=preload("res://catalog.gd")
const Winter=preload("res://new_year.gd")
const FILE="user://career_v1.dat"
const RANKS=["Рядовой","Ефрейтор","Сержант","Старшина","Лейтенант","Капитан","Майор","Подполковник","Полковник","Генерал-майор","Генерал-полковник","Маршал"]
const GOALS=[
	["Боевой выход","Раунды",5,15],["Точный огонь","Уничтожения",5,15],["Натиск","Победы в раундах",3,20],
	["На передовой","Раунды",40,60],["Стальной вал","Урон",50000,80],["Победный марш","Победы в раундах",20,80]]
const MEDALS=[
	["Курсант","Завершить пять учебных задач"],["Первый бой","Пройти боевой раунд"],
	["Снайпер","Уничтожить три машины одной за бой"],["Последний рубеж","Выиграть партию с 1 HP штаба"],
	["Инженер","Восстановить 500 HP за раунд"],["Без потерь","Победить без потерь взводом от 4 машин"],
	["Стальной кулак","Вывести три машины III ранга"],["Несокрушимый","Победить с целым штабом"],
	["Гвардия","Достичь 30 уровня мастерства"],["Коллекционер","Сыграть всеми 36 моделями"],
	["Полярный фронт","Получить все награды зимы"],["Ветеран","Провести 100 раундов"]]
# Existing contracts are retained for migration of already earned skins.
const LEGACY_LEGENDS={
	5:[["rounds","Провести раунды",20],["kills","Уничтожить машины",12],["wins","Выиграть раунды",8]],
	11:[["rounds","Провести раунды",20],["wins","Выиграть раунды",10],["damage","Нанести урон",4000]],
	17:[["rounds","Провести раунды",20],["kills","Уничтожить машины",10],["damage","Нанести урон",5000]]
}
const LEGENDS={
	5:[["rounds","Раунды с Т-90",20],["rank_wins","Победы в рейтинге",3],["rank_lv6","Дойти до ур. 6 в рейтинге",5]],
	11:[["wins","Победы раундов с Abrams",10],["rank_top2","Топ-2 в рейтинге",5],["rank_star3","Машина III ранга в рейтинге",3]],
	17:[["damage","Урон на Type 99",5000],["rank_lv7","Дойти до ур. 7 в рейтинге",3],["rank_streak3","Серия 3 побед в рейтинге",3]]
}
func migrate_legends():
	if d.get("legend_contract_version",0)>=2: return
	for i in LEGACY_LEGENDS:
		if not d.models.has(i): continue
		var m=d.models[i]
		var earned=true
		for goal in LEGACY_LEGENDS[i]:
			if m.get(goal[0],0)<goal[2]: earned=false
		if earned or m.get("legend",false): d.legend_grandfathered.append(i)
	d.legend_contract_version=2
	save()

func legend_count(i,j):
	if not LEGENDS.has(i) or j<0 or j>=LEGENDS[i].size(): return 0
	var goal=LEGENDS[i][j]
	if i in d.legend_grandfathered: return int(goal[2])
	var key=goal[0]
	var value=d.ranked_goals.get(key,0) if key.begins_with("rank_") else model(i).get(key,0)
	return clampi(int(value),0,int(goal[2]))

func legend_unlocked(i):
	if not LEGENDS.has(i): return false
	for j in LEGENDS[i].size():
		if legend_count(i,j)<LEGENDS[i][j][2]: return false
	return true

func active_goal():
	var a=d.active_legend_goal
	if a is Array and a.size()==2 and LEGENDS.has(a[0]) and int(a[1])>=0 and int(a[1])<LEGENDS[a[0]].size():
		return [int(a[0]),int(a[1])]
	return []

# Track the next unfinished contract, but never start tracking on behalf
# of a player who deliberately has no active goal.
func advance_goal()->bool:
	var a=active_goal()
	if a.is_empty() or legend_count(a[0],a[1])<LEGENDS[a[0]][a[1]][2]: return false
	var order=LEGENDS.keys()
	var start=order.find(a[0])
	for offset in order.size():
		var i=order[(start+offset)%order.size()]
		for j in LEGENDS[i].size():
			if legend_count(i,j)<LEGENDS[i][j][2]:
				d.active_legend_goal=[i,j]
				return true
	d.active_legend_goal=[]
	return true

func select_goal(i,j):
	if not LEGENDS.has(i) or j<0 or j>=LEGENDS[i].size() or legend_count(i,j)>=LEGENDS[i][j][2]: return false
	d.active_legend_goal=[] if active_goal()==[i,j] else [i,j]
	save()
	return true

func first_open_legend():
	for i in LEGENDS:
		if not legend_unlocked(i): return i
	return 5

# Only server-confirmed ranked snapshots call this. Each criterion counts
# at most once per match, even on repeated snapshots or reconnect.
func record_ranked_match(id:String,lv:int,streak:int,has_star3:bool,place:int,participated:bool):
	if id.is_empty(): return
	var goals=[]
	if participated:
		if lv>=6: goals.append("rank_lv6")
		if lv>=7: goals.append("rank_lv7")
		if streak>=3: goals.append("rank_streak3")
		if has_star3: goals.append("rank_star3")
	if place==1: goals.append("rank_wins")
	if place in [1,2]: goals.append("rank_top2")
	var changed=false
	for key in goals:
		var seen=d.ranked_goal_receipts.get(key,[])
		if id in seen: continue
		seen.append(id)
		if seen.size()>512: seen.pop_front()
		d.ranked_goal_receipts[key]=seen
		d.ranked_goals[key]=int(d.ranked_goals.get(key,0))+1
		changed=true
	if changed: save()

func legend_equipped(i):
	return LEGENDS.has(i) and model(i).get("legend",false) and legend_unlocked(i)

const PAINT=["Заводской","Учебный","Ветеран","Полярный","Элитный"]
const COLORS=[Color.WHITE,Color("bbc991"),Color("e7b582"),Color("98dafa"),Color("ffde87")]
var d={"xp":0,"rounds":0,"medals":[],"pins":[],"models":{},"daily":[],"weekly":[],"day":-1,"week":-1,
	"winter":0,"rewards":0,"tips":true,"voice":true,"shown":[],"build":-1,"receipts":[],"favorite":0,
	"legend_contract_version":0,"legend_grandfathered":[],"active_legend_goal":[],"ranked_goals":{},"ranked_goal_receipts":{},"server_owner":"","server_revision":0}
var rows=[]
var notes=[]
var best=""
var number=0
func _init():
	for path in [FILE,FILE+".bak"]:
		if FileAccess.file_exists(path):
			var data=FileAccess.open(path,FileAccess.READ).get_var()
			if data is Dictionary:
				d.merge(data,true)
				break
	reset_periods()
	migrate_legends()
	if advance_goal(): save()
func save():
	advance_goal()
	var f=FileAccess.open(FILE+".new",FileAccess.WRITE)
	if not f: return
	f.store_var(d)
	f.flush()
	if f.get_error()!=OK: return
	f.close()
	var dir=DirAccess.open("user://")
	if FileAccess.file_exists(FILE): dir.rename(FILE,FILE+".bak")
	dir.rename(FILE+".new",FILE)
func reset_periods(now=int(Time.get_unix_time_from_system())):
	var day=int((now+10800)/86400)
	var week=int((day+3)/7)
	if day>d.day:
		d.day=day
		d.daily=[0,0,0]
	if week>d.week:
		d.week=week
		d.weekly=[0,0,0]
func rank_name():
	var lv=mini(100,1+d.xp/100)
	var rank=0
	for mark in [5,10,15,20,30,40,50,60,75,90,100]:
		if lv>=mark: rank+=1
	return "%s  ·  Ур. %d"%[RANKS[rank],lv]
func model(i):
	if not d.models.has(i):
		d.models[i]={"xp":0,"rounds":0,"kills":0,"damage":0,"wins":0,"repair":0,"paint":0,"max_star":0}
	return d.models[i]
func level(i):
	return mini(30,1+model(i).xp/50)
func paints(i):
	var a=[0]
	if 0 in d.medals: a.append(1)
	if level(i)>=10: a.append(2)
	if d.rewards>=3: a.append(3)
	if level(i)>=30: a.append(4)
	return a
func grant(idx):
	if idx not in d.medals:
		d.medals.append(idx)
		if d.pins.size()<3: d.pins.append(idx)
func clear_report():
	rows=[]
	best=""
	notes=[]
	number=0
func record(units,flip,round_no,delta,hq,won,receipt,now=int(Time.get_unix_time_from_system()),practice=false):
	if receipt in d.receipts: return
	clear_report()
	number=round_no
	var parents={}
	for u in units:
		var row={}
		for key in ["i","side","star","dealt","taken","blocked","repaired","kills","fired","death","hp"]:
			row[key]=u[key]
		for key in ["i","side","star","kills","fired"]: row[key]=int(row[key])
		if flip: row.side=1-row.side
		if u.aux:
			var parent=parents.get(int(u.get("parent",u.get("parent_uid",-1))))
			if parent:
				for key in ["repaired","dealt","kills","fired"]: parent[key]+=row[key]
			continue
		parents[int(u.uid)]=row
		rows.append(row)
	if practice:
		var ranked=standings_for(0)
		if ranked.size(): best=C.roster[ranked[0].i].name
		return
	var own=rows.filter(func(r):return r.side==0)
	if own.is_empty(): return
	d.receipts.append(receipt)
	if d.receipts.size()>512: d.receipts.pop_front()
	reset_periods(now)
	var score=-1.0
	var damage=0
	var kills=0
	var repaired=0
	var enemy=0.0
	var artillery=0.0
	var silent=0
	var used={}
	for r in rows:
		if r.side==1:
			enemy+=r.dealt
			if C.roster[r.i].role=="artillery": artillery+=r.dealt
			continue
		var weight=contribution(r)
		if weight>score:
			score=weight
			best=C.roster[r.i].name
		if r.fired==0 and r.dealt==0 and r.repaired==0 and r.death>=0: silent+=1
		if C.roster[r.i].role=="support" and r.death>=0 and r.death<6:
			notes.append("%s уничтожена на %.1f с"%[C.roster[r.i].name,r.death])
		damage+=roundi(r.dealt)
		kills+=r.kills
		repaired+=roundi(r.repaired)
		if r.kills>=3: grant(2)
		var m=model(r.i)
		m.kills+=r.kills
		m.damage+=roundi(r.dealt)
		m.repair+=roundi(r.repaired)
		m.max_star=maxi(m.max_star,r.star)
		if not used.has(r.i):
			m.rounds+=1
			m.wins+=int(delta>0)
			m.xp+=1+int(delta>0)+mini(3,int(weight/250))
			used[r.i]=true
			if level(r.i)>=30: grant(8)
	if artillery>0: notes.push_front("Доля артиллерии в уроне врага — %d%%"%roundi(100*artillery/enemy))
	if silent: notes.push_front("Потеряно до первого выстрела или ремонта — %d"%silent)
	if notes.is_empty(): notes.append("Нанесено %d урона  ·  Получено от врага %d  ·  Ремонт %d"%[damage,roundi(enemy),repaired])
	d.rounds+=1
	grant(1)
	if won and hq==1: grant(3)
	if repaired>=500: grant(4)
	if delta>0 and own.size()>=4 and own.all(func(r):return r.hp>0): grant(5)
	if own.filter(func(r):return r.star==3).size()>=3: grant(6)
	if won and hq==50: grant(7)
	if d.models.values().filter(func(m):return m.rounds>0).size()>=C.roster.size(): grant(9)
	if d.rounds>=100: grant(11)
	var gain=3+2*int(delta>0)
	var add=[1,kills,int(delta>0),1,damage,int(delta>0)]
	for j in 6:
		var list=d.daily if j<3 else d.weekly
		var cap=GOALS[j][2]
		if list[j%3]>=cap: continue
		list[j%3]=mini(cap,list[j%3]+add[j])
		if list[j%3]==cap: gain+=GOALS[j][3]
	d.xp+=gain
	if Winter.active_at(now):
		d.winter+=gain
		var previous=d.rewards
		d.rewards=mini(5,d.winter/100)
		for step in range(previous,d.rewards): d.xp+=[50,100,0,200,0][step]
		if d.rewards==5: grant(10)
	save()

func contribution(r):
	return r.dealt+r.repaired+.4*(r.taken+r.blocked)+60*r.kills

func standings_for(side,metric=""):
	var ordered=rows.filter(func(r):return r.side==side)
	ordered.sort_custom(func(a,b):
		var diff=contribution(a)-contribution(b) if metric=="" else a[metric]-b[metric]
		return diff>0 if diff!=0 else rows.find(a)<rows.find(b))
	return ordered



# Only progression and cosmetic preferences travel to the server. Local
# receipt history, device settings and account tokens never leave the device.
func sync_payload():
	var out={}
	for key in ["xp","rounds","medals","pins","models","daily","weekly","day","week","winter","rewards","shown","build","favorite","active_legend_goal","legend_grandfathered","ranked_goals"]:
		out[key]=d[key]
	return out.duplicate(true)

func merge_server(state:Dictionary,owner:String,accept_preferences:bool):
	var before=d.duplicate(true)
	var data=state.get("data",{})
	if not data is Dictionary or not state.get("ranked",{}) is Dictionary: return
	for k in ["xp","rounds","winter","rewards"]:
		d[k]=maxi(int(d[k]),int(data.get(k,0)))
	for k in ["medals","shown"]:
		for n in data.get(k,[]):
			if int(n) not in d[k]: d[k].append(int(n))
	for pair in [["day","daily"],["week","weekly"]]:
		var stamp=int(data.get(pair[0],-1))
		var values=data.get(pair[1],[])
		if stamp>=d[pair[0]] and values is Array and values.size()==3:
			d[pair[1]]=values.map(func(n):return int(n)) if stamp>d[pair[0]] else [maxi(d[pair[1]][0],int(values[0])),maxi(d[pair[1]][1],int(values[1])),maxi(d[pair[1]][2],int(values[2]))]
			d[pair[0]]=stamp
	var remote_models=data.get("models",{})
	for i in C.roster.size():
		var r=remote_models.get(str(i),{})
		if not r is Dictionary: continue
		var m=model(i)
		for k in ["xp","rounds","kills","damage","wins","repair","max_star"]: m[k]=maxi(int(m.get(k,0)),int(r.get(k,0)))
		if accept_preferences:
			m.paint=clampi(int(r.get("paint",m.paint)),0,4)
			m.legend=bool(r.get("legend",m.get("legend",false)))
	d.ranked_goals={}
	for k in state.get("ranked",{}): d.ranked_goals[k]=int(state.ranked[k])
	d.legend_grandfathered=state.get("earned",[]).map(func(n):return int(n))
	if accept_preferences:
		for k in ["favorite","build"]: d[k]=int(data.get(k,d[k]))
		if data.get("pins") is Array: d.pins=data.pins.map(func(n):return int(n))
		if data.get("active_legend_goal") is Array: d.active_legend_goal=data.active_legend_goal.map(func(n):return int(n))
	d.server_revision=int(state.get("revision",0))
	d.server_owner=owner
	advance_goal()
	if d!=before: save()
