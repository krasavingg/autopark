extends SceneTree
# Run with an isolated XDG_DATA_HOME.
func _initialize(): call_deferred("run")
func run():
	var C=load("res://career.gd")
	var c=C.new()
	assert(c.active_goal().is_empty())
	assert(c.select_goal(5,1))
	assert(c.active_goal()==[5,1])
	assert(c.select_goal(11,2))
	assert(c.active_goal()==[11,2])
	assert(not c.select_goal(1,0) and not c.select_goal(5,3))
	for n in 3:
		c.record_ranked_match("match"+str(n),7,3,true,1,true)
		c.record_ranked_match("match"+str(n),7,3,true,1,true)
	assert(c.legend_count(5,1)==3 and c.legend_count(5,2)==3)
	assert(c.legend_count(11,1)==3 and c.legend_count(11,2)==3)
	assert(c.active_goal()==[11,0])
	assert(c.legend_count(17,1)==3 and c.legend_count(17,2)==3)
	assert(not c.select_goal(5,1))
	c.record_ranked_match("absent",8,5,true,0,false)
	assert(c.legend_count(5,2)==3)
	c.record_ranked_match("match3",6,1,false,2,true)
	c.record_ranked_match("match4",6,1,false,2,true)
	assert(c.legend_count(5,2)==5 and c.legend_count(11,1)==5)
	assert(not c.legend_unlocked(5))
	c.model(5).rounds=20
	assert(c.legend_unlocked(5))
	c.save()
	var loaded=C.new()
	assert(loaded.legend_unlocked(5) and loaded.active_goal()==[11,0])
	loaded.record_ranked_match("match4",6,1,false,2,true)
	assert(loaded.d.ranked_goals.rank_lv6==5)
	# Pre-update player with earned but unequipped skin keeps it.
	loaded.d.legend_contract_version=0
	loaded.d.legend_grandfathered=[]
	loaded.model(17).rounds=20
	loaded.model(17).kills=10
	loaded.model(17).damage=5000
	loaded.d.ranked_goals={}
	loaded.save()
	var migrated=C.new()
	assert(migrated.legend_unlocked(17))
	assert(not migrated.legend_unlocked(5))
	assert(migrated.legend_count(17,2)==3)
	# Auto-advance on completed goal, including offline-to-online and next model.
	assert(migrated.select_goal(5,0)==false)
	assert(migrated.select_goal(5,1))
	migrated.d.ranked_goals.rank_wins=3
	migrated.save()
	assert(migrated.active_goal()==[5,2])
	migrated.d.ranked_goals.rank_lv6=5
	migrated.save()
	assert(migrated.active_goal()==[11,0])
	assert(migrated.select_goal(11,0))
	migrated.save()
	assert(migrated.active_goal().is_empty())
	print("PASS: active selection, ranked deduplication, persistence, legacy entitlement")
	quit()
