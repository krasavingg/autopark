extends SceneTree
func _initialize():call_deferred("run")
func run():
	var g=load("res://main.tscn").instantiate()
	root.add_child(g)
	g.profile.sound=false
	g.net.configure("http://127.0.0.1:1")
	g.name_edit.text="Кадет"
	g.act("nickname",0)
	g.act("welcome_skip",0)
	await process_frame
	var u=g.updates
	u.enabled=true
	u.next_check=Time.get_ticks_msec()+60000
	u.channel="rustore"
	u.version_code=29
	u.set_policy({"rustore":{"latest":30,"minimum":0,"version":"0.6.3","notes":"Правки"},"google_play":{"latest":0,"minimum":0,"version":"","notes":""}})
	assert(u.offers().size()==1 and u.offers()[0].channel=="rustore" and not u.required())
	assert(u.should_prompt())
	var destination="https://api.tankobattler.ru/downloads/tankobattler-30.apk"
	var payload={"channels":u.policy,"links":{"rustore":destination,"google_play":"javascript:bad"}}
	u._completed(HTTPRequest.RESULT_SUCCESS,200,PackedStringArray(),JSON.stringify(payload).to_utf8_buffer())
	assert(u.link_for("rustore")==destination and u.destination("rustore")=="api.tankobattler.ru")
	assert(u.link_for("google_play")==u.LINKS.google_play and u.link_for("other")=="")
	for bad in ["http://example.org","https://login@host.com","file:///x","https://localhost","https://127.0.0.1","https://a.com:123","https://a.com/ x"]:
		assert(not u._valid_link(bad))
	u.set_policy(u.policy)
	assert(u.link_for("rustore")==u.LINKS.rustore and u.destination("rustore")=="RuStore")
	u.set_policy(u.policy,{"rustore":destination})
	g.panel=""
	await process_frame
	await process_frame
	assert(g.panel=="app_update")
	assert(g.buttons.any(func(b):return b[1]=="update_open" and b[2]=="rustore"))
	g.close()
	assert(g.panel=="" and not u.should_prompt())
	await process_frame
	await process_frame
	assert(g.buttons.any(func(b):return b[1]=="update_show"))
	g.act("update_show",0)
	assert(g.panel=="app_update")
	g.close()
	u.channel="google_play"
	assert(u.offers().is_empty() and not u.required())
	u.channel="unknown"
	assert(u.offers().size()==1 and not u.required())
	u.set_policy({"rustore":{"latest":31,"minimum":31,"version":"0.6.4","notes":""},"google_play":{"latest":30,"minimum":30,"version":"0.6.3","notes":""}})
	assert(u.required() and u.offers().size()==2)
	g.online_join()
	assert(g.panel=="app_update")
	g.close()
	g.start()
	assert(g.mode=="prep" and not g.online_active)
	u.channel="google_play"
	u.version_code=30
	assert(u.offers().is_empty() and not u.required())
	g.queue_free()
	await process_frame
	print("PASS: independent stores, daily dismissal, mandatory ranked-only update, offline available")
	quit()
