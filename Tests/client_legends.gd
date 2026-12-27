extends SceneTree
# Run with a fresh XDG_DATA_HOME, like client_career.gd.
func _initialize(): call_deferred("run")
func run():
	var g=load("res://main.tscn").instantiate()
	root.add_child(g)
	g.profile.sound=false
	g.net.configure("http://127.0.0.1:1")
	g.panel=""
	g.act("career_tab",0)
	var view=g.LegendView.new()
	root.add_child(view)
	for i in g.C.roster.size():
		if g.C.roster[i].cost!=5: continue
		if i>=18:
			view.display(i,0,false,false)
			assert(view.tank.mesh.get_surface_count()>0)
			assert(not g.career.legend_equipped(i))
			g.act("career_select",i)
			assert(g.tank_idx==i and g.online_styles()[i]<20)
			continue
		assert(i in g.career.LEGENDS and i in g.LegendModel.SCHEMES)
		assert(g.Arena.LEGEND_ATLAS[i].get_size()==Vector2(640,1280))
		view.display(i,0,false,false)
		var factory=view.tank.mesh
		assert(factory.get_surface_count()==1 and factory.get_aabb().size.x>9)
		view.display(i,PI/4,false,false)
		assert(view.tank.mesh==factory)
		view.display(i,PI/4,false,true)
		assert(view.tank.mesh.surface_get_array_index_len(0)>factory.surface_get_array_index_len(0))
		g.act("career_select",i)
		var old_target=g.legend_target
		g.act("career_rotate",0)
		assert(g.legend_target>old_target)
		g.act("career_paint",0)
		g.act("career_rotate",0)
		assert(g.legend_target>old_target+0.9)
		g.close()
		g.act("career_legend",i)
		var m=g.career.model(i)
		for goal in g.career.LEGENDS[i]:
			if goal[0].begins_with("rank_"): g.career.d.ranked_goals[goal[0]]=goal[2]
			else: m[goal[0]]=goal[2]
		var model_key=g.career.LEGENDS[i][0][0]
		m[model_key]-=1
		# Completing the previous contract can already have selected this goal.
		if g.career.active_goal()!=[i,0]: g.act("career_goal",0)
		assert(g.career.active_goal()==[i,0])
		g.close()
		g.show_panel("account")
		g.act("career_goal_open",0)
		assert(g.panel=="legends" and g.tank_idx==i)
		g.act("career_legend_apply",0)
		assert(not g.career.legend_equipped(i) and g.online_styles()[i]<20)
		m[model_key]+=1
		g.act("career_legend_apply",0)
		assert(g.career.legend_equipped(i) and g.online_styles()[i]==20)
		m.paint=1
		g.act("career_legend_apply",0)
		assert(not g.career.legend_equipped(i) and g.online_styles()[i]==4)
		g.act("career_legend_apply",0)
		assert(g.career.legend_equipped(i) and g.online_styles()[i]==20)
		g.act("career_spin",-1)
		assert(g.legend_target<g.legend_yaw)
		g.close()
	view.queue_free()
	var saved=load("res://career.gd").new()
	for i in [5,11,17]: assert(saved.legend_equipped(i))
	assert(not saved.legend_unlocked(1))
	g.act("career_select",17)
	g.act("career_paint",0)
	g.act("career_swatch",0)
	g.act("career_apply",0)
	assert(not g.career.legend_equipped(17) and g.online_styles()[17]==0)
	assert(g.career.legend_equipped(5))
	g.close()
	g.start()
	g.pairs=[[3,1],[0,2]]
	var groups=g.matchup_groups()
	assert(groups[0].field==1 and groups[0].seats==[0,2])
	assert(g.matchup_label(groups[0])=="Ваш соперник")
	assert(g.matchup_order()==[0,2,3,1])
	g.players[0].hp=20
	assert(g.standing_number(0)=="4" and g.matchup_order()==[0,2,3,1])
	g.mode="battle"
	g.strikes=[0.0,-1.0]
	assert(g.matchup_label(groups[0])=="Ваш бой" and g.matchup_label(groups[1])=="Бой завершён")
	g.strikes[1]=1.0
	assert(g.matchup_label(groups[0])=="Обстрел штаба")
	g.mode="prep"
	g.online_active=true
	g.players[3].hp=0
	g.pairs=[[0,0],[1,2]]
	groups=g.matchup_groups()
	assert(groups[0].field==0 and g.matchup_label(groups[0])=="Пропуск раунда")
	assert(groups[1].seats==[1,2] and groups[1].field==1)
	g.players[2].hp=0
	g.pairs=[[0,1]]
	groups=g.matchup_groups()
	assert(groups[1].field==-1 and g.matchup_label(groups[1])=="Выбыли")
	g.online_active=false
	print("PASS: skin goals, persistence, regular paint, matchups, bye and eliminated seats")
	quit()

