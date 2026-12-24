extends SceneTree
# Run with a fresh memory server and isolated XDG_DATA_HOME.
var g
func _initialize():
	call_deferred("run")
func wait_until(condition:Callable,timeout_ms:int=12000):
	var end=Time.get_ticks_msec()+timeout_ms
	while Time.get_ticks_msec()<end:
		if condition.call(): return true
		await process_frame
	return false
func check(condition:bool,message:String):
	if not condition:
		printerr("FAIL: "+message)
		quit(1)
	return condition
func has_button(key,value):
	return g.buttons.any(func(b):return b[1]==key and b[2]==value)
func run():
	g=load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	g.name_edit.text="Leaderboard QA"
	g.act("nickname",0)
	g.act("welcome_skip",0)
	if not check(await wait_until(func():return not g.net.token.is_empty()),"registered without entering ranked mode"):return
	await process_frame
	if not check(has_button("panel","leaderboard"),"main menu button"):return
	g.act("panel","leaderboard")
	if not check(await wait_until(func():return not g.net.leaderboard_loading),"public request completed"):return
	if not check(not g.net.leaderboard_error and g.net.leaderboard.size()==1 and int(g.net.leaderboard[0].games)==0 and int(g.net.leaderboard[0].rating)==1000,"registered player appears before first match"):return
	g.close()
	g.act("panel","rank")
	if not check(await wait_until(func():return g.net.is_authorized()),"guest login"):return
	g.act("panel","leaderboard")
	if not check(await wait_until(func():return not g.net.leaderboard_loading and not g.net.own_rank_loading),"authenticated requests completed"):return
	if not check(g.net.own_rank.has("place") and int(g.net.own_rank.place)==1,"new player has a place"):return
	# A one-entry list uses a compact dialog and a full-width table.
	var sample={"id":"solo","name":"Очень длинное имя командира для проверки отображения","rating":997,"games":1,"wins":0}
	g.net._leaderboard_result(HTTPRequest.RESULT_SUCCESS,200,[],JSON.stringify([sample]).to_utf8_buffer())
	await process_frame
	var solo=g.leaderboard_layout(1)
	if not check(solo.rows==1 and solo.pages==1 and solo.height<400 and not has_button("page",1),"compact single-row layout"):return
	if not check(g.leaderboard_nick(sample.name,300,true).ends_with("…"),"long names truncate at readable size"):return
	g.net.leaderboard.clear()
	# Simulate a populated response after the real HTTP smoke test.
	var rows=[]
	for i in 55:
		rows.append({"id":"qa%d"%i,"name":"Commander %d"%i,"rating":2000-i,"games":1,"wins":1})
	g.net._leaderboard_result(HTTPRequest.RESULT_SUCCESS,200,[],JSON.stringify(rows).to_utf8_buffer())
	g.net._rank_result(HTTPRequest.RESULT_SUCCESS,200,[],JSON.stringify({"id":"qa54","name":"Commander 54","rating":1946,"games":1,"wins":1,"place":55}).to_utf8_buffer())
	await process_frame
	if not check(g.net.leaderboard.size()==50 and g.net.own_rank.place==55,"top cap and position outside top 50"):return
	for p in range(1,10):
		if not check(has_button("page",p),"next page "+str(p)):return
		g.act("page",p)
		await process_frame
	if not check(g.page==9 and not has_button("page",10),"last page"):return
	g.act("page",3)
	await process_frame
	if not check(g.page==3,"previous page"):return
	g.act("leaderboard_refresh",0)
	if not check(g.page==0 and await wait_until(func():return not g.net.leaderboard_loading),"refresh resets pagination"):return
	g.net._leaderboard_result(HTTPRequest.RESULT_CANT_CONNECT,0,[],[])
	await process_frame
	if not check(g.net.leaderboard_error and has_button("leaderboard_refresh",0),"network error and retry"):return
	g.close()
	if not check(g.panel=="" and g.mode=="menu","back to menu"):return
	print("PASS: public leaderboard, authenticated rank, 50-entry cap, ten pages, refresh, network error and menu return")
	g.net.disconnect_session()
	g.queue_free()
	await process_frame
	quit(0)
