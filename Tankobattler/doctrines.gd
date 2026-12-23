extends RefCounted
# Optional offline rules. No changes to shop, pool, initiative or targeting.
const ITEMS=[
	["Укрепление","Прочность всех машин +2%"],
	["Калибровка","Урон всех машин +1%"],
	["Автоматика","Перезарядка на 2% быстрее"],
	["Бастион","Прочность брони +5%"],
	["Ударная группа","Урон основных танков +4%"],
	["Полевой госпиталь","Обычный ремонт +6%"],
	["Дальняя батарея","Урон САУ +5%"],
	["Дозор","Прочность разведки +5%"],
	["Авангард","Прочность первого ряда +3%"]]
const C=preload("res://catalog.gd")
static func apply(sim,side,ids):
	for u in sim.units:
		if u.side!=side: continue
		var role=C.roster[u.i].role
		var hp=2*int(0 in ids)+5*int(3 in ids and role=="heavy")+5*int(7 in ids and role=="recon")+3*int(8 in ids and u.p.y==(3 if side==0 else 2))
		var hit=int(1 in ids)+4*int(4 in ids and role=="main")+5*int(6 in ids and role=="artillery")
		u.maxhp*=1+.01*mini(hp,7)
		u.hp=u.maxhp
		u.dmg*=1+.01*hit
		if 2 in ids: u.reload/=1.02
		if 5 in ids: u.heal*=1.06
