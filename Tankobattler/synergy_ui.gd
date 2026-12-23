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

static func stroke(canvas,points,color,width=1.8):
	var packed=PackedVector2Array()
	for point in points: packed.append(Vector2(point[0],point[1]))
	canvas.draw_polyline(packed,color,width,true)

static func shape(canvas,points,color):
	var packed=PackedVector2Array()
	for point in points: packed.append(Vector2(point[0],point[1]))
	canvas.draw_colored_polygon(packed,color)

static func star(canvas,center,r,color):
	var points=PackedVector2Array()
	for i in 10: points.append(center+Vector2.UP.rotated(i*PI/5)*r*(1.0 if i%2==0 else .44))
	canvas.draw_colored_polygon(points,color)

static func flag_color(html,brightness):
	var color=Color(html)
	return Color(color.r*brightness,color.g*brightness,color.b*brightness)

# Original compact vector marks, drawn directly in Godot so they stay sharp
# on different screen densities. No imported assets or font emoji required.
static func draw_symbol(canvas,key,x,y,size,color,brightness=1.0):
	canvas.draw_set_transform(Vector2(x,y),0,Vector2.ONE*size/24.0)
	match key:
		"ru":
			for i in 3:
				canvas.draw_rect(Rect2(2,5+i*4.67,20,4.67),flag_color(["e9eff4","327bd7","e25251"][i],brightness))
			canvas.draw_rect(Rect2(2,5,20,14),color,false,1)
		"us":
			canvas.draw_rect(Rect2(2,5,20,14),flag_color("e9eff4",brightness))
			for i in 4: canvas.draw_rect(Rect2(2,5+i*4,20,2),flag_color("d74950",brightness))
			canvas.draw_rect(Rect2(2,5,9,8),flag_color("365693",brightness))
			for p in [Vector2(4,7),Vector2(8,7),Vector2(6,10),Vector2(4,12),Vector2(8,12)]: canvas.draw_circle(p,.65,flag_color("f4f7f9",brightness))
			canvas.draw_rect(Rect2(2,5,20,14),color,false,1)
		"cn":
			canvas.draw_rect(Rect2(2,5,20,14),flag_color("d64a41",brightness))
			star(canvas,Vector2(7,10),3.7,flag_color("ffda63",brightness))
			for p in [Vector2(12,7),Vector2(14,9),Vector2(14,12),Vector2(12,14)]: canvas.draw_circle(p,.7,flag_color("ffda63",brightness))
			canvas.draw_rect(Rect2(2,5,20,14),color,false,1)
		"heavy":
			stroke(canvas,[[12,2],[3,5],[3,11],[5,16],[12,22],[19,16],[21,11],[21,5],[12,2]],color,2)
			stroke(canvas,[[7,11],[12,15],[17,11]],color,2)
		"main":
			canvas.draw_arc(Vector2(12,12),7,0,TAU,32,color,2,true)
			for l in [[[12,1],[12,7]],[[12,17],[12,23]],[[1,12],[7,12]],[[17,12],[23,12]]]: stroke(canvas,l,color,2)
			canvas.draw_circle(Vector2(12,12),1.6,color)
		"recon":
			# Binoculars.
			stroke(canvas,[[3,11],[5,4],[9,4],[10,11]],color,2)
			stroke(canvas,[[14,11],[15,4],[19,4],[21,11]],color,2)
			canvas.draw_arc(Vector2(6,14),4.4,0,TAU,24,color,2,true)
			canvas.draw_arc(Vector2(18,14),4.4,0,TAU,24,color,2,true)
			stroke(canvas,[[10,11],[14,11]],color,2)
		"support":
			# Wrench and a small cross.
			stroke(canvas,[[14,3],[11,4],[10,8],[12,11],[5,18],[5,21],[8,21],[15,14],[18,14],[21,11],[21,8],[17,12],[14,9],[17,6],[17,3]],color,1.9)
		"artillery":
			# Elevated cannon on a low mount with a small shell leaving its bore.
			stroke(canvas,[[2,19],[4,16],[11,16],[15,19],[15,21],[2,21],[2,19]],color,1.8)
			stroke(canvas,[[7,16],[17,6],[20,9],[13,16]],color,2.2)
			canvas.draw_circle(Vector2(21,3),1.6,color)
		"spirit":
			shape(canvas,[[13,1],[4,14],[11,14],[9,23],[21,9],[14,9],[16,1]],color)
	canvas.draw_set_transform(Vector2.ZERO)
