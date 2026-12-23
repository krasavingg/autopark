extends RefCounted
## High-resolution texture library. Atlas regions are immutable and shared.
const ATLAS=preload("res://assets/redesign/icons.webp")
const VEHICLES=preload("res://assets/redesign/vehicles.webp")
const COMBAT=preload("res://assets/redesign/combat.webp")
const TERRAIN=preload("res://assets/redesign/terrain.webp")
const ICONS=["insignia","coin","sound","music","menu","help","level","timer","shield","cross","refresh","lock","down","close","school","book","friends","trophy","link","arrow","box","freeze","star","pause","ru","us","cn","heavy","main","recon","support","artillery","spirit","headphones","settings","check"]
const FLAGS=["ru","us","cn"]
static func icon(canvas,key,x,y,size,color=Color.WHITE,brightness=1.0):
	var i=ICONS.find(key)
	if i<0: return
	var shade=Color.WHITE if key in FLAGS or key in ["star","coin","trophy"] else Color.WHITE.lerp(color,.48)
	if color.get_luminance()<.21 and not key in FLAGS: shade=color
	# Silver textures keep their bevels/engraving while inheriting button color.
	shade=Color(shade.r*brightness,shade.g*brightness,shade.b*brightness,shade.a)
	canvas.draw_texture_rect_region(ATLAS,Rect2(x,y,size,size),Rect2((i%6)*128,(i/6)*128,128,128),shade)
static func vehicle_region(i:int)->Rect2:
	return Rect2((i%6)*256,(i/6)*256,256,256)
static func effect(canvas,index:int,center:Vector2,size:float,alpha:float=1.0,angle:float=0.0,color=Color.WHITE):
	if alpha<=.001 or size<=0: return
	canvas.draw_set_transform(center,angle)
	canvas.draw_texture_rect_region(COMBAT,Rect2(-size*.5,-size*.5,size,size),Rect2(index%2*384,index/2*384,384,384),Color(color,clampf(alpha,0.0,1.0)))
	canvas.draw_set_transform(Vector2.ZERO)
static func cover(texture:Texture2D,area:Rect2,anchor=.5)->Rect2:
	var s=texture.get_size()
	var factor=maxf(area.size.x/s.x,area.size.y/s.y)
	var crop=area.size/factor
	return Rect2((s-crop)*Vector2(.5,anchor),crop)
