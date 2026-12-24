extends SceneTree
# Explicit timestamps exercise the one-off cosmetic activation and expiry
# without changing the OS clock or waiting until January.
const Winter=preload("res://new_year.gd")
func _initialize():
	call_deferred("run")
func check(ok,message):
	if not ok:
		printerr("FAIL: "+message)
		quit(1)
	return ok
func run():
	if not check(Winter.START_UNIX==int(Time.get_unix_time_from_datetime_string("2026-12-22T21:00:00")), "MSK start boundary"):return
	if not check(Winter.END_UNIX==int(Time.get_unix_time_from_datetime_string("2027-01-10T21:00:00")), "MSK end boundary"):return
	if not check(not Winter.active_at(Winter.START_UNIX-1) and Winter.active_at(Winter.START_UNIX) and Winter.active_at(Winter.END_UNIX-1) and not Winter.active_at(Winter.END_UNIX),"exclusive start/end boundaries"):return
	if not check(not Winter.active_at(Winter.END_UNIX+365*86400),"not recurring in next year"):return
	var g=load("res://main.tscn").instantiate()
	root.add_child(g)
	g.net.configure("http://127.0.0.1:1")
	g.name_edit.text="Offline QA"
	g.act("nickname",0)
	g.act("welcome_skip",0)
	g.sync_holiday(Winter.START_UNIX-1)
	if not check(not g.holiday.enabled and not g.renderer.winter and not g.holiday_layer.visible and g.impact.stream.resource_path=="res://assets/audio/impact.wav","ordinary presentation before event"):return
	g.sync_holiday(Winter.START_UNIX)
	var w=g.holiday
	if not check(w.enabled and g.renderer.winter and g.holiday_layer.visible and w.hero!=null and w.terrain!=null and w.tree!=null and not w.has_method("draw_santa") and w.throw_sound!=null and w.impact_sound!=null,"seasonal assets loaded without Santa"):return
	if not check(g.art.hero.resource_path=="res://assets/art/hero.webp" and g.art.terrain.resource_path=="res://assets/art/terrain.webp","ordinary assets preserved"):return
	w.advance(.1)
	if not check(w.elapsed>0 and w.flakes.size()==92,"independent snowfall animation"):return
	g.profile.sound=true
	g.play_fx(preload("res://assets/audio/cannon.wav"))
	if not check(g.fx.stream.resource_path=="res://assets/audio/cannon.wav" and g.impact.stream==w.impact_sound,"winter cannon and seasonal impact"):return
	g.start()
	g.players[0].slots[0]={"i":0,"star":1}
	g.players[0].slots[1]={"i":1,"star":1}
	var board=g.players[0].slots.duplicate(true)
	var coins=g.players[0].coins
	g.redraw()
	await process_frame
	if not check(g.buttons.any(func(b):return b[1]=="slot" and b[2]==0),"normal field hit testing in event"):return
	g.launch(true)
	if not check(g.mode=="battle","normal battle launch in event"):return
	g.sync_holiday(Winter.END_UNIX-1)
	if not check(g.holiday.enabled and g.renderer.winter,"event remains active until midnight MSK"):return
	g.sync_holiday(Winter.END_UNIX)
	if not check(not g.holiday.enabled and not g.renderer.winter and not g.holiday_layer.visible and g.impact.stream.resource_path=="res://assets/audio/impact.wav","automatic ordinary appearance/sound restoration inside a battle"):return
	if not check(g.players[0].slots==board and g.players[0].coins==coins and g.mode=="battle","no combat or economy reset on expiry"):return
	g.play_fx(preload("res://assets/audio/cannon.wav"))
	if not check(g.fx.stream.resource_path=="res://assets/audio/cannon.wav","ordinary sound restored"):return
	print("PASS: fixed MSK dates, one-off event, all textures and sounds, snowfall, original assets, input, launch, automatic expiry in battle, preserved board/economy")
	g.fx.stop()
	g.impact.stop()
	w=null
	g.queue_free()
	g=null
	await process_frame
	await process_frame
	quit(0)
