extends SceneTree
# Started by ranked_recovery.cjs with an isolated profile and local server.
var phases=[]
func _initialize():
	call_deferred("run")

func run():
	var home=OS.get_environment("XDG_DATA_HOME")
	if home.is_empty() or not OS.get_user_data_dir().begins_with(home+"/") or not OS.get_environment("TANK_API_URL").begins_with("http://127.0.0.1:"):
		printerr("Run via node Tests/ranked_recovery.cjs with an isolated profile")
		quit(1)
		return
	var g=load("res://main.tscn").instantiate()
	root.add_child(g)
	g.panel="rank"
	g.net.match_changed.connect(func(s): phases.append([s.phase,int(s.round)]))
	g.net.connect_session("test")
	var end=Time.get_ticks_msec()+16000
	while Time.get_ticks_msec()<end:
		await process_frame
		if not phases.is_empty() and not g.online_active: break
	var ok=phases==[["battle",1],["result",1],["prep",2]] and not g.online_active and g.mode=="menu" and g.panel=="rank" and not g.online_status.is_empty() and g.net.match_state.is_empty()
	if ok: print("PASS: lost result, silent connection, reconnect, missing match")
	else: printerr("FAIL: ",phases," mode=",g.mode," panel=",g.panel," status=",g.online_status)
	g.net.disconnect_session()
	g.queue_free()
	await process_frame
	quit(0 if ok else 1)
