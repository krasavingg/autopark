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
	["Гвардия","Достичь 30 уровня мастерства"],["Коллекционер","Сыграть всеми 18 моделями"],
	["Полярный фронт","Получить все награды зимы"],["Ветеран","Провести 100 раундов"]]
# Permanent contracts use the existing per-model counters, including prior progress.
const LEGENDS={
	5:[["rounds","Провести раунды",20],["kills","Уничтожить машины",12],["wins","Выиграть раунды",8]],
	11:[["rounds","Провести раунды",20],["wins","Выиграть раунды",10],["damage","Нанести урон",4000]],
	17:[["rounds","Провести раунды",20],["kills","Уничтожить машины",10],["damage","Нанести урон",5000]]
}
func legend_unlocked(i):
	if not LEGENDS.has(i): return false
	var m=model(i)
	for goal in LEGENDS[i]:
		if m.get(goal[0],0)<goal[2]: return false
	return true

func legend_equipped(i):
	return LEGENDS.has(i) and model(i).get("legend",false) and legend_unlocked(i)

const PAINT=["Заводской","Учебный","Ветеран","Полярный","Элитный"]
const COLORS=[Color.WHITE,Color("bbc991"),Color("e7b582"),Color("98dafa"),Color("ffde87")]
var d={"xp":0,"rounds":0,"medals":[],"pins":[],"models":{},"daily":[],"weekly":[],"day":-1,"week":-1,
	"winter":0,"rewards":0,"tips":true,"voice":true,"shown":[],"build":-1,"receipts":[],"favorite":0}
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
func save():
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
	if d.models.values().filter(func(m):return m.rounds>0).size()==18: grant(9)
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
