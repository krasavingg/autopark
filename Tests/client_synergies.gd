extends SceneTree
# Inspect actual native buttons, including user mouse gestures; compare
# synergy counts to combat rules and preserve the scouting boundary.
const Syn=preload("res://synergy_ui.gd")
var g
func _initialize():
	call_deferred("run")
func check(ok,message):
	if not ok:
		printerr("FAIL: "+message)
		quit(1)
	return ok
func entry(entries,id):
	return entries.filter(func(e):return e.id==id)[0]
func button(key,arg=null):
	return g.buttons.any(func(b):return b[1]==key and (arg==null or b[2]==arg))
func click(pos,down):
	var e=InputEventMouseButton.new()
	e.position=g.to_global(pos)
	e.button_index=MOUSE_BUTTON_LEFT
	e.pressed=down
	g._unhandled_input(e)
func tap(pos):
	click(pos,true)
	click(pos,false)
func drag(src,dst):
	click(src,true)
	var e=InputEventMouseMotion.new()
	e.position=g.to_global(dst)
	g._unhandled_input(e)
	click(dst,false)
func run():
	var board=[]
	board.resize(23)
	board[0]={"i":0,"star":2}
	board[1]={"i":0,"star":1}
	board[15]={"i":1,"star":1}
	if not check(entry(Syn.entries(board),"ru").count==1 and entry(Syn.entries(board),"ru").value==0.0,"duplicate and reserve excluded"):return
	board[2]={"i":1,"star":1}
	var stats=Syn.entries(board)
	if not check(stats.size()==12 and entry(stats,"ru").count==2 and is_equal_approx(entry(stats,"ru").value,.16),"twelve categories, distinct models unlock school"):return
	g=load("res://main.tscn").instantiate()
	root.add_child(g)
	g.net.configure("http://127.0.0.1:1")
	g.name_edit.text="Offline QA"
	g.act("nickname",0)
	g.act("welcome_skip",0)
	g.start()
	g.players[0].lv=8
	g.players[0].slots=board.duplicate(true)
	g.shop=[0,3,4,12,16]
	g.redraw()
	await process_frame
	if not check(button("panel","syn") and button("panel","enemy_syn"),"both synergy rows accessible with shop open"):return
	if not check(not g.synergy_side(1).known,"round one enemy hidden"):return
	g.turn=2
	var foe=g.pairs[0][1]
	g.scouting[foe]=board.duplicate(true)
	g.players[foe].slots.fill(null)
	g.players[foe].slots[0]={"i":10,"star":1}
	g.redraw()
	await process_frame
	if not check(g.synergy_side(1).known and entry(g.synergy_side(1).entries,"ru").count==2 and entry(g.synergy_side(1).entries,"us").count==0,"enemy based on scouting rather than hidden current board"):return
	var enemy_button=g.buttons.filter(func(b):return b[1]=="panel" and b[2]=="enemy_syn")[0]
	tap(enemy_button[0].get_center())
	await process_frame
	if not check(g.panel=="enemy_syn" and button("panel","enemy") and button("panel","syn"),"enemy detail and composition accessible by tap"):return
	g.close()
	await process_frame
	tap(g.slot_rect(0).get_center())
	await process_frame
	if not check(g.panel=="card" and g.info==0 and g.star_rank==2 and button("card_sell") and button("card_move"),"tap shows owned tank with actual rank and both actions"):return
	var expected=g.price(g.players[0].slots[0])
	var before=g.players[0].coins
	g.act("card_sell",0)
	if not check(g.panel=="" and g.players[0].slots[0]==null and g.players[0].coins==before+expected,"sell owned field tank"):return
	await process_frame
	tap(g.slot_rect(15).get_center())
	await process_frame
	if not check(g.panel=="card" and button("card_move"),"reserve tank card"):return
	g.act("card_move",0)
	await process_frame
	tap(g.slot_rect(4).get_center())
	if not check(g.players[0].slots[15]==null and g.players[0].slots[4].i==1,"explicit tap-to-move"):return
	await process_frame
	drag(g.slot_rect(4).get_center(),g.slot_rect(15).get_center())
	if not check(g.panel=="" and g.players[0].slots[4]==null and g.players[0].slots[15].i==1,"drag still moves without card"):return
	await process_frame
	tap(g.slot_rect(15).get_center())
	await process_frame
	var old=g.players[0].coins
	g.players[0].slots[15]={"i":3,"star":1}
	g.act("card_sell",0)
	if not check(g.players[0].slots[15].i==3 and g.players[0].coins==old,"stale card cannot sell replacement"):return
	g.inspect("buy",0)
	await process_frame
	if not check(not button("card_sell") and not button("card_move"),"shop model read-only"):return
	g.close()
	g.act("panel","enemy")
	await process_frame
	g.inspect("inspect",0)
	await process_frame
	if not check(not button("card_sell") and not button("card_move"),"enemy model read-only"):return
	g.close()
	g.launch(true)
	if not check(entry(g.synergy_side(1).entries,"us").count==1,"battle uses current visible enemy"):return
	g.act("options",0)
	await process_frame
	if not check(button("local_leave"),"existing leave button preserved"):return
	print("PASS: twelve synergies, distinct models, reserve excluded, scouting privacy, both detail rows, owned tank tap, actual rank, sale, reserve, tap move, drag, stale sale guard, read-only models, battle and leave")
	g.queue_free()
	await process_frame
	quit(0)
