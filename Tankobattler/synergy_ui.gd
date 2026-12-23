extends RefCounted
## Pure presentation helpers: never count reserve slots or duplicate models.
const C=preload("res://catalog.gd")
const Fight=preload("res://battle.gd")
const GROUPS=[["nation",C.NATIONS],["role",C.ROLES],["spirit",C.SPIRITS]]

static func entries(board):
	var team=board.slice(0,15)
	var out=[]
	for group in GROUPS:
		for key in group[1]:
			var data=group[1][key]
			var unique={}
			for unit in team:
				if unit and C.roster[unit.i][group[0]]==key: unique[unit.i]=true
			var count=unique.size()
			var level=0
			for threshold in data.threshold:
				if count>=threshold: level+=1
			out.append({"id":key,"data":data,"count":count,"level":level,"value":Fight.bonus(team,group[0],key,data)})
	return out

const Visuals=preload("res://visual_theme.gd")

static func draw_symbol(canvas,key,x,y,size,color,brightness=1.0):
	Visuals.icon(canvas,key,x,y,size,color,brightness)
