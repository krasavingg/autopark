extends SceneTree
func _initialize(): call_deferred("run")
func run():
	var c=load("res://career.gd").new()
	c.model(5).rounds=20
	c.select_goal(5,1)
	var outgoing=c.sync_payload()
	assert(JSON.parse_string(JSON.stringify(outgoing)).models["5"].rounds==20)
	var state={"revision":3,"data":{"xp":90,"models":{"5":{"rounds":21,"legend":true,"paint":2}},"pins":[],"active_legend_goal":[11,0]},"ranked":{"rank_wins":3,"rank_lv6":5},"earned":[5]}
	c.merge_server(state,"owner",true)
	assert(c.model(5).rounds==21 and c.legend_equipped(5))
	assert(c.legend_count(5,1)==3 and c.active_goal()==[11,0])
	assert(c.d.server_revision==3 and c.d.server_owner=="owner")
	c.select_goal(17,0)
	c.merge_server(state,"owner",false)
	assert(c.active_goal()==[17,0])
	var disk=load("res://career.gd").new()
	assert(disk.legend_equipped(5) and disk.d.server_revision==3 and disk.active_goal()==[17,0])
	print("PASS: cloud career serialization, merge, choices and persistence")
	quit()
