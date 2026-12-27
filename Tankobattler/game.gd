extends "res://online_match.gd"
const B=preload("res://assets/OpenSans-Bold.ttf")
const Syn=preload("res://synergy_ui.gd")
const Arena=preload("res://arena.gd")
const Visuals=preload("res://visual_theme.gd")
const Winter=preload("res://new_year.gd")
const CLIENT_VERSION=preload("res://version.gd").VERSION
const F=preload("res://assets/OpenSans-Semibold.ttf")
const W=Color("f2f1e8")
const D=Color("aab0ad")
const G=Color("efb34d")
const T=Color("68d7b3")
const R=Color("ed8b72")
const A=Color("95c2de")
const BG=Color("101416")
const P=Color("23282a")
const L=Color("424b4c")
const Z=Color.TRANSPARENT
const RARITY=[W,Color("c2d0db"),Color("53dfad"),A,Color("c69cff"),G]
const LEADERBOARD_PER_PAGE=5
const TIERS=["","Обычный","Необычный","Редкий","Эпический","Легендарный"]
var art={}
var styles={}
var buttons=[]
var input_panel=""
var overlay=Node2D.new()
var holiday=Winter.new()
var holiday_layer=Node2D.new()
var reaction_layer=Node2D.new()
var next_holiday_check=0
var modal=Node2D.new()
var canvas
var h=680.0
var row=93.333333
var left=-624.0
var field_x=-504.0
var cell_w=98.4
var grid_y=60.0
var popup_y=-102.0
var pending_queue=false
var button_mesh={}

var press=[]
var origin=Vector2.ZERO
var held=0.0
var chat=preload("res://match_chat.gd").new()
var name_edit=LineEdit.new()
var release_code=""
var safety_target={}
var safety_back="account"
var release_status=""
var release_busy=false
var release_deadline=0
var reaction_open=false
var reaction_room=""
var reaction_marks={}
var reaction_history:Array=[]
var bot_reaction_history={}
var reaction_server_until=0
var reaction_wait_label=-1
const REACTION_WINDOW_MS=60000
const REACTION_GAP_MS=3000
var bot_reaction_next=0
var reaction_rng=RandomNumberGenerator.new()
const REACTION_NAMES=["Привет!","Класс!","Удачи!","Ого!","Славный бой!","Ой!"]
# One original transparent 3×2 image atlas, with wire IDs unchanged.
const REACTION_ATLAS=preload("res://assets/reactions/commanders.webp")
const MATCHUP_X=413.0
const REACTION_LANE_SIZE=44.0
const REACTION_ARC_RADIUS=158.0
const REACTION_BUTTON_SIZE=66.0
const SUPPLY_RIGHT=341.0

var library_mode=false
const KNOWLEDGE_SECTIONS=["library","catalog","schools","economy","help"]
var catalog_nation="ru"
var feed_stock=[]
var star_rank=1
var card_slot=-1
var card_unit={}
var card_turn=-1
var card_match=""
var card_revision=-1
const TIPS={
	"leo1":"Держите линию огня. Повторное попадание по той же цели усиливается.",
	"luchs":"Подсветка помогает всему взводу сосредоточить огонь.",
	"pzh":"Дуплет особенно опасен для одной живучей машины.",
	"leo4":"Выставляйте впереди, чтобы прикрыть ремонтную технику.",
	"berge":"Оставьте в пределах 3,2 клетки от передовой.",
	"leo7":"Выбирайте направление, где цель долго останется под прицелом.",
	"cent":"Дайте ему выстрелить первым по неповреждённой цели.",
	"fv":"Прикройте ремонтника. Он лучше помогает при критическом уроне.",
	"as90":"Стреляйте по группам. Перезарядка поражённых машин замедляется.",
	"chief":"Резервная броня включается один раз при 50% HP, если машина выжила.",
	"warrior":"Замедление полезнее всего против скорострельных противников.",
	"chall":"Поставьте рядом с машиной, которую хотите прикрыть.",
	"amx50":"Защищайте соседей, чтобы сохранить бонус взаимодействия.",
	"amx10":"Метка усиливает урон союзников. Нужен сосед в радиусе 1,5 клетки для бонуса Франции.",
	"caesar":"Выгодно бить по плотно стоящим противникам.",
	"amx30":"Соседняя машина любой армии поддержит взаимодействие.",
	"dcl":"Расставляйте технику с учётом расстояния до ближайшего ремонтника.",
	"leclerc":"Поставьте союзника в радиусе 1,5 клетки для дополнительного попадания.",
	"t55":"Ставьте за бронёй. Усиленный выстрел добивает одну цель.",
	"bmp1":"Ставьте рядом с основными танками, чтобы они били по отмеченной цели.",
	"isu":"Держите позади. Залп особенно полезен против плотной группы.",
	"t72":"Ставьте впереди. Временный щит даёт время вашей артиллерии.",
	"brem":"Берегите в тылу. Вызванный ремонтник исчезает через семь секунд.",
	"t90":"Ведёт огонь со второй линии. Второй удар может сменить цель.",
	"m48":"Снижает броню одной цели. Сосредоточьте на ней огонь взвода.",
	"m113":"Держите вблизи переднего ряда, чтобы лечение доставало до союзников.",
	"m109":"Ставьте в тылу по центру для обстрела скоплений техники.",
	"m60":"Принимает удары на себя. Усиливает броню на время действия щита.",
	"bradley":"Быстро сокращает дистанцию и добивает несколько слабых целей.",
	"abrams":"Ставьте между двумя союзниками, чтобы прикрыть их щитами.",
	"type59":"На переднем крае ненадолго останавливает ближайшего врага.",
	"type63":"Подходит для фланга. Форсаж ускоряет движение и стрельбу.",
	"plz":"Обстреливает группу и замедляет ответный огонь противника.",
	"type96":"Переживает затяжной обмен благодаря лечению и ускорению.",
	"wz":"Ставьте позади двух передних машин, чтобы чинить обе сразу.",
	"type99":"Особенно силён против пары врагов, стоящих близко друг к другу."
}
var renderer=preload("res://effects.gd").new()
var ui_time=0.0
var pending=[]

var glow=GradientTexture2D.new()
var started=false
var last_status=-1
var drag_started=false
var drag_slot=-1
var pointer=Vector2.ZERO
var lift=0.0
var flights=[]
var flight_time=0.0
var pressed_shop=""
var pulse_key=""
var pulse_time=0.0
var pulse_ok=true
const SHOP_KEYS=["roll","xp","freeze"]
const TRAVEL=.19
const PULSE=.27
var preview_age=0.0
var frame_node=Node2D.new()
var app_suspended=false
var activity_next=0
var activity_state=""
var activity_course_finished=""

func report_activity(force=false):
	if not net.is_authorized() or not net.supports_telemetry:
		activity_state=""
		return
	var state="background" if app_suspended or not active else ("ranked" if online_active else ("queue" if net.queue_state!=null else ("tutorial" if course_active or tutorial and mode!="menu" else ("menu" if mode=="menu" else "offline"))))
	var now=Time.get_ticks_msec()
	if force or state!=activity_state or now>=activity_next:
		if net.track_activity(state,_installed_version()):
			activity_state=state
			activity_next=now+20000

func finish():
	var was_battle=mode=="battle"
	super.finish()
	if not was_battle or online_active: return
	if course_active and turn==2:
		activity_course_finished=operation
		net.track_event(operation,"course_complete")
	elif not course_active and not tutorial and mode=="end":
		net.track_event(operation,"offline_win" if players[0].hp>0 else "offline_loss")


func _enter_tree():
	lock_landscape()

func lock_landscape():
	if OS.get_name() in ["Android","iOS"] and DisplayServer.screen_get_orientation()!=DisplayServer.SCREEN_LANDSCAPE:
		DisplayServer.screen_set_orientation(DisplayServer.SCREEN_LANDSCAPE)

func _exit_tree():
	for player in [music,fx,impact]:
		player.stop()
		player.stream=null

var inbox:Array=[]
var inbox_unread=0
var inbox_loaded=false
var inbox_filter=0
var inbox_refresh_at=0
var inbox_detail={}
var pending_chat_target=""
var inbox_toast={}
var inbox_toast_until=0
var push=preload("res://push_client.gd").new()
var updates=preload("res://update_client.gd").new()

func _ready():
	init_online()
	add_child(updates)
	updates.identify()
	net.release_channel=updates.channel
	net.release_code=updates.version_code
	updates.changed.connect(func(): redraw())
	net.failed.connect(func(code):
		if code=="UPDATE_REQUIRED":
			updates.check(net.api_url,true)
			if mode=="menu" and updates.required(): panel="app_update";redraw())
	reaction_rng.randomize()
	net.safety_received.connect(func(data):
		if int(data.get("terms",0))>=1:
			profile.terms_version=1
			profile.save()
			if panel=="legal": panel="identify" if online_profile.get("renameRequired",false) else "account"
		elif data.get("required",false) and mode=="menu" and panel not in ["recover","delete_account"]:
			panel="legal"
		redraw())
	net.recovery_received.connect(func(code):
		release_code=code
		release_status="Сохраните код в безопасном месте. Не передавайте никому."
		release_busy=false
		release_deadline=0
		redraw())
	net.safety_result.connect(func(data):
		if data.get("action")=="recovery": release_busy=false
		release_status=("Жалоба отправлена" if data.get("action")=="report" else "Настройки сохранены") if data.get("ok",false) else "Не удалось выполнить (возможно, жалоба уже отправлена)."
		notice(release_status)
		redraw())
	net.account_result.connect(_release_account_result)
	net.reaction_received.connect(_reaction_received)
	net.reaction_wait_received.connect(func(data):
		reaction_server_until=Time.get_ticks_msec()+clampi(int(data.get("retryAfterMs",0)),0,REACTION_WINDOW_MS)
		if _can_open_reactions(): reaction_open=true
		redraw())
	push.setup(net)
	net.notifications_received.connect(func(data):
		var fresh:Array=data.get("items",[])
		if inbox_loaded and mode=="menu" and panel=="":
			var unseen=fresh.filter(func(item):return not item.get("read",false) and not inbox.any(func(previous):return previous.id==item.id))
			if not unseen.is_empty():
				inbox_toast=unseen[0]
				inbox_toast_until=Time.get_ticks_msec()+5500
		inbox=fresh
		inbox_unread=int(data.get("unread",0))
		inbox_loaded=true
		redraw())
	net.disconnected.connect(func(code):
		if code in [4000,4003]:
			inbox=[]
			inbox_unread=0
			inbox_loaded=false
			inbox_detail={}
			inbox_toast={}
			redraw())
	net.notification_received.connect(func(data):
		if data.get("kind") in ["friend_request","friend_accepted"] and panel=="friends":net.social()
		if mode=="menu" and panel!="identify":
			inbox_toast=data
			inbox_toast_until=Time.get_ticks_msec()+5500
		redraw())
	net.social_received.connect(func(data):
		contacts=data
		if panel=="friends" and pending_chat_target!="":
			var f=contacts.get("friends",[]).filter(func(person):return person.id==pending_chat_target)
			pending_chat_target=""
			if not f.is_empty():act("friend_chat",f[0])
		if friend_view=="chat" and not contacts.get("friends",[]).any(func(f):return f.id==friend_selected.get("id","")): friend_view="list"
		social_note={"SELF":"Это ваш позывной","NOT_FOUND":"Игрок не найден. Проверьте позывной.","OK":"Список обновлён","NOTE_SAVED":"Заметка сохранена","FRIEND_REQUIRED":"Сначала добавьте игрока в друзья"}.get(data.get("status",""),"")
		redraw())
	net.party_received.connect(func(data):
		party_notice={"INVITED":"Приглашение отправлено","PARTY_BUSY":"Игрок занят или не в сети","PARTY_FULL":"Группа заполнена или вы не лидер","INVITE_EXPIRED":"Приглашение устарело","FRIEND_REQUIRED":"Приглашайте только друзей"}.get(data.get("status",""),"")
		redraw())
	net.direct_received.connect(_direct_received)
	art.hero=load("res://assets/art/hero.webp")
	art.wordmark=load("res://assets/icons/wordmark.svg")
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	glow.gradient=Gradient.new()
	glow.gradient.colors=PackedColorArray([Color("ffffff60"),Color("ffffff00")])
	glow.fill=GradientTexture2D.FILL_RADIAL
	glow.fill_from=Vector2(.5,.5)
	glow.fill_to=Vector2(1,.5)
	frame_node.draw.connect(draw_preview)
	for node in [music,fx,impact,overlay,holiday_layer,reaction_layer,modal,frame_node,name_edit,chat]: add_child(node)
	chat.setup(net,F)
	name_edit.visible=false
	name_edit.max_length=24
	name_edit.text_submitted.connect(func(_value):
		if name_edit.visible and panel=="recover": act("recover_submit",0)
		elif name_edit.visible: act(("friend_send" if friend_view=="chat" else ("friend_note_save" if friend_view=="note" else "friend_add")) if panel=="friends" else "nickname",0))
	name_edit.position=Vector2(66,225)
	name_edit.size=Vector2(304,46)
	name_edit.placeholder_text="Ваш позывной"
	var input_style=StyleBoxFlat.new()
	input_style.bg_color=Color("111718")
	input_style.border_color=L
	input_style.set_border_width_all(1)
	input_style.set_corner_radius_all(7)
	input_style.content_margin_left=15
	input_style.content_margin_right=15
	name_edit.add_theme_stylebox_override("normal",input_style)
	var focus_style=input_style.duplicate()
	focus_style.border_color=G
	name_edit.add_theme_stylebox_override("focus",focus_style)
	name_edit.add_theme_color_override("font_color",W)
	name_edit.add_theme_color_override("font_placeholder_color",D)
	name_edit.add_theme_font_override("font",F)
	name_edit.add_theme_font_size_override("font_size",19)
	music.stream=preload("res://assets/audio/march.mp3")
	music.stream.loop=true
	music.volume_db=-14
	fx.volume_db=-9
	impact.volume_db=-13
	impact.stream=preload("res://assets/audio/impact.wav")
	overlay.draw.connect(draw_motion)
	holiday_layer.draw.connect(draw_holiday)
	reaction_layer.draw.connect(_draw_reaction_menu_layer)
	holiday_layer.visible=false
	sync_holiday()
	modal.draw.connect(draw_popup)
	refresh.connect(redraw)
	get_viewport().size_changed.connect(resize)
	init_identity()
	resize()

func resize():
	reset_input()
	var sz=get_viewport_rect().size
	var safe=Rect2(Vector2.ZERO,sz)
	if OS.get_name()=="Android":
		var screen=Vector2(DisplayServer.window_get_size())
		var usable=DisplayServer.get_display_safe_area()
		if usable.has_area():
			safe=Rect2(Vector2(usable.position)*sz/screen,Vector2(usable.size)*sz/screen)
	fit(safe)

func fit(safe):
	if not safe.has_area(): return
	# The controls use a fixed local origin. Extra width expands the battlefield to the left.
	h=680.0
	var factor=minf(safe.size.x/1152.0,safe.size.y/h)
	var width=clampf(safe.size.x/factor,1152,1580)
	left=576-width
	scale=Vector2.ONE*factor
	position=safe.get_center()-Vector2(width,h)*factor*.5-Vector2(left*factor,0)
	update_field_layout()
	modal.position=Vector2(left*.5,popup_y)
	frame_node.position=modal.position
	name_edit.position=modal.position+Vector2(66,225)
	redraw()

func wide_prep()->bool:
	return mode=="prep" and not tutorial

func supply_visible()->bool:
	return wide_prep() and opened and view==0 and (not online_active or online_can_edit())

func combat_layout()->bool:
	return mode in ["battle","result","end"] and not fields.is_empty()

func update_field_layout():
	if combat_layout() or wide_prep():
		field_x=left+35
		cell_w=(370-field_x)/5.0
		grid_y=132 if wide_prep() else 160
		row=61.0 if wide_prep() else 55.0
	else:
		field_x=left+12
		grid_y=104
		cell_w=(-field_x-8)/5.0
		row=(h-178)/6.0

func hq_point(foe:bool)->Vector2:
	if combat_layout() or wide_prep():
		return Vector2(field_x+cell_w*2.5,88 if foe else h-(137 if wide_prep() else 120))
	return Vector2(field_x+cell_w*2.5,79 if foe else h-38)

func redraw():
	# The report can still be open when the next offer arrives. Returning
	# from the pause/leave dialog must restore the pending choice as well.
	if mode=="prep" and panel in ["","report","result"] and not choices.is_empty() and players[0].hp>0 and not players[0].get("ready",false):
		panel="orders"
		view=0
	if input_panel!=panel:
		# A finger held on the previous panel must not activate it on release.
		press=[]
		buttons=[]
		input_panel=panel
	update_field_layout()
	OS.low_processor_usage_mode=false
	frame_node.queue_redraw()
	if panel not in KNOWLEDGE_SECTIONS and panel not in ["card","preview"]: library_mode=false
	var social_ready=panel=="friends" and net.is_authorized() and net.supports_social
	var searching=social_ready and friend_view=="list"
	var composing=social_ready and net.supports_direct and friend_view in ["chat","note"]
	var editing=searching or composing or mode=="menu" and panel in ["identify","rename","recover"] and not online_busy and not release_busy
	if not editing and name_edit.has_focus(): name_edit.release_focus()
	name_edit.visible=editing
	name_edit.position=modal.position+Vector2(182,374)
	name_edit.placeholder_text="Ваш позывной"
	name_edit.size=Vector2(494,60)
	name_edit.secret=panel=="recover"
	name_edit.max_length=160 if composing and friend_view=="chat" else (100 if composing else 24)
	if panel=="recover":
		name_edit.position=modal.position+Vector2(-115,382)
		name_edit.size=Vector2(806,60)
		name_edit.placeholder_text="Код из профиля (32 символа)"
		name_edit.max_length=32
	elif searching:
		name_edit.position=modal.position+Vector2(-214,212)
		name_edit.size=Vector2(396,48)
		name_edit.placeholder_text="Точный позывной"
	elif composing:
		name_edit.position=modal.position+Vector2(-214,664 if friend_view=="chat" else 350)
		name_edit.size=Vector2(779,52)
		name_edit.placeholder_text="Сообщение…" if friend_view=="chat" else "Например, Андрей с работы"
	queue_redraw()
	overlay.queue_redraw()
	holiday_layer.queue_redraw()
	reaction_layer.queue_redraw()
	modal.queue_redraw()

# Cosmetic event uses the client UTC clock with fixed Moscow boundaries.
# Recheck continuously (including across midnight and on foreground resume).
func sync_holiday(unix_time:float=-1.0):
	if unix_time<0: unix_time=Time.get_unix_time_from_system()
	next_holiday_check=Time.get_ticks_msec()+1000
	if not holiday.sync_date(unix_time): return
	holiday_layer.visible=holiday.enabled
	renderer.winter=holiday.enabled
	fx.stop()
	impact.stop()
	impact.stream=holiday.impact_sound if holiday.enabled else preload("res://assets/audio/impact.wav")
	redraw()

func draw_holiday():
	if not holiday.enabled: return
	if mode=="menu":
		holiday.draw_snow(holiday_layer,Rect2(left,0,-left,h))
	elif mode in ["prep","battle","result","end"]:
		var area=Rect2(field_x,grid_y,cell_w*5,row*6)
		if supply_visible(): area=Rect2(field_x,grid_y+3*row,cell_w*5,row*3)
		holiday.draw_snow(holiday_layer,area)

func _notification(what):
	# Real Android pause/resume is distinct from keyboard/window focus changes.
	if what==NOTIFICATION_APPLICATION_PAUSED:
		app_suspended=true
		report_activity(true)
		active=false
		reset_input()
		save()
		music.stream_paused=true
	elif what==NOTIFICATION_APPLICATION_FOCUS_OUT:
		reset_input()
		if OS.get_name()!="Android" and OS.get_name()!="iOS":
			active=false
			save()
		music.stream_paused=true
	elif what in [NOTIFICATION_APPLICATION_RESUMED,NOTIFICATION_APPLICATION_FOCUS_IN]:
		if what==NOTIFICATION_APPLICATION_RESUMED: app_suspended=false
		if not app_suspended:
			active=true
			reset_input()
			if name_edit.has_focus(): name_edit.release_focus()
			music.stream_paused=false
			OS.low_processor_usage_mode=false
			if what==NOTIFICATION_APPLICATION_RESUMED:
				online_resume()
				updates.check(net.api_url,true)
			sync_holiday()
			redraw()
	if what==NOTIFICATION_WM_CLOSE_REQUEST: save()
	if what==NOTIFICATION_WM_GO_BACK_REQUEST:
		if course_active and panel=="": leave_course()
		elif chat.box.visible: chat.collapse()
		elif panel!="": close()
		elif reaction_open: act("reaction_close",0)
		elif mode in ["prep","battle","result"]: act("options",0)
		elif mode=="menu": get_tree().quit()

func _input(event):
	# A real new user input is also evidence that the activity is foregrounded.
	# This handles Android launchers which deliver mouse/touch before focus-in.
	if not active and (event is InputEventScreenTouch or event is InputEventMouseButton or event is InputEventKey) and event.is_pressed():
		app_suspended=false
		active=true
		reset_input()
		music.stream_paused=false
		OS.low_processor_usage_mode=false
		redraw()

func _process(dt):
	if active and mode=="menu":
		updates.check(net.api_url)
		if panel=="" and updates.should_prompt():
			panel="app_update"
			redraw()
	if release_busy and release_deadline>0 and Time.get_ticks_msec()>=release_deadline:
		release_busy=false
		release_deadline=0
		release_status="Нет ответа сервера. Попробуйте снова."
		redraw()
	if (tank_idx>=18 or tank_idx in career.LEGENDS) and (panel in ["legends","paints"] or (panel=="career" and section==0)):
		if legend_yaw!=legend_target:
			legend_yaw=move_toward(legend_yaw,legend_target,dt*3.1)
			modal.queue_redraw()
	elif legend_view!=null:
		legend_view.queue_free()
		legend_view=null
	report_activity()
	update_party_presence()
	var now=Time.get_ticks_msec()
	if push.poll() and panel=="notifications":redraw()
	if push.opened!="" and mode=="menu" and panel not in ["identify","welcome"] and inbox_loaded:
		var selected_notice=inbox.filter(func(n):return n.id==push.opened)
		push.opened=""
		show_panel("notifications")
		if not selected_notice.is_empty():act("inbox_open",selected_notice[0])
	if net.is_authorized() and net.supports_notifications and now>=inbox_refresh_at:
		inbox_refresh_at=now+15000
		net.notifications()
	if inbox_toast_until>0 and now>=inbox_toast_until:
		inbox_toast_until=0
		inbox_toast={}
		redraw()
	if panel=="friends" and friend_view=="list" and net.is_authorized() and Time.get_ticks_msec()>=next_social_refresh:
		next_social_refresh=Time.get_ticks_msec()+5000
		net.social()
	if Time.get_ticks_msec()>=next_holiday_check: sync_holiday()
	if holiday.enabled and active:
		holiday.advance(dt)
		holiday_layer.queue_redraw()
	tick(minf(dt,.15))
	_reaction_tick()
	chat.sync(online_id if online_active else "",mode in ["prep","battle","result"] and panel=="",left)
	update_tips()
	if active and mode in ["prep","battle"] and panel=="" and (tutorial or upgrade_time.any(func(v):return v>0) or ui_time>0):
		ui_time=ui_time+dt if tutorial or upgrade_time.any(func(v):return v>0) else 0.0
		overlay.queue_redraw()
	if mode!="prep" or panel!="" or view!=0:
		if drag_slot>=0 or flights.size() or pressed_shop!="" or pulse_time>0: reset_input()
	elif active:
		if drag_slot>=0:
			lift=minf(1.0,lift+dt*9)
			overlay.queue_redraw()
		if flights.size():
			flight_time+=dt
			if flight_time>=TRAVEL:
				flights=[]
				queue_redraw()
			overlay.queue_redraw()
		if pulse_time>0:
			pulse_time=maxf(0,pulse_time-dt)
			queue_redraw()
	if panel=="preview" and active:
		preview_age=fmod(preview_age+dt,1.8)
		frame_node.queue_redraw()
	if mode!="battle" or view>=fields.size():
		overlay.scale=Vector2.ONE
		overlay.position=Vector2.ZERO
	if mode=="battle" and active and not paused() and view<fields.size():
		var sim=fields[view]
		var final_hit=sim.result!=null and sim.result!=0 and strike_delays[view]>0 and players[pairs[view][int(sim.result>0)]].hp<=abs(sim.result)
		var phase=1.0-clampf(strike_delays[view]/SALVO_DELAY,0.0,1.0)
		var zoom=1.0+.055*sin(PI*phase) if final_hit else 1.0
		overlay.scale=Vector2.ONE*zoom
		overlay.position=Vector2(field_x+2.5*cell_w,grid_y+row*3)*(1.0-zoom)
		overlay.queue_redraw()
		var status=int(fields[view].time)
		if status!=last_status:
			last_status=status
			queue_redraw()
			modal.queue_redraw()
	if press.size():
		held+=dt
		if held>.28 and press[1]=="slot" and drag_slot<0 and mode=="prep" and panel=="" and not view and players[0].slots[press[2]]:
			lift_tank(press[2],origin)
		if not drag_started and held>.5 and press[1] in ["buy","inspect"]:
			inspect(press[1],press[2])
			press=[]

func _unhandled_input(e):
	if e is InputEventKey and e.pressed and e.keycode==KEY_ESCAPE:
		if course_active and panel=="": leave_course()
		elif chat.box.visible: chat.collapse()
		elif panel!="": close()
		elif reaction_open: act("reaction_close",0)
		elif mode in ["prep","battle"]: act("options",0)
		elif view: act("watch",0)
		elif mode=="prep": act("toggle",0)
	if e is InputEventMouseMotion and press.size():
		pointer=to_local(e.position)
		if pressed_shop!="" or press[1] in SHOP_KEYS:
			var inside=press[0].has_point(pointer)
			pressed_shop=press[1] if inside else ""
			queue_redraw()
		if pointer.distance_to(origin)>10:
			drag_started=true
			if press[1]=="slot" and drag_slot<0 and mode=="prep" and panel=="" and not view and players[0].slots[press[2]]:
				lift_tank(press[2],pointer)
		if drag_slot>=0:
			overlay.queue_redraw()
			queue_redraw()
		return
	if not e is InputEventMouseButton: return
	var pos=to_local(e.position)
	if e.canceled:
		reset_input()
		return
	if e.pressed:
		if not started:
			started=true
			if profile.music: music.play()
		if press.size() or flights.size(): reset_input()
		for j in range(buttons.size()-1,-1,-1):
			var item=buttons[j]
			if item[0].has_point(pos):
				if e.button_index==MOUSE_BUTTON_RIGHT:
					inspect(item[1],item[2])
				elif e.button_index==MOUSE_BUTTON_LEFT:
					held=0
					drag_started=false
					origin=pos
					pointer=pos
					press=item
					if item[1] in SHOP_KEYS:
						pressed_shop=item[1]
						pulse_time=0
						queue_redraw()
				return
		if reaction_open and e.button_index==MOUSE_BUTTON_LEFT:
			reaction_open=false
			redraw()
	elif press.size() and e.button_index==MOUSE_BUTTON_LEFT:
		var item=press
		press=[]
		pressed_shop=""
		if item[1] in SHOP_KEYS:
			queue_redraw()
			if panel=="" and mode=="prep" and opened and view==0 and item[0].has_point(pos):
				act(item[1],0)
				pulse_key=item[1]
				pulse_ok=msg==""
				pulse_time=PULSE
			return
		if item[1]=="slot":
			if mode!="prep" or panel!="" or view!=0:
				reset_input()
				return
			if drag_slot<0 and pos.distance_to(origin)>10 and players[0].slots[item[2]]:
				lift_tank(item[2],pos)
			if drag_slot>=0:
				if not drag_started and pos.distance_to(origin)<=10:
					reset_input()
					tap_slot(item[2])
					return
				drop_tank(pos)
				return
			if item[0].has_point(pos):
				tap_slot(item[2])
				return
		if item[0].has_point(pos): act(item[1],item[2])

func reset_input():
	held=0.0
	drag_started=false
	lift=0.0
	press=[]
	drag_slot=-1
	flights=[]
	pressed_shop=""
	pulse_time=0
	queue_redraw()
	overlay.queue_redraw()

func lift_tank(index,pos):
	drag_slot=index
	pointer=pos
	lift=0.0
	queue_redraw()
	overlay.queue_redraw()

func slot_rect(index):
	if index>=15:
		if wide_prep():
			var w=minf(80,(385-left-16-30-300)/8.0)
			return Rect2(left+14+(index-15)*(w+5),h-77,w,64)
		return Rect2(12+(index-15)*69.5,h-155,65,60)
	return Rect2(field_x+index%5*cell_w,grid_y+(3+index/5)*row,cell_w,row)

func slot_at(pos):
	for i in 23:
		if slot_rect(i).has_point(pos): return i
	return -1

func can_drop(src,dst):
	if course_active and (src!=15 or dst!=course_goal()[1]): return false
	if dst<0 or dst==src or (online_active and not online_can_edit()): return false
	var p=players[0]
	if tutorial: return src>=15 and dst<15 and not p.slots[dst]
	return not (src>=15 and dst<15 and not p.slots[dst] and count_field(p)>=p.lv)

func airborne(pos):
	var offset=67 if OS.get_name()=="Android" or DisplayServer.is_touchscreen_available() else 28
	return Vector2(clampf(pos.x,left+50,526),clampf(pos.y-offset,54,h-52))

func resting(index):
	return slot_rect(index).get_center()-Vector2(0,5 if index>=15 else 9)

func hidden_slot(index):
	if drag_slot==index: return true
	for f in flights:
		if f.dest==index: return true
	return false

func drop_tank(pos):
	var src=drag_slot
	var dst=slot_at(pos)
	var moving=players[0].slots[src]
	if online_active:
		drag_slot=-1
		if can_drop(src,dst):
			selected=src
			act("slot",dst)
		redraw()
		return
	var landing=src
	drag_slot=-1
	flights=[]
	flight_time=0
	if can_drop(src,dst):
		var other=players[0].slots[dst]
		selected=src
		act("slot",dst)
		landing=dst
		if other: flights.append({"unit":other,"from":resting(dst),"dest":src,"size":60.0})
	elif dst>=0 and dst!=src:
		notice("Выберите свободную клетку" if tutorial else "Взвод заполнен. Замените машину или повысьте уровень")
	flights.append({"unit":moving,"from":airborne(pos),"dest":landing,"size":94.0})
	redraw()

func draw_drag():
	canvas=overlay
	if drag_slot>=0:
		var dest=slot_at(pointer)
		var unit=players[0].slots[drag_slot]
		if not unit: return
		for i in 23:
			var r=slot_rect(i).grow(-2)
			if i==dest or i==drag_slot:
				var col=G if i==drag_slot else (T if can_drop(drag_slot,i) else R)
				canvas.draw_rect(r,Color(col,.23))
				canvas.draw_rect(r,col,false,3)
			elif can_drop(drag_slot,i):
				canvas.draw_rect(r,Color(T,.32),false,1.3)
		var pos=resting(drag_slot).lerp(airborne(pointer),1-pow(1-lift,3))
		canvas.draw_line(resting(drag_slot),pointer,Color(G,.55),2,true)
		canvas.draw_circle(pointer,11,Color(BG,.78))
		canvas.draw_arc(pointer,10,0,TAU,24,T if can_drop(drag_slot,dest) else G,2,true)
		canvas.draw_texture_rect(glow,Rect2(pos-Vector2(64,64),Vector2(128,128)),false,T)
		draw_armour(unit.i,pos,57+22*lift,.09,unit.star,0)
		stars(unit.star,pos.x+34,pos.y-36)
	for f in flights:
		var t=clampf(flight_time/TRAVEL,0,1)
		var eased=1-pow(1-t,3)
		var pos=f.from.lerp(resting(f.dest),eased)-Vector2(0,12*sin(PI*t))
		var size=lerpf(f.size,49.0 if f.dest>=15 else minf(79,row*.87),eased)
		draw_armour(f.unit.i,pos,size*.85,.09*(1-eased),f.unit.star,0)
		if t>.4:
			canvas.draw_arc(resting(f.dest),18+22*t,0,TAU,28,Color(T,1-t),2,true)

# Only actual taps open a card. Drag/drop and the existing explicit move
# path still use act("slot") directly, so swapping and tutorial are unchanged.
func tap_slot(k):
	if mode!="prep" or view!=0 or panel!="" or (online_active and not online_can_edit()): return
	if not tutorial and players[0].slots[k] and (selected<0 or selected==k):
		inspect("slot",k)
	else:
		act("slot",k)

func clear_owned_card():
	card_slot=-1
	card_unit={}
	card_turn=-1
	card_match=""
	card_revision=-1

func owned_card_valid():
	if card_slot<0 or panel!="card" or mode!="prep" or view!=0 or tutorial or players.is_empty(): return false
	if card_turn!=turn or card_match!=online_id or players[0].slots[card_slot]!=card_unit: return false
	if online_active and (not online_can_edit() or net.action_pending() or players[0].revision!=card_revision): return false
	return true

func inspect(key,k):
	clear_owned_card()
	star_rank=1
	if key=="inspect": info=k
	elif key=="buy" and shop[k]>=0: info=shop[k]
	elif key=="slot" and players[0].slots[k]:
		var u=players[0].slots[k]
		info=u.i
		star_rank=u.star
		if mode=="prep" and view==0 and not tutorial and (not online_active or online_can_edit()):
			card_slot=k
			card_unit=u.duplicate(true)
			card_turn=turn
			card_match=online_id
			card_revision=players[0].get("revision",-1)
			selected=-1
	else: return
	show_panel("card")

func close():
	if panel=="app_update":
		updates.dismiss()
		panel=""
		redraw()
		return
	if panel in ["safety","recover","delete_account","legal","player_safety"]:
		if release_busy:return
		release_code=""
		name_edit.clear()
		if panel=="player_safety": panel=safety_back
		elif panel=="recover": panel="identify" if net.token.is_empty() else "account"
		elif panel=="legal": panel="" if profile.valid_name(profile.me.name) else "identify"
		else: panel="account"
		redraw()
		return
	if panel=="notifications" and not inbox_detail.is_empty():
		inbox_detail={}
		redraw()
		return
	if panel=="friends" and friend_view!="list":
		friend_view="list"
		name_edit.clear()
		net.social()
		redraw()
		return
	if panel in ["paints","legends"]:
		var return_account=panel=="legends" and legend_from_account
		legend_from_account=false
		show_panel("account" if return_account else "career")
		return
	if panel in ["identify","welcome","leaving","orders"]: return
	if panel=="report" and online_active and players[0].hp<=0 and mode!="end":
		show_panel("eliminated")
		return
	if panel=="rename":
		if not online_busy: show_panel("account")
		return
	clear_owned_card()
	if panel=="eliminated":
		act("online_spectate",0)
		return
	if panel=="online_queue":
		online_cancel()
		return
	if library_mode and panel in ["preview","card"]:
		if panel=="preview": show_panel("card")
		else:
			catalog_nation=C.roster[info].nation
			show_panel("catalog")
		return
	library_mode=false
	menu_open=false
	panel="result" if mode in ["result","end"] else ""
	page=0
	redraw()

func show_panel(key):
	if panel=="identify": return
	if key=="notifications":
		inbox_filter=0
		inbox_detail={}
		inbox_toast={}
		if net.is_authorized():net.notifications()
		else: connect_profile()
	if key=="friends":
		pending_chat_target=""
		social_tab=0
		friend_view="list"
		name_edit.clear()
		social_note=""
		if net.is_authorized(): net.social()
		else: connect_profile()
	if key=="account":
		if panel=="rename": online_status=""
		panel="account"
		reset_input()
		connect_profile()
		redraw()
		return
	if key=="rename":
		if panel!="account" or not net.is_authorized() or online_busy: return
		panel="rename"
		online_status=""
		name_edit.text=profile.me.name
		redraw()
		return
	if key!="card": clear_owned_card()
	if key=="leaderboard":
		library_mode=false
		panel=key
		page=0
		reset_input()
		net.load_leaderboard()
		redraw()
		return
	if key=="rank":
		library_mode=false
		name_edit.clear()
		online_open_rank()
		return
	if key in KNOWLEDGE_SECTIONS: library_mode=true
	elif key not in ["card","preview"]: library_mode=false
	press=[]
	preview_age=0
	panel=key
	if key=="catalog":
		feed_stock=[]
		if mode!="menu":
			feed_stock=stock_left()
			if not online_active:
				for i in shop:
					if i>=0: feed_stock[i]-=1
	page=0
	redraw()

func _installed_version()->String:
	return updates.version_name if not updates.version_name.is_empty() else CLIENT_VERSION

func online_join():
	if updates.required():
		updates.check(net.api_url,true)
		panel="app_update"
		redraw()
		return
	super.online_join()

func request_game(args):
	pending_queue=false
	if FileAccess.file_exists(SAVE):
		pending=args
		show_panel("replace")
	else: start.callv(args)

func act(key,k):
	if not key.begins_with("reaction_"):
		reaction_open=false
	if mode=="menu" and key in ["new","resume","career_course","teach"] and not net.party_state.get("members",[]).is_empty():
		show_panel("friends")
		party_notice="Для офлайн-игры выйдите из группы"
		redraw()
		return
	if panel=="identify" and key not in ["nickname","legal_link","recover_open","legal_open"]: return
	if key.begins_with("career_"):
		dispatch_career(key,k)
		redraw()
		return
	msg=""
	match key:
		"update_later":
			close()
		"update_open":
			var url=updates.link_for(str(k))
			if not url.is_empty() and updates.offers().any(func(item):return item.channel==k):
				if OS.shell_open(url)==OK: close()
				else: notice("Не удалось открыть ссылку")
		"update_show":
			updates.check(net.api_url,true)
			panel="app_update"
		"legal_link":
			OS.shell_open(DEFAULT_API+"/"+str(k))
		"legal_open":
			panel="legal"
		"terms_accept":
			profile.terms_version=1
			profile.save()
			if net.is_authorized(): net.safety_action("terms_accept")
			else:
				panel="identify" if not profile.valid_name(profile.me.name) else "account"
				register_profile()
		"safety_open":
			panel="safety"
			release_code=""
			release_status=""
			if net.is_authorized(): net.safety_action("safety_get")
		"recovery_issue":
			if release_busy:return
			if net.safety_action("recovery_issue"):
				release_busy=true
				release_deadline=Time.get_ticks_msec()+12000
				release_status="Получаем новый код…"
		"recovery_copy":
			if release_code!="": DisplayServer.clipboard_set(release_code)
		"recover_open":
			if net.token.is_empty() and not release_busy:
				panel="recover"
				release_status=""
				name_edit.clear()
		"recover_submit":
			var code=name_edit.text.strip_edges()
			if code.length()==32 and net.account_request("recover",code):
				release_busy=true
				name_edit.clear()
				release_status="Восстанавливаем профиль…"
			else: release_status="Введите корректный код восстановления."
		"delete_open":
			panel="delete_account"
			release_status=""
		"delete_confirm":
			if release_busy:return
			if net.account_request("delete"):
				release_busy=true
				release_status="Удаляем профиль…"
		"player_safety":
			safety_target=k
			safety_back=panel
			panel="player_safety"
			release_status=""
		"name_report":
			net.safety_action("report",str(safety_target.id),["name",""])
		"direct_report":
			if k.get("sender")!=net.profile.get("id"): net.safety_action("report",str(k.sender),["direct",str(k.id)])
		"player_block":
			net.safety_action("block",str(k),true)
			if panel=="player_safety": panel=safety_back
		"player_unblock":
			net.safety_action("block",str(k),false)
		"reaction_toggle":
			if _can_open_reactions(): reaction_open=not reaction_open
		"reaction_close":
			reaction_open=false
		"reaction_noop":
			pass
		"reaction_send":
			_send_reaction(int(k))
		"reaction_mute":
			profile.reactions_enabled=not profile.reactions_enabled
			profile.save()
			reaction_marks.clear()
		"inbox_filter":
			inbox_filter=k
			page=0
		"inbox_read_all":net.read_notification("all")
		"inbox_open":
			net.read_notification(k.id)
			if k.kind in ["friend_request","friend_accepted","direct_message","party_invite"]:
				show_panel("friends")
				if k.kind=="friend_request":social_tab=2
				elif k.kind=="direct_message":
					var match_friend=contacts.get("friends",[]).filter(func(f):return f.id==k.get("target"))
					if not match_friend.is_empty():act("friend_chat",match_friend[0])
					else:pending_chat_target=str(k.get("target",""))
			elif str(k.get("target","")).begins_with("app-update:"):
				updates.check(net.api_url,true)
				panel="app_update"
			else:inbox_detail=k
		"inbox_back":inbox_detail={}
		"inbox_push":push.toggle(k)
		"friend_tab":
			social_tab=k
			page=0
			social_note=""
			net.social()
		"friend_add":
			name_edit.release_focus()
			if net.social("add",name_edit.text.strip_edges()): name_edit.clear()
		"friend_change": net.social(k[0],k[1],k[2])
		"friend_party": net.party(k[0],k[1])
		"friend_chat":
			friend_selected=k
			friend_view="chat"
			friend_messages=[]
			friend_chat_page=0
			friend_chat_status="Загрузка переписки…"
			friend_sent_text=""
			friend_unread.erase(k.id)
			name_edit.clear()
			net.direct("direct_history",k.id)
		"friend_send":
			var body=name_edit.text.strip_edges()
			if body!="" and net.direct("direct_send",friend_selected.id,body):
				friend_sent_text=body
				name_edit.clear()
		"friend_chat_page": friend_chat_page=k
		"friend_note":
			friend_selected=k
			friend_view="note"
			name_edit.text=k.get("note","")
		"friend_note_save":
			if net.friend_note(friend_selected.id,name_edit.text.strip_edges()):
				friend_view="list"
				name_edit.clear()
		"friend_remove":
			friend_selected=k
			friend_view="remove"
		"friend_remove_confirm":
			net.social("remove",friend_selected.name,friend_selected.id)
			friend_view="list"
		"friend_back":
			friend_view="list"
			name_edit.clear()
			net.social()
		"friend_refresh":
			if not net.is_authorized(): connect_profile()
			else: net.social()
		"max_channel":
			if OS.shell_open("https://max.ru/channel_tankobattler")!=OK: notice("Не удалось открыть канал")
		"nickname":
			if panel=="identify" and not net.is_authorized():
				profile.terms_version=1
				profile.save()
			name_edit.release_focus()
			submit_nickname(name_edit.text)
		"account_retry":
			if net.token.is_empty() and not profile.rank_cache.is_empty(): online_open_rank()
			else: connect_profile()
		"new_session":
			if panel=="rank" and net.token.is_empty() and not online_busy:
				profile.rank_cache={}
				register_profile()
		"online_join": online_join()
		"online_cancel": online_cancel()
		"online_leave": online_request_leave()
		"local_leave":
			if not online_active and mode in ["prep","battle","result"]:
				menu_open=true
				show_panel("local_leave_confirm")
		"local_confirm_leave":
			if not online_active and panel=="local_leave_confirm":
				if FileAccess.file_exists(SAVE) and DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))!=OK:
					notice("Не удалось удалить сохранение. Попробуйте снова.")
					return
				menu_open=false
				opened=false
				tutorial=false
				ranked=false
				rival=null
				selected=-1
				view=0
				panel=""
				mode="menu"
				fx.stop()
				impact.stop()
				reset_input()
		"online_confirm_leave": online_confirm_leave()
		"online_spectate":
			if online_active and online_leave_pending.is_empty():
				menu_open=false
				panel="result" if mode=="end" else ""
		"online_retry": online_open_rank()
		"leaderboard_refresh":
			page=0
			net.load_leaderboard()
		"welcome_teach": act("career_course",0)
		"welcome_skip":
			profile.taught=true
			profile.save()
			panel=""
		"noop": pass
		"music":
			profile.music=not profile.music
			if profile.music: music.play()
			else: music.stop()
			profile.save()
		"sound":
			profile.sound=not profile.sound
			fx.stop()
			impact.stop()
			profile.save()
		"rank_view":
			if card_slot<0: star_rank=k
		"card_move":
			if owned_card_valid():
				var slot=card_slot
				close()
				selected=slot
			else:
				close()
				notice("Машина больше недоступна")
		"card_sell":
			if owned_card_valid():
				var slot=card_slot
				close()
				selected=slot
				prep_action("sell",0)
				save()
			else:
				close()
				notice("Машина больше недоступна")
		"cancel_move": selected=-1
		"browse":
			info=posmod(info+k,C.roster.size())
			star_rank=1
			preview_age=0.0
		"back_list":
			catalog_nation=C.roster[info].nation
			show_panel("catalog")
		"catalog_nation":
			if k in C.NATIONS: catalog_nation=k
		"guide_next":
			guide=mini(6,guide+1)
			if guide==5: opened=true
			save()
		"options":
			menu_open=true
			show_panel("options")
		"menu":
			if online_active:
				online_request_leave()
			else:
				menu_open=false
				save()
				mode="menu"
				panel=""
		"resume": resume()
		"new": request_game([false])
		"teach": act("career_course",0)
		"confirm":
			if pending_queue:
				pending_queue=false
				begin_queue()
			else: start.callv(pending)
		"queue":
			if FileAccess.file_exists(SAVE):
				pending_queue=true
				show_panel("replace")
			else: begin_queue()
		"join_code":
			if panel=="queue":
				notice(profile.add(DisplayServer.clipboard_get()))
				collect_opponents()
				if candidates.size()==3: complete_queue()
		"fill": complete_queue()
		"cancel":
			candidates=[]
			show_panel("rank")
		"done":
			profile.taught=true
			tutorial=false
			profile.save()
		"panel": show_panel(k)
		"page": page=k
		"close": close()
		"squad_card":
			inspect("inspect",k[0])
			star_rank=k[1]
		"inspect": inspect(key,k)
		"ranked": request_game([false,profile.ranked(),true])
		"watch":
			if online_active: online_watch(k)
			else:
				view=k
				selected=-1
				opened=false
				panel=""
		"battle":
			if online_active: online_ready()
			elif tutorial and count_field(players[0])<2:
				notice("Выставьте две машины или пропустите обучение")
			else:
				if tutorial:
					profile.taught=true
					profile.save()
					tutorial=false
				launch()
		"next":
			if course_active:
				if turn==2: leave_course()
				else:
					turn+=1
					prepare()
					course_setup()
			elif not online_active:
				turn+=1
				prepare()
		_:
			if mode=="prep" and view==0: prep_action(key,k)
	if mode=="prep" and key in ["slot","buy","sell","xp","roll","freeze","toggle","store_open","store_close","done"]: save()
	redraw()

func prep_action(key,k):
	if online_active:
		online_prep_action(key,k)
		return
	var p=players[0]
	if tutorial and key=="slot" and k>=15 and p.slots[k]:
		selected=k
		return
	if tutorial and key=="slot" and (k>=15 or p.slots[k] or selected<15):
		notice("Выберите купленную машину и свободную клетку")
		return
	if tutorial and key in ["sell","xp","freeze","roll"]:
		notice("Завершите или пропустите обучение")
		return
	match key:
		"toggle": opened=not opened
		"store_open": opened=true
		"store_close": opened=false
		"buy":
			if tutorial and (k>=2 or k!=count_field(p) or p.slots.count(null)!=23-count_field(p)):
				notice("Следуйте подсказке под резервом")
				return
			var idx=shop[k]
			if buy(p,idx):
				selected=p.slots.rfind({"i":idx,"star":1}) if tutorial else -1
				shop[k]=-1
				if tutorial: opened=false
			else: notice("Недостаточно монет или места в резерве")
		"slot":
			if selected<0: selected=k if p.slots[k] else -1
			elif selected==k: selected=-1
			elif selected>=15 and k<15 and not p.slots[k] and count_field(p)>=p.lv: notice("Взвод заполнен. Повысьте уровень")
			else:
				var tmp=p.slots[k]
				p.slots[k]=p.slots[selected]
				p.slots[selected]=tmp
				selected=-1
				if tutorial:
					guide=4 if count_field(p)==2 else 3
					opened=count_field(p)<2
		"sell":
			if selected>=0:
				p.coins+=price(p.slots[selected])
				p.slots[selected]=null
				selected=-1
		"roll":
			if p.coins>=2:
				p.coins-=2
				shop=offers(p)
				frozen=false
			else: notice("Нужно 2 монеты")
		"xp":
			if p.coins>=3 and p.lv<8:
				p.coins-=3
				xp(p,2)
			else: notice("Нужно 3 монеты" if p.lv<8 else "Максимальный уровень")
		"freeze": frozen=not frozen

func rect(x,y,w,ht,col,border=Z,r=8):
	r=mini(r,7)
	var key=[col,border,r]
	if not styles.has(key):
		var style=StyleBoxFlat.new()
		style.bg_color=col
		style.border_color=border
		style.set_border_width_all(int(border!=Z))
		style.set_corner_radius_all(r)
		style.corner_detail=5
		styles[key]=style
	canvas.draw_style_box(styles[key],Rect2(x,y,w,ht))

func txt(s,x,y,w,size=16,color=W,align=1,bold=false):
	var font=B if bold else F
	var t=str(s)
	while size>10 and font.get_string_size(t,0,-1,size).x>w: size-=1
	canvas.draw_string(font,Vector2(round(x),round(y+(font.get_ascent(size)-font.get_descent(size))/2)),t,align,w,size,color)

func icon(k,x,y,s,c=W):
	if k in Visuals.ICONS:
		Visuals.icon(canvas,k,x,y,s,c)
	elif art.has(k): canvas.draw_texture_rect(art[k],Rect2(x,y,s,s),false,c)

func hot(x,y,w,ht,key,k=0):
	if panel!="" and canvas!=modal: return
	buttons.append([Rect2(Vector2(x,y)+(modal.position if canvas==modal else Vector2.ZERO),Vector2(w,ht)),key,k])

func btn(x,y,w,ht,label,key,k=0,on=false,symbol="",size=16):
	var col=BG if on else W
	rect(x,y,w,ht,G if on else P,G if on else L,10)
	if on:
		var key_size=Vector2(w,ht)
		if not button_mesh.has(key_size):
			var pts=PackedVector2Array()
			var colors=PackedColorArray()
			for corner in 4:
				var center=[Vector2(10,10),Vector2(w-10,10),Vector2(w-10,ht-10),Vector2(10,ht-10)][corner]
				for n in 7:
					var v=center+Vector2.LEFT.rotated((corner+n/6.0)*PI*.5)*9.6
					pts.append(v)
					colors.append(Color("f5c46b").lerp(Color("dca13d"),v.x/w))
			button_mesh[key_size]=[pts,colors]
		canvas.draw_set_transform(Vector2(x,y))
		canvas.draw_polygon(button_mesh[key_size][0],button_mesh[key_size][1])
		canvas.draw_set_transform(Vector2.ZERO)
	if symbol!="":
		var width=B.get_string_size(label,0,-1,size).x
		icon(symbol,x+maxf(5,(w-width-29)/2),y+ht/2.0-11,22,col)
	txt(label,x+(22 if symbol!="" else 0),y+ht*.5,w-(24 if symbol!="" else 0),size,col,1,true)
	hot(x,y,w,ht,key,k)

func small(key,x,y,symbol,col=W,arg=0):
	rect(x,y,39,37,Color("1b2022"),L,10)
	icon(symbol,x+10,y+9,19,col)
	if col==D: canvas.draw_line(Vector2(x+9,y+8),Vector2(x+30,y+29),D,2)
	hot(x,y,39,37,key,arg)

func top_controls(in_game):
	for i in (4 if in_game else 2):
		var x=(253 if in_game else 389)+i*69
		var muted=(i==0 and not profile.music) or (i==1 and not profile.sound)
		rect(x,2,63,50,Color("212729"),L,12)
		icon(["music","sound","help","menu"][i],x+18,13,27,D if muted else W)
		if muted: canvas.draw_line(Vector2(x+17,12),Vector2(x+46,40),D,3,true)
		hot(x-2,1,67,52,["music","sound","panel","options"][i],"help" if i==2 else 0)


func stars(n,x,y):
	for j in n: Visuals.icon(canvas,"star",x-j*13-7,y-7,15,G)

func bar(x,y,w,value,col):
	canvas.draw_rect(Rect2(x,y,w,4),Color("0b1621"))
	canvas.draw_rect(Rect2(x,y,w*clampf(value,0,1),4),col)

func _draw():
	canvas=self
	# A field-only redraw (e.g. an animated reaction) must leave modal hitboxes intact.
	if panel=="": buttons=[]
	reaction_layer.queue_redraw()
	draw_rect(Rect2(-position/scale,get_viewport_rect().size/scale),BG)
	if mode=="menu":
		draw_menu()
		return
	if pairs.is_empty(): return
	update_field_layout()
	var pair=pairs[view]
	var p=players[0]
	if combat_layout():
		draw_combat_screen(pair,p)
		_draw_hq_reaction_menu()
		if course_active: draw_course_hint()
		return
	if wide_prep():
		draw_wide_prep_screen(pair,p)
		_draw_hq_reaction_menu()
		if course_active: draw_course_hint()
		return
	icon("insignia",14,15,32,G)
	txt("Раунд "+str(turn),53,22,222,19,W,0,true)
	txt(("Рейтинг · сервер" if net.is_authorized() else "Нет связи · переподключение") if online_active else (("Подбор · офлайн" if ranked else "PvE · 4 участника") if not rival else ("Рейтинг" if ranked else "Дуэль")),53,40,200,12,T if online_active and net.is_authorized() else D,0)
	top_controls(true)
	var limit=C.XP_REQ.get(str(p.lv),1)
	var prep=mode=="prep"
	var duration=minf(60,27+turn*3)
	var seconds=ceili(clock) if prep else 0
	for i in 3:
		var x=12+186*i
		var col=[G,A,T][i]
		rect(x,54,180,58,P)
		icon(["coin","level","timer"][i],x+10,61,14,col)
		txt(["Монеты","Уровень","До боя" if prep else "Бой"][i],x+29,68,142,12,D,0)
		txt([str(p.coins),str(p.lv),str(seconds)+" с"][i],x+10,92,60,22,col,0,true)
		if i<2: txt((" +%d накопл."%mini(p.coins/8,3)) if not i else ("%d/%d опыта"%[p.xp,limit] if p.lv<8 else "Максимум"),x+(55 if not i else 34),94,114,12,D,0)
		bar(x+3,108,174,[p.coins/24.0,p.xp/float(limit) if p.lv<8 else 1,clock/duration if prep else seconds/35.0][i],col)
	draw_synergy_row(0,116)
	draw_synergy_row(1,146)
	var area=Rect2(left,57,-left,h-57)
	draw_ground(area)
	draw_deployment(true)
	draw_command_strip()
	draw_hq_on_field(pair[1],true)
	draw_hq_on_field(pair[0],false)
	if prep:
		var label="Разведка · раунд "+str(turn-1) if turn>1 and scouting.size() else "Разведка · нет данных"
		rect(field_x+6,grid_y+4,200,23,Color("111719dd"))
		txt(label,field_x+8,grid_y+15,196,13,D)
	if opened and prep and view==0 and (not online_active or players[0].hp>0):
		store_panel(178)
	else:
		side_info(pair,p)
	draw_bottom(p)
	if prep and tutorial and panel=="": draw_lesson()

func draw_ground(area:Rect2):
	var texture=Arena.WINTER if holiday.enabled else Arena.SUMMER
	if wide_prep() or combat_layout():
		# Keep the scenic edges visible even on unusually wide phones.
		var stage=Rect2(area.position,Vector2(405-left,area.size.y))
		canvas.draw_texture_rect(texture,stage,false)
		canvas.draw_rect(stage,Color("16233321") if holiday.enabled else Color("17171029"))
		canvas.draw_rect(Rect2(405,area.position.y,171,area.size.y),Color("131617"))
	else:
		canvas.draw_texture_rect_region(texture,area,Visuals.cover(texture,area))
		canvas.draw_rect(area,Color("11161128"))

func draw_deployment(show_grid:bool):
	var area=Rect2(field_x,grid_y,cell_w*5,row*6)
	if show_grid:
		for j in 30:
			var foe=j<15
			if foe and supply_visible(): continue
			var k=14-j if foe else j-15
			var x=field_x+j%5*cell_w
			var y=grid_y+j/5*row
			var sel=not foe and selected==k and not view
			var tint=Color(R,.10) if foe else Color(T,.09)
			var tile=Rect2(x+2,y+2,cell_w-4,row-4)
			canvas.draw_rect(tile,Color(G,.24) if sel else tint)
			canvas.draw_rect(tile,G if sel else Color(W,.32),false,2 if sel else 1)
			var pair=pairs[view]
			var u=null if online_active and foe and pair[0]==pair[1] else seen(pair[1 if foe else 0])[k]
			if u and (foe or not hidden_slot(k)): machine(u,x+cell_w*.5,y+row*.5,PI if foe else 0.0)
			elif not foe: txt("+",x,y+row*.5,cell_w,19,Color(W,.58))
			if not foe and not view and (not online_active or online_can_edit()): hot(x,y,cell_w,row,"slot",k)
			elif u: hot(x,y,cell_w,row,"inspect",u.i)
	else:
		var tl=point(Vector2(-.5,-.5))
		var tr=point(Vector2(4.5,-.5))
		var bl=point(Vector2(-.5,5.5))
		var br=point(Vector2(4.5,5.5))
		canvas.draw_dashed_line(tl,tr,Color(R,.57),1.5,7.0)
		canvas.draw_dashed_line(bl,br,Color(T,.57),1.5,7.0)
		for edge in [[tl,bl],[tr,br]]:
			var mid=edge[0].lerp(edge[1],.5)
			canvas.draw_dashed_line(edge[0],mid,Color(R,.37),1.3,7.0)
			canvas.draw_dashed_line(mid,edge[1],Color(T,.37),1.3,7.0)
	if holiday.enabled:
		if not supply_visible(): holiday.draw_tree(canvas,Vector2(area.end.x+10,area.position.y+50),64)
		holiday.draw_tree(canvas,Vector2(area.position.x-9,area.end.y+12),67)

func draw_hq_on_field(id:int,foe:bool):
	if foe and (supply_visible() or (online_active and pairs[view][0]==pairs[view][1])): return
	var pos=hq_point(foe)
	var col=R if foe else T
	var wide=combat_layout() or wide_prep()
	var size=(95.0 if foe else 106.0) if wide else 66.0
	canvas.draw_texture_rect(glow,Rect2(pos-Vector2(size*.66,size*.42),Vector2(size*1.32,size*.84)),false,Color(col,.4))
	var hp=clampi(players[id].hp,0,50)
	Arena.bunker(canvas,pos,size,col,hp/50.0)
	if wide:
		rect(pos.x+size*.54,pos.y-13,74,26,Color("10171cef"),L,4)
		txt("%d / 50"%hp,pos.x+size*.54,pos.y,74,15,col,1,true)
	draw_damage(pos,size,players[id].hp)
	if not wide:
		var a=field_x+8
		var b=field_x+cell_w*5-120
		var y=pos.y
		icon("shield",a,y-11,23,col)
		txt(names[id] if id!=0 else "Ваш штаб",a+28,y,cell_w*2-38,17,W,0,true)
		txt("%d / 50"%players[id].hp,b,y-7,112,17,W,2,true)
		bar(b+3,y+10,109,players[id].hp/50.0,col)

# A display row is never a player index. Keep local seat zero and match pairs intact.
func standings():
	var order=range(players.size())
	order.sort_custom(func(a,b):
		var hp_a=players[a].hp
		var hp_b=players[b].hp
		if hp_a!=hp_b: return hp_a>hp_b
		if online_active and online_global.size()==players.size(): return online_global[a]<online_global[b]
		return a<b)
	return order

func standing_number(seat):
	if players[seat].hp<=0: return "–"
	return str(1+players.filter(func(p):return p.hp>players[seat].hp).size())

func matchup_order():
	var order=[]
	for group in matchup_groups(): order.append_array(group.seats)
	return order

func draw_command_strip():
	var gap=5
	var w=(-left-18-gap*(names.size()-1))/names.size()
	var order=matchup_order()
	for row_idx in order.size():
		var i=order[row_idx]
		var idx=-1
		for j in pairs.size():
			if i in pairs[j]: idx=j; break
		var x=left+9+row_idx*(w+gap)
		var hp=players[i].hp
		var watched=idx==view
		var accent=G if idx==0 else A
		rect(x,5,w,48,P,accent if watched else L,6)
		if idx>=0: canvas.draw_rect(Rect2(x+3,5,w-6,3),accent)
		txt(standing_number(i)+"   "+names[i],x+7,17,w-14,15,T if i==0 else W,0,true)
		var status=str(hp)+"/50" if hp else "Выбыл"
		if hp>0 and i!=0 and idx>=0 and 0 in pairs[idx]: status="Соперник · "+status
		txt(status,x+7,34,w-14,13,R if hp==0 else D,0)
		bar(x+7,44,w-14,hp/50.0,T if i==0 else R)
		if hp>0 and idx>=0: hot(x,5,w,48,"watch",idx)
		if upgrade_time.size()>i and upgrade_time[i]>0:
			canvas.draw_rect(Rect2(x,5,w,48),Color(G,.6),false,2)

func draw_combat_header(pair):
	var full=576-left
	var middle=left+full*.532
	var group=clampf(full*.17,196,246)
	var prep=wide_prep()
	rect(left,0,full,57,Color("141618"),Z,0)
	canvas.draw_line(Vector2(left,56),Vector2(576,56),Color("665434"),1)
	var offset=100 if online_active and net.supports_chat else 52
	if offset==52: icon("insignia",left+14,11,30,G)
	if prep:
		var player=players[0]
		txt("РАУНД %d"%turn,left+offset,18,205,19,W,0,true)
		txt("%d мон. · ур. %d · %d опыта"%[player.coins,player.lv,player.xp],left+offset,40,232,14,G,0,true)
	elif offset==100:
		txt("РАУНД %d"%turn,left+offset,29,175,19,W,0,true)
	else:
		canvas.draw_texture_rect(art.wordmark,Rect2(left+51,19,139,19),false)
		canvas.draw_line(Vector2(left+205,13),Vector2(left+205,44),L,1)
		txt("РАУНД %d"%turn,left+220,29,101,17,W,0,true)
	for j in 2:
		var id=pair[j]
		var col=T if !j else R
		var x=middle-83-group if !j else middle+83
		if j==1 and online_active and pair[0]==pair[1]:
			txt("Пропуск раунда",x,28,group,16,D)
			continue
		icon("shield",x,12,30,col)
		var hp=clampi(int(players[id].hp),0,50)
		txt(names[id] if id!=0 else "Ваш штаб",x+37,16,group-112,14,col,0,true)
		txt("%d / 50"%hp,x+group-78,16,70,16,W,2,true)
		var segment=(group-45)/10.0
		for k in 10:
			var xx=x+37+k*segment
			canvas.draw_rect(Rect2(xx,34,segment-2,7),Color("373b3a"))
			var amount=clampf((hp-5*k)/5.0,0.0,1.0)
			if amount>0: canvas.draw_rect(Rect2(xx,34,(segment-2)*amount,7),col)
	if prep:
		txt("ПОДГОТОВКА",middle-79,17,158,17,G,1,true)
		txt("%d с"%ceili(clock),middle-76,39,152,19,W,1,true)
	else:
		var phase_label="БОЙ" if mode=="battle" else "ИТОГ"
		if view<strikes.size() and strikes[view]>0: phase_label="ШТАБ"
		txt(phase_label,middle-52,28,104,26,G,1,true)
		for edge in [-1,1]:
			for i in 2:
				var pos=Vector2(middle+edge*59+i*7,28)
				canvas.draw_line(pos+Vector2(-4,8),pos+Vector2(4,-8),Color("ac8040"),4,true)
	rect(516,6,49,45,P,L)
	icon("pause",528,15,26,W)
	hot(516,6,49,45,"options")
	rect(458,6,49,45,P,L)
	icon("help",470,16,24,D)
	hot(458,6,49,45,"panel","help")

func combat_synergy(side:int,x:float,y:float,w:float):
	var state=synergy_side(side)
	var target="syn" if side==0 else "enemy_syn"
	var accent=T if side==0 else R
	var present=state.entries.filter(func(e):return e.count>0)
	var label="Ваши синергии" if state.id==0 else ("Противник" if side==1 else "Взвод")
	var ht=32+maxi(1,ceili(float(present.size())/3))*30
	rect(x,y,w,ht,Color("171b1dea"),L,6)
	txt(label+" ›",x+8,y+15,w-16,14,accent,0,true)
	if present.is_empty(): txt("Нет" if state.known else ("Нет соперника" if state.unavailable else "Нет разведданных"),x+8,y+39,w-16,13,D,0)
	for k in present.size(): synergy_badge(present[k],x+6+(k%3)*((w-12)/3),y+29+(k/3)*30,(w-16)/3,25)
	hot(x,y,w,ht,"panel",target)
	return ht

# Preserve simulation order and the actual watch index even with a bye,
# a surrendered seat, or a spectator whose own field isn't at index zero.
func matchup_groups():
	var groups=[]
	var shown=[]
	for j in pairs.size():
		var pair=pairs[j]
		if pair[0]==pair[1]: continue
		var seats=[pair[0],pair[1]]
		if seats[1]==0: seats.reverse()
		groups.append({"seats":seats,"field":j})
		shown.append_array(seats)
	var rest=[]
	for i in standings():
		if not i in shown: rest.append(i)
	for start_idx in range(0,rest.size(),2):
		var seats=rest.slice(start_idx,start_idx+2)
		var fallback=pairs.find([0,0]) if 0 in seats else -1
		groups.append({"seats":seats,"field":fallback})
	groups.sort_custom(func(a,b):return 0 in a.seats and not 0 in b.seats)
	return groups

func matchup_label(group):
	var idx=group.field
	if idx<0 or pairs[idx][0]==pairs[idx][1]:
		return "Пропуск раунда" if group.seats.any(func(i):return players[i].hp>0) else "Выбыли"
	var own=0 in group.seats
	if mode=="prep":
		return "Ваш соперник" if own else "Другая пара"
	if mode!="battle" or (idx<strikes.size() and strikes[idx]==0): return "Бой завершён"
	if idx<strikes.size() and strikes[idx]>0: return "Обстрел штаба"
	return "Ваш бой" if own else "Другой бой"

func draw_matchups(x,w):
	var groups=matchup_groups()
	for k in groups.size():
		var group=groups[k]
		var y=65+k*108
		var idx=group.field
		var watching=idx>=0 and idx==view
		var own=0 in group.seats
		var actual=idx>=0 and pairs[idx][0]!=pairs[idx][1]
		var accent=G if own else A
		rect(x,y,w,103,Color("1a2226f8"),accent if watching else L,6)
		rect(x+2,y+2,w-4,22,Color("453823") if own else Color("273843"),Z,4)
		txt(matchup_label(group),x+6,y+13,w-12,13,accent,1,true)
		for j in group.seats.size():
			var i=group.seats[j]
			var cy=y+38+j*44
			var hp=players[i].hp
			var ghost=not online_active and actual and hp<=0 and mode in ["prep","battle"]
			var tone=D if hp<=0 else (T if i==0 else (R if own else W))
			var label=names[i].trim_suffix(" · Бот")
			var ready=wide_prep() and online_active and hp>0 and players[i].get("ready",false)
			if ready: icon("check",x+5,cy-8,16,T)
			else: txt(standing_number(i),x+4,cy,18,14,D,1,true)
			txt(leaderboard_nick(label,87,true,15),x+25,cy,87,15,tone,0,true)
			txt(str(hp) if hp>0 else ("Тень" if ghost else "Вне"),x+w-43,cy,35,13,tone,2,true)
			bar(x+25,cy+12,w-34,hp/50.,T if i==0 else R)
			# The sticker has its own lane, aligned to the sender's row.
			if reaction_marks.has(i) and mode in ["prep","battle","result"] and not tutorial and not course_active:
				_draw_live_reaction(i,_reaction_lane_point(x,cy),REACTION_LANE_SIZE)
			if wide_prep() and upgrade_time.size()>i and upgrade_time[i]>0 and hp>0:
				var event=advances[i]
				var caption="Ур. %d"%players[i].lv if event.level else ("★3" if event.three else "★2")
				rect(x+w-56,cy-10,52,21,BG,G,3)
				txt(caption,x+w-56,cy,52,13,G,1,true)
		if actual:
			canvas.draw_line(Vector2(x+13,y+49),Vector2(x+13,y+71),accent,1.3)
			canvas.draw_circle(Vector2(x+13,y+60),3.0,accent)
		if idx>=0: hot(x,y,w,103,"watch",idx)

func draw_wide_sidebar():
	var x=MATCHUP_X
	var w=155.0
	draw_matchups(x,w)
	var sy=72+names.size()*54
	sy+=combat_synergy(0,x,sy,w)+6
	sy+=combat_synergy(1,x,sy,w)+6
	if wide_prep() and career.best!="":
		btn(x,527,w,46,"Отчёт · "+str(career.number),"career_report",0,false,"",16)
	if sy+38<h-97 and (not wide_prep() or career.best=="" or sy<485):
		var note="Разведка · раунд %d"%(turn-1) if turn>1 else "Нет разведданных"
		if supply_visible(): note="Разведка под магазином" if turn>1 else "Первый раунд"
		if not wide_prep():
			note="Дуэль" if fields.size()==1 else ("Вторая пара: итог" if strikes[1-view]==0 else "Вторая пара: бой")
		txt(note,x,sy+18,w,14,D)

func fronts_label(active):
	var labels=[]
	for key in C.NATIONS:
		if (key in armies)==active: labels.append(C.NATIONS[key].name)
	return ("В бою  " if active else "В бане  ")+" · ".join(labels)

func draw_supply(p):
	# A floating shop occupies the scouting area only. Own cells never move.
	var x=left+14
	var w=SUPPLY_RIGHT-x
	var y=66
	var card_w=(w-219)/5.0
	rect(x,y,w,240,Color("14181af9"),Color("67604d"),7)
	txt("МАГАЗИН",x+15,y+14,128,15,W,0,true)
	for j in armies.size(): icon(armies[j],x+17+j*32,y+22,23)
	hot(x+10,y+4,128,42,"panel","syn")
	icon("coin",x+148,y+11,25,G)
	txt(str(p.coins),x+180,y+24,50,21,G,0,true)
	if turn==1 and not course_active:
		txt(fronts_label(true),x+228,y+13,w-407,14,T,0,true)
		txt(fronts_label(false),x+228,y+34,w-407,13,D,0)
	else:
		txt("Доход от запаса +%d"%mini(p.coins/8,3),x+230,y+24,202,15,D,0)
		var level="Ур. %d · %d/%d опыта"%[p.lv,p.xp,C.XP_REQ.get(str(p.lv),0)] if p.lv<8 else "Ур. 8 · максимум"
		txt(level,x+441,y+24,w-630,15,A,0,true)
	btn(x+w-174,y+5,111,38,"Шансы","panel","odds",false,"",15)
	small("store_close",x+w-50,y+5,"close")
	for k in 5:
		var i=shop[k]
		var xx=x+12+k*card_w
		var cw=card_w-7
		var yy=y+49
		if i<0:
			rect(xx,yy,cw,179,Color("1b2020"),L,6)
			icon("check",xx+cw*.5-17,yy+58,34,T)
			txt("Куплено",xx,yy+113,cw,15,D)
			continue
		var d=C.roster[i]
		var col=RARITY[d.cost]
		rect(xx,yy,cw,179,BG.lerp(col,.1),col.darkened(.25),6)
		canvas.draw_texture_rect(glow,Rect2(xx+3,yy+2,cw-6,124),false,Color(col,.86))
		icon(d.nation,xx+7,yy+6,25,W)
		icon("coin",xx+cw-48,yy+7,19,G)
		txt(d.cost,xx+cw-28,yy+17,21,17,G if p.coins>=d.cost else R,1,true)
		draw_armour(i,Vector2(xx+cw*.5,yy+68),89,.24,1,0)
		if p.slots.count({"i":i,"star":1})>=2: stars(2,xx+cw-13,yy+104)
		txt(d.name,xx+4,yy+123,cw-8,19,W,1,true)
		Syn.draw_symbol(canvas,d.role,xx+8,yy+132,19,W)
		txt(C.ROLES[d.role].name,xx+29,yy+142,cw-53,13,D)
		if d.spirit: Syn.draw_symbol(canvas,"spirit",xx+cw-23,yy+132,18,G)
		var tag=shop_tag(p,i)
		txt(tag if tag!="" else TIERS[d.cost],xx+4,yy+163,cw-8,13,T if tag!="" else col,1,true)
		hot(xx,yy,cw,179,"buy",k)
	for j in 3: shop_action(j,x+w-191,y+49+j*62,55)

func draw_wide_prep_screen(pair,p):
	draw_ground(Rect2(left,57,576-left,h-154))
	draw_deployment(true)
	draw_prediction()
	draw_hq_on_field(pair[1],true)
	draw_hq_on_field(pair[0],false)
	draw_combat_header(pair)
	draw_wide_sidebar()
	if supply_visible(): draw_supply(p)
	var y=h-97
	rect(left,y,576-left,97,BG)
	var n=8-p.slots.slice(15).count(null)
	txt("РЕЗЕРВ %d/8     ВЗВОД %d/%d"%[n,count_field(p),p.lv],left+14,y+11,300,13,D,0,true)
	var editable=not view and (not online_active or online_can_edit())
	for j in 8:
		var r=slot_rect(15+j)
		var u=p.slots[15+j]
		rect(r.position.x,r.position.y,r.size.x,r.size.y,P,G if selected==15+j else (RARITY[C.roster[u.i].cost] if u else L),6)
		if u and not hidden_slot(15+j):
			draw_armour(u.i,Vector2(r.get_center().x,r.position.y+26),42,.16,u.star,pair[0])
			stars(u.star,r.end.x-11,r.position.y+10)
			txt(C.roster[u.i].name,r.position.x+2,r.end.y-10,r.size.x-4,10)
		else: txt("+",r.position.x,r.get_center().y,r.size.x,17,L)
		if editable: hot(r.position.x,r.position.y,r.size.x,r.size.y,"slot",15+j)
	var x=slot_rect(22).end.x+14
	var ww=566-x
	if view:
		btn(x,y+21,ww,64,"Вернуться на своё поле","watch",0,true,"arrow",18)
	elif editable:
		if selected>=0 and p.slots[selected]:
			txt("Выберите клетку",x,y+11,ww-82,13,T,0)
			btn(566-79,y+1,79,22,"Отмена","cancel_move",0,false,"",12)
		btn(x,y+25,ww*.51-4,60,"Скрыть магазин" if supply_visible() else "Магазин","store_close" if supply_visible() else "store_open",0,false,"down" if supply_visible() else "box",18)
		btn(x+ww*.51,y+25,ww*.49,60,"Готов" if online_active else "В бой","battle",0,true,"cross",19)
	else:
		var status="Штаб разрушен" if p.hp<=0 else ("Переподключение" if not net.is_authorized() else ("Вы готовы · ожидание" if p.get("ready",false) else "Подготовка завершена"))
		txt(status,x,y+50,ww,18,T,1,true)

func draw_combat_screen(pair,p):
	var y=h-84
	draw_ground(Rect2(left,57,576-left,y-57))
	draw_deployment(false)
	draw_hq_on_field(pair[1],true)
	draw_hq_on_field(pair[0],false)
	draw_combat_header(pair)
	draw_wide_sidebar()
	rect(left,y,576-left,84,Color("141618"),Z,0)
	canvas.draw_line(Vector2(left,y),Vector2(576,y),Color("675a43"))
	var units=seen(pair[0]).slice(0,15).filter(func(u):return u!=null)
	var title="Ваш взвод" if pair[0]==0 else names[pair[0]]
	icon("main",left+17,y+23,37,T)
	txt("%s  %d/%d"%[title,units.size(),players[pair[0]].lv],left+64,y+30,183,19,W,0,true)
	var skill=""
	if view<fields.size() and not (fields[view] is Dictionary): skill=fields[view].last_skill
	var stage="Идёт бой" if mode=="battle" else "Итоги раунда"
	if view<strikes.size() and strikes[view]>0: stage="Обстрел штаба"
	elif view<strikes.size() and strikes[view]==0: stage="Бой завершён"
	if pair[0]!=0:
		stage="Пропуск • чужой бой" if online_active and online_bye else "Наблюдение"
		skill=""
	if online_active and mode=="battle":
		if online_reconnecting: stage="Восстанавливаем связь…"
		elif strikes[view]==0 and strikes.any(func(s):return s!=0): stage="Ждём другую пару"
	txt(skill if skill!="" and stage=="Идёт бой" else stage,left+64,y+56,185,14,T,0)
	var start=left+260
	var step=minf(137.0,(403-start)/maxi(1,units.size()))
	for k in units.size():
		var u=units[k]
		var xx=start+k*step
		var cw=step-6
		rect(xx,y+9,cw,66,Color("222728"),Color("4a5354"),6)
		var wide=cw>=105
		draw_armour(u.i,Vector2(xx+cw*(.28 if wide else .45),y+36),49 if wide else 42,.25,u.star,pair[0])
		stars(u.star,xx+cw-11,y+20)
		txt(C.roster[u.i].name,xx+4,y+62,cw-8,13,W,2 if wide else 1,true)
		hot(xx,y+9,cw,66,"squad_card",[u.i,u.star])
	if view: btn(417,y+13,149,58,"Своё поле","watch",0,false,"arrow",16)
	else:
		rect(417,y+13,149,58,Color("1b1e20"),L,6)
		icon("lock",429,y+30,23,D)
		txt("Магазин",457,y+32,100,17,D,1,true)
		txt("После боя",457,y+53,100,13,D)

# 0 is the lower side of the viewed battlefield; 1 is its opponent.
# Use the same scouted board as the field and the enemy composition popup.
func synergy_side(side):
	var pair=pairs[view]
	var id=pair[side]
	var unavailable=online_active and side==1 and pair[0]==pair[1]
	var known=not unavailable and (mode!="prep" or id==0 or turn>1)
	var board=seen(id) if known else []
	return {"id":id,"known":known,"unavailable":unavailable,"board":board,"entries":Syn.entries(board)}

func synergy_badge(data,x,y,w,ht):
	var active=data.level>0
	var color=G if active else D
	rect(x,y,w,ht,Color("443723") if active else Color("22282a"),G if active else L,6)
	Syn.draw_symbol(canvas,data.id,x+3,y+3,ht-6,color,1.0 if active else .72)
	txt(data.count,x+ht-1,y+ht*.5,w-ht-1,15,color,1,true)
	# A small segment lights up for each unlocked threshold.
	for i in data.level:
		canvas.draw_rect(Rect2(x+ht+i*4,y+ht-4,3,2),G)

func draw_synergy_row(side,y):
	var state=synergy_side(side)
	var target="syn" if side==0 else "enemy_syn"
	var accent=T if side==0 else R
	var label=("Взвод %d/%d"%[count_field(players[0]),players[0].lv] if state.id==0 else names[state.id]) if side==0 else ("Противник" if view==0 else names[state.id])
	rect(12,y,132,27,BG.lerp(accent,.13),Z,6)
	txt(label+" ›",17,y+13,122,14,accent,0,true)
	hot(12,y,552,28,"panel",target)
	if not state.known:
		txt("Пропуск раунда" if state.unavailable else "Нет данных разведки",154,y+13,405,14,D,0)
		return
	var present=state.entries.filter(func(e):return e.count>0)
	if present.is_empty():
		txt("Нет техники на поле",154,y+13,405,14,D,0)
		return
	for i in present.size():
		synergy_badge(present[i],150+46*i,y,43,27)

func unit_symbols(d,x,y,size,gap=2):
	Syn.draw_symbol(canvas,d.nation,x,y,size,W)
	Syn.draw_symbol(canvas,d.role,x+size+gap,y,size,W)
	if d.spirit: Syn.draw_symbol(canvas,"spirit",x+2*(size+gap),y,size,G)

func synergy_details(side):
	var state=synergy_side(side)
	var title=("Ваш взвод" if state.id==0 else names[state.id])
	var timing=" • Разведка раунда %d"%(turn-1) if mode=="prep" and state.id!=0 and state.known else ""
	if not state.known: timing=" • Нет данных" if not state.unavailable else " • Пропуск"
	txt(title+timing,60,195,456,17,T if side==0 else R,0,true)
	if not state.known:
		lines("Состав пока неизвестен. Синергии появятся, когда станет доступна разведка или начнётся бой.",60,237,456,17)
	else:
		var y=221
		for e in state.entries:
			if e.id in C.NATIONS and e.id not in armies: continue
			var d=e.data
			var active=e.level>0
			var c=G if active else D
			rect(60,y,456,47,Color("302a20") if active else BG,G if active else Z,7)
			Syn.draw_symbol(canvas,e.id,66,y+8,31,c,1.0 if active else .72)
			txt(d.name+"  ·  "+str(e.count),105,y+13,195,15,c,0,true)
			var steps=[]
			for i in d.threshold.size(): steps.append("%d → %d%%"%[d.threshold[i],roundi(d.values[i]*100)])
			if d.has("combined") and d.combined>d.values[2]: steps.append("6+2 → %d%%"%roundi(d.combined*100))
			txt("  |  ".join(steps),105,y+34,230,12,D,0)
			txt(d.text,309,y+13,198,13,W,2)
			txt("+%d%% активно"%roundi(e.value*100) if active else "Нужно ещё %d"%(d.threshold[0]-e.count),337,y+34,170,13,c,2,true)
			y+=49
		txt(fronts_label(false),60,678,456,14,D,0)
	btn(60,700,221,48,"Синергии противника" if side==0 else "Синергии взвода","panel","enemy_syn" if side==0 else "syn")
	btn(291,700,225,48,"Состав противника","panel","enemy",side==1)

func side_info(pair,p):
	rect(12,178,552,302,Color("181d1e"),L,12)
	txt("Автобой" if mode=="battle" else "Состав пары",28,205,520,20,W,0,true)
	for j in 2:
		var id=pair[1-j]
		var y=229+j*95
		txt(names[id]+("   /   прошлый раунд" if mode=="prep" and id and turn>1 else ""),28,y,510,15,R if not j else T,0,true)
		var team=[] if online_active and j==0 and pair[0]==pair[1] else seen(id).slice(0,15).filter(func(u):return u!=null)
		for k in team.size():
			var u=team[k]
			var x=28+k*65
			draw_armour(u.i,Vector2(x+31,y+38),45,.25,u.star,id)
			txt(C.roster[u.i].name,x,y+67,63,12,W)
			stars(u.star,x+52,y+20)
			hot(x,y+11,64,68,"inspect",u.i)
	if mode=="battle":
		txt("Завершён" if strikes[view]==0 else "Сражение",25,449,526,17,G)
	elif view: txt("Наблюдение за соседней парой",25,449,526,16,D)
	elif tutorial: txt("Перетащите машину из резерва на свою половину",25,449,526,16,T)
	else: txt("Три одинаковые машины объединяются",25,449,526,16,D)

func draw_menu():
	var width=-left
	if holiday.enabled:
		var area=Rect2(left,0,width,h)
		draw_texture_rect_region(holiday.hero,area,holiday.cover_rect(holiday.hero,area,.43))
	else:
		var ratio=maxf(width/650,h/1155)
		var crop=Vector2(width,h)/ratio
		draw_texture_rect_region(art.hero,Rect2(left,0,width,h),Rect2(Vector2(0,(1155-crop.y)*.55),crop))
	draw_rect(Rect2(left,0,width,h),Color("11161630"))
	if panel=="identify": return
	var px=left+24
	rect(px,20,344,72,Color("141a1def"),Color("736042"),7)
	rect(px+10,30,52,52,Color("322a20"),Color("806533"),6)
	icon("insignia",px+16,36,40,G)
	txt("МОЙ ПРОФИЛЬ",px+77,41,220,13,G,0,true)
	txt(leaderboard_nick(profile.me.name,221,true),px+77,66,221,21,W,0,true)
	txt("›",px+306,54,30,30,G,1,true)
	hot(px,20,344,72,"panel","account")
	if updates.enabled and not updates.offers().is_empty():
		btn(-224,h-70,200,48,"Обновить игру","update_show",0,true,"",17)
	else:
		txt("NATIVE  "+_installed_version(),left+346,h-46,width-370,15,W,2,true)
	top_controls(false)
	var bx=320
	rect(bx,2,63,50,Color("3b3020") if inbox_unread else Color("212729"),G if inbox_unread else L,12)
	draw_bell(bx+19,12,25,G if inbox_unread else W)
	if inbox_unread:
		rect(bx+39,2,27,23,R,Z,7)
		txt(str(mini(99,inbox_unread)),bx+39,13,27,12,W,1,true)
	hot(bx-2,1,67,52,"panel","notifications")
	draw_texture_rect(art.wordmark,Rect2(33,78,510,71),false,Color("fff9e9"))
	txt("ТАКТИЧЕСКИЙ АВТОБАТЛЕР",10,184,556,17,G,1,true)
	if holiday.enabled: txt("НОВОГОДНИЙ ПОЛИГОН  •  ДО 11 ЯНВАРЯ",10,218,556,15,T,1,true)
	# The ranked mode is the primary call to action; local saves stay visible.
	rect(44,268,488,92,Color("3b3020"),G,10)
	rect(45,269,5,90,G,Z,3)
	rect(60,283,66,62,Color("211d16"),Color("78623c"),8)
	icon("trophy",69,290,48,G)
	txt("Рейтинговая игра",141,297,282,24,G,0,true)
	txt("4 участника · серверный рейтинг",141,329,272,15,W,0)
	rect(438,292,78,43,G,Z,7)
	txt("Играть",438,313,78,15,BG,1,true)
	hot(44,268,488,92,"panel","rank")
	if FileAccess.file_exists(SAVE):
		btn(44,373,238,59,"Продолжить","resume",0,false,"cross",19)
		btn(294,373,238,59,"Новая игра","new",0,false,"insignia",18)
	else: btn(44,373,488,59,"Офлайн-режим","new",0,false,"insignia",20)
	btn(44,444,238,56,"Друзья"+(" •" if net.party_state.get("invite") is Dictionary or not friend_unread.is_empty() or not contacts.get("incoming",[]).is_empty() else ""),"panel","friends",false,"friends",18)
	btn(294,444,238,56,"Топ-50 игроков","panel","leaderboard",false,"trophy",18)
	btn(44,512,488,56,"База знаний","panel","library",false,"book",20)
	btn(44,580,488,56,"Курс молодого бойца","career_course",0,false,"school",19)
	btn(px,104,344,52,"Ангар   ·   "+career.rank_name(),"career_tab",0,false,"box",16)
	btn(left+24,h-70,minf(310,width-48),48,"Канал игры в MAX","max_channel",0,false,"link",17)
	if not inbox_toast.is_empty() and panel=="":
		var tx=left+24
		rect(tx,169,minf(344,width-48),104,Color("17292d"),T,8)
		txt("НОВОЕ УВЕДОМЛЕНИЕ",tx+15,192,300,14,T,0,true)
		txt(leaderboard_nick(inbox_toast.get("title",""),300,true),tx+15,225,310,19,W,0,true)
		txt("Открыть центр уведомлений  ›",tx+15,253,310,14,G,0)
		hot(tx,169,minf(344,width-48),104,"panel","notifications")

func machine(u,x,y,angle,moving=false):
	var d=C.roster[u.i]
	var pos=Vector2(x,y)
	if moving:
		var team=R if u.side==1 else T
		var size=Arena.size_at(u.p.y)*(.74 if u.aux else 1.0)
		canvas.draw_texture_rect(glow,Rect2(pos-Vector2(size*.66,size*.42),Vector2(size*1.45,size*1.14)),false,Color(0,0,0,.7))
		draw_armour(u.i,pos,size,angle,u.star,pairs[view][u.side])
		var bw=50.0 if u.aux else 56.0
		var yy=maxf(138.0,y-size*.52-9)
		rect(x-bw*.5-2,yy-2,bw+4,12,Color("101112ee"),Z,2)
		bar(x-bw*.5,yy,bw,u.hp/maxf(1.0,u.maxhp),team)
		canvas.draw_rect(Rect2(x-bw*.5,yy+6,bw*clampf(u.rage/100.0,0,1),2),G)
		stars(u.star,x-bw*.5+7+(u.star-1)*13,yy-10)
		return
	var prep_size=minf(76.0,row*1.04)
	var offset=minf(45.0,cell_w*.5-10)
	draw_armour(u.i,Vector2(x,y-6),prep_size*.87,angle,u.star,pairs[view][int(angle!=0)])
	for j in (3 if d.spirit else 2):
		Syn.draw_symbol(canvas,[d.nation,d.role,"spirit"][j],x-offset-7,y-row*.42+j*15,14,G if j==2 else W)
	for j in u.star:
		icon("star",x+offset-8,y-row*.42+j*15,15,G)
	var label_y=y+row*.5-16
	rect(x-37,label_y,74,16,Color("101415dc"),Z,4)
	txt(d.name,x-36,label_y+8,72,12,W,1,true)

func store_panel(top):
	var end=480
	var cy=top+36
	var ht=end-cy-94
	rect(12,top,552,end-top,Color("181d1e"),L,4)
	txt("Магазин",20,top+18,102,16,W,0,true)
	txt(fronts_label(true),121,top+18,301,13,T)
	hot(118,top,300,35,"panel","syn")
	txt("Шансы  ›",433,top+18,80,14,D)
	hot(430,top,80,35,"panel","odds")
	icon("close",531,top+9,20)
	hot(517,top,46,35,"store_close")
	for k in 5:
		var i=shop[k]
		var x=20+k*108
		if i<0:
			rect(x,cy,103,ht,BG,L)
			icon("cross",x+40,cy+ht*.42-11,23,T)
			txt("Куплено",x,cy+ht*.61,103,12,D)
			continue
		var d=C.roster[i]
		var col=RARITY[d.cost]
		rect(x,cy,103,ht,BG.lerp(col,.1),col)
		draw_texture_rect(glow,Rect2(x+2,cy+2,99,ht-4),false,col)
		rect(x+7,cy+ht-3,89,3,col,Z,1)
		Syn.draw_symbol(canvas,d.nation,x+4,cy+3,20,W)
		txt(C.NATIONS[d.nation].short,x+25,cy+13,43,10,W,0)
		txt(d.cost,x+68,cy+13,15,13,G if players[0].coins>=d.cost else R)
		icon("coin",x+85,cy+6,14,G)
		Arena.tank(canvas,i,Vector2(x+52,cy+ht*.5-15),minf(84,ht-68),.18)
		if players[0].slots.count({"i":i,"star":1})>=2: stars(2,x+91,cy+ht-66)
		txt(d.name,x+3,cy+ht-46,97,16,W,1,true)
		Syn.draw_symbol(canvas,d.role,x+5,cy+ht-37,18,W)
		txt(C.ROLES[d.role].name,x+25,cy+ht-28,58 if d.spirit else 73,12,D,0)
		if d.spirit: Syn.draw_symbol(canvas,"spirit",x+83,cy+ht-37,17,G)
		txt(TIERS[d.cost],x+3,cy+ht-13,97,11,col,1,true)
		if not online_active or online_can_edit(): hot(x,cy,103,ht,"buy",k)
	for j in 3: shop_action(j,20+j*181,end-86)

func shop_action(j,x,y,height=78):
	var key=SHOP_KEYS[j]
	var down=pressed_shop==key
	var t=pulse_time/PULSE if pulse_key==key else 0.0
	var strength=1.0 if down else t*t
	var accent=[T,A,Color("92dfff")][j]
	if t>0 and not pulse_ok: accent=R
	var fixed=j==2 and frozen
	var inset=3.0*strength
	var cy=y+height*.5+inset*.5
	var fill=Color("364b4b") if fixed else Color("292f30")
	var stroke=accent if fixed else Color("555e5b")
	# The hit area stays fixed during the press animation.
	if not online_active or online_can_edit(): hot(x,y-3,175,height+6,key)
	rect(x+inset,y+inset,175-2*inset,height-inset,fill.lerp(accent,.24*strength),stroke.lerp(accent,strength),11)
	var center=Vector2(x+26+inset,cy)
	var rotation=TAU*(1-t) if t>0 and j==0 and pulse_ok else 0.0
	var zoom=1.0+.16*sin(t*PI)
	canvas.draw_set_transform(center,rotation,Vector2.ONE*zoom)
	icon(["refresh","level","freeze"][j],-15,-15,30,accent)
	canvas.draw_set_transform(Vector2.ZERO)
	txt(["Обновить","+2 опыта","Разморозить" if fixed else "Заморозить"][j],x+48,cy-11,121,18,W,0,true)
	if j<2:
		icon("coin",x+49,cy+3,16,G)
		var cost=2+j
		txt(str(cost)+" мон.",x+71,cy+12,88,16,G if players[0].coins>=cost else R,0,true)
	else: txt("Сохранено" if fixed else "Бесплатно",x+48,cy+12,120,15,accent,0)

func draw_bottom(p):
	var n=8-p.slots.slice(15).count(null)
	txt("Резерв  %d/8"%n,12,h-169,170,13,D,0,true)
	for j in 8:
		var x=12+j*69.5
		var u=p.slots[15+j]
		rect(x,h-155,65,60,P if u else Color("1b2022"),G if selected==15+j else (RARITY[C.roster[u.i].cost] if u else L))
		if u and not hidden_slot(15+j):
			draw_armour(u.i,Vector2(x+32,h-130),42,.1,u.star,0)
			stars(u.star,x+56,h-146)
			txt(C.roster[u.i].name,x+2,h-103,61,11)
			var d=C.roster[u.i]
			Syn.draw_symbol(canvas,d.nation,x+2,h-152,14,W)
			Syn.draw_symbol(canvas,d.role,x+2,h-136,14,W)
			if d.spirit: Syn.draw_symbol(canvas,"spirit",x+48,h-132,13,G)
		else: txt("+",x,h-125,65,17,L)
		if mode=="prep" and not view and (not online_active or online_can_edit()): hot(x,h-155,65,60,"slot",15+j)
	if mode=="battle":
		txt(fields[view].last_skill,12,h-81,552,14,G)
		var status="Идёт бой"
		if strikes[view]>0: status="Обстрел штаба" if fields[view].traces.is_empty() else "Последние попадания"
		elif strikes[view]==0: status="Бой завершён"
		elif view<strike_delays.size() and strike_delays[view]>0: status="Последние попадания"
		rect(12,h-66,552,55,P,L,11)
		txt(status,24,h-39,227,17,T,0,true)
		if fields.size()==2:
			var j=1-view
			var other="Вторая пара завершила бой" if strikes[j]==0 else ("Вторая пара атакует штаб" if strikes[j]>0 else "На соседнем поле идёт бой")
			txt(other,247,h-39,300,15,D,2)
		else: txt("Дуэль",257,h-39,290,16,D,2)

	elif view:
		btn(12,h-66,552,55,"Вернуться на своё поле","watch",0,true)
	elif mode=="prep":
		if online_active and (players[0].ready or players[0].hp<=0 or not net.is_authorized()):
			var label="Связь потеряна · переподключение" if not net.is_authorized() else ("Штаб разрушен · наблюдение" if players[0].hp<=0 else "Вы готовы · ожидаем остальных")
			rect(12,h-66,552,55,P,L,11)
			txt(label,24,h-39,528,17,T,1,true)
			return
		var hint="Нажмите на машину для просмотра или перетащите её"
		if selected>=0 and p.slots[selected] and not tutorial:
			btn(12,h-96,332,29,"Выберите клетку для перемещения","noop",0,false,"",13)
			btn(352,h-96,212,29,"Отмена","cancel_move",0,false,"",13)
			hint=""
		if tutorial:
			hint=["Купите Т-55","Купите БМП-1","Синергия активна. В бой!"][mini(2,count_field(p))]
			if selected>=15 or p.slots.slice(15).count(null)<8: hint="Выберите машину и свободную клетку"
			txt("Обучение",422,h-80,140,13,G)
		txt(hint,12,h-81,407 if tutorial else 552,13,T if tutorial else D)
		btn(12,h-66,240,55,"Закрыть магазин" if opened else "Открыть магазин","store_close" if opened else "store_open",0,false,"down" if opened else "box",17)
		btn(261,h-66,303,55,"Готов" if online_active else "В бой","battle",0,true,"cross",18)

func point(p):
	return Arena.project(p,Vector2(field_x,grid_y),Vector2(cell_w,row))

func screen_heading(p,angle):
	var axis=Vector2.UP.rotated(angle)
	return point(p).direction_to(point(p+axis*.05)).angle()+PI*.5

func vehicle_dust(u,pos,t):
	var movement=point(u.p)-point(u.old)
	if movement.length_squared()<.3: return
	var dir=movement.normalized()
	var rear=pos-dir*21
	var color=Color("d4dfe8") if holiday.enabled else Color("bd9970")
	var stamp=fposmod((u.p.x+u.p.y)*5+t,1.0)
	for sign_side in [-1,1]:
		var edge=rear+dir.orthogonal()*sign_side*14
		canvas.draw_line(edge,edge-dir*20,Color("19171542"),4,true)
		var trail=edge-dir*(9+stamp*11)
		Visuals.effect(canvas,2,trail,(27+stamp*12)*(1.35 if C.roster[u.i].role=="heavy" else .85),.29,sign_side*stamp,color)

func draw_motion():
	if mode in ["prep","battle"] and panel=="": draw_upgrades()
	if mode=="prep" and panel=="":
		if tutorial: highlight_lesson()
		if not view: draw_drag()
	if not combat_layout() or view>=fields.size(): return
	canvas=overlay
	var sim=fields[view]
	# A resumed local result contains only the outcome, without a replay.
	if sim is Dictionary: return
	# A finished simulation must not repeatedly interpolate the last movement step.
	var t=1.0 if sim.result!=null else clampf(elapsed*10,0,1)
	# Burnt wrecks and dissipating smoke are purely cosmetic, not obstacles.
	for u in sim.units:
		if u.hp>0: continue
		var pos=point(u.p)
		var age=maxf(0.0,sim.time-u.get("down_at",sim.time))
		if sim.result!=null and view<strikes.size():
			age+=maxf(0.0,SALVO_DELAY-strike_delays[view])
			if strikes[view]>=0: age+=maxf(0.0,SALVO_DURATION-strikes[view])
		var burn=clampf(1.0-age/4.0,0,1)
		Arena.tank(canvas,u.i,pos,Arena.size_at(u.p.y)*.9,screen_heading(u.p,u.angle),Color(.38,.34,.29,.80),true,u.star)
		if age<.92 and not holiday.enabled:
			var style=(u.uid+turn)%3
			if style==0:
				for j in 7:
					var debris=pos+Vector2(55*age,0).rotated(j*TAU/7)+Vector2(0,34*age*age)
					canvas.draw_circle(debris,3*(1-age),G if j%2 else BG)
			elif style==1:
				Visuals.effect(canvas,1,pos+Vector2(9,-8),70,sin(PI*age/.92))
			elif age>.32:
				Visuals.effect(canvas,1,pos+Vector2(-12,7),51,1-(age-.32)/.6)
		if burn>0:
			Visuals.effect(canvas,2,pos+Vector2(6,-age*8),56+age*12,.64*burn,u.angle*.2,Color("686765"))
			if age<.42 and not holiday.enabled: Visuals.effect(canvas,1,pos,58+age*74,(1.0-age/.42)*.84)
	var visible_units=sim.units.filter(func(u):return u.hp>0)
	visible_units.sort_custom(func(a,b):return a.p.y<b.p.y)
	for u in visible_units:
		var pos=point(u.old.lerp(u.p,t))
		if sim.result==null: vehicle_dust(u,pos,t)
		var angle=screen_heading(u.p,lerp_angle(u.get("old_angle",u.angle),u.angle,t))
		if sim.result!=null and sim.result!=0 and u.side==int(sim.result<0) and u.hp>0 and not u.aux:
			var target=hq_point(not bool(u.side))
			var wait= strike_delays[view] if view<strike_delays.size() else 0.0
			var progress=1.0 if strikes[view]>=0 else clampf(1.0-wait/.25,0.0,1.0)
			angle=lerp_angle(angle,pos.direction_to(target).angle()+PI/2,progress)
		var role=C.roster[u.i].role
		for trace in sim.traces:
			if trace.has("flight") and trace.age<.21 and trace.from.distance_to(u.p)<.18:
				var recoil=sin(PI*trace.age/.21)
				pos+=Vector2.DOWN.rotated(angle)*recoil*(6 if role in ["heavy","artillery"] else 3)
				if role=="artillery" and not holiday.enabled:
					Visuals.effect(canvas,1,pos+Vector2.UP.rotated(angle)*32,43,recoil)
		machine(u,pos.x,pos.y,angle,true)
		if role=="support" and u.hp>0 and u.get("cast_at",-2)>sim.time-1:
			for j in 5:
				var spark=pos+Vector2(22,0).rotated(j*1.25+sim.time*4)
				canvas.draw_line(spark,spark+Vector2(4,-6),T,2,true)
		if u.shield+u.get("reserve",0)>0: canvas.draw_arc(pos,32,0,TAU,24,A,2)
		if u.get("stun",0.0)>sim.time: stars(3,pos.x+10,pos.y-22)
	if mode!="battle": return
	renderer.bind(canvas,glow)
	for e in sim.traces:
		if e.has("flight"):
			var progress=e.age/e.flight if e.age<e.flight else 1+(e.age-e.flight)/.25
			if sim.result!=null and sim.result!=0 and players[pairs[view][int(sim.result>0)]].hp<=abs(sim.result) and progress<1:
				progress=1.0-pow(1.0-progress,1.75)
			renderer.shell(point(e.from),point(e.to),progress,e.arc)
		else:
			var targets=e.targets.map(func(v):return point(v))
			renderer.skill(e.id,point(e.from),targets,e.age/e.life,point(e.caster.p),e.caster.angle)
	if sim.result!=null and strikes[view]>0 and sim.traces.is_empty():
		var side=int(sim.result<0)
		var target=hq_point(not bool(side))
		var phase=fmod(3.15-strikes[view],1.05)
		for u in sim.units:
			if u.side==side and not u.aux and u.hp>0:
				renderer.shell(point(u.p),target+Vector2((u.uid%5-2)*9,0),phase/.65 if phase<.65 else 1+(phase-.65)/.4,false,true)
		if phase>=.65 and not impact.playing and profile.sound and not paused(): impact.play()


func lines(t,x,y,width,size=16):
	var line=""
	for word in t.split(" "):
		if F.get_string_size(line+word,0,-1,size).x>width:
			txt(line,x,y,width,size,D,0)
			y+=size+8
			line=""
		line+=word+" "
	txt(line,x,y,width,size,D,0)
	return y+size+14

func pages(total,per):
	if total<=per: return
	if page>0: btn(58,704,100,42,"Назад","page",page-1)
	if (page+1)*per<total: btn(418,704,100,42,"Далее","page",page+1)
	txt("%d / %d"%[page+1,ceili(float(total)/per)],162,724,252)

func draw_popup():
	canvas=modal
	if panel!="":
		buttons=[]
		canvas.draw_rect(Rect2(-position/scale-modal.position,get_viewport_rect().size/scale),Color("030b14cd"))
		if panel=="result":
			draw_result()
		elif panel=="friends":
			draw_social()
		elif panel=="notifications":
			draw_inbox()
		elif panel=="legends":
			draw_legends()
		elif panel=="paints":
			draw_paints()
		elif panel in ["career","orders","report"]:
			draw_extension()
		elif panel in ["identify","rename"]:
			draw_identity()
		elif panel=="account":
			draw_account()
		elif panel=="app_update":
			draw_app_update()
		elif panel in ["legal","safety","recover","delete_account","player_safety"]:
			draw_release_panel()
		elif panel in KNOWLEDGE_SECTIONS:
			draw_knowledge()
		elif panel=="leaderboard":
			draw_leaderboard()
		elif panel=="options":
			draw_match_menu()
		elif library_mode and panel in ["card","preview"] and card_slot<0:
			draw_knowledge_vehicle(panel=="preview")
		elif panel=="rank":
			draw_rank_lobby()
		elif panel=="online_queue":
			draw_rank_queue()
		else:
			rect(32,115,512,656,P,L,18)
			var titles={"welcome":"Добро пожаловать","queue":"Подбор на четверых","preview":"Способность","replace":"Начать заново?","local_leave_confirm":"Покинуть матч?","leave_confirm":"Покинуть матч?","eliminated":"Вы выбыли","leaving":"Выход из матча","syn":"Синергии взвода","enemy_syn":"Синергии противника","enemy":"Противник","card":"Характеристики","odds":"Шансы магазина"}
			txt(titles.get(panel,""),58,158,330 if library_mode else 395,25,W,0,true)
			if library_mode: btn(394,121,140,64,"Назад","close",0,false,"arrow",18)
			elif panel not in ["result","welcome","leaving","eliminated"]: small("close",480,138,"close")
			popup_body()
	if msg!="":
		var yy=728 if panel in ["rank","options","online_queue"] else 122
		rect(48,yy,480,48,BG,G)
		txt(msg,54,yy+24,468,16,G)

# Wide, touch-friendly overlays share the textured visual language of the arena.
func wide_header(x,y,w,title,subtitle,symbol):
	icon(symbol,x+24,y+18,43,G)
	txt(title,x+82,y+32,w-160,28,W,0,true)
	txt(subtitle,x+82,y+60,w-160,16,D,0)
	small("close",x+w-63,y+22,"close")
	canvas.draw_line(Vector2(x+24,y+79),Vector2(x+w-24,y+79),L)

func danger_btn(x,y,w,ht,label,key,symbol="cross"):
	rect(x,y,w,ht,Color("432a28"),Color("92584e"),7)
	icon(symbol,x+14,y+ht*.5-13,26,R)
	txt(label,x+49,y+ht*.5,w-65,18,R,1,true)
	hot(x,y,w,ht,key)

func audio_toggle(x,y,w,label,key,enabled):
	rect(x,y,w,67,Color("171d1e"),L,7)
	icon(key,x+14,y+17,31,W if enabled else D)
	txt(label,x+57,y+23,w-155,19,W,0,true)
	txt("Включено" if enabled else "Выключено",x+57,y+46,w-155,13,T if enabled else D,0)
	var track=Color("2d6c56") if enabled else Color("363e40")
	rect(x+w-78,y+18,58,31,track,Z,7)
	canvas.draw_circle(Vector2(x+w-(35 if enabled else 63),y+33),10,T if enabled else D)
	hot(x,y,w,67,key)

func draw_match_menu():
	var x=-152.0
	var y=157.0
	rect(x,y,880,560,P,L,7)
	wide_header(x,y,880,"Меню матча","Раунд %d · %s"%[turn,_installed_version()],"pause")
	var stopped=offline()
	var status_col=G if stopped else T
	rect(x+24,y+94,832,71,Color("1a211e") if not stopped else Color("292419"),status_col.darkened(.5),7)
	icon("pause" if stopped else "timer",x+39,y+112,34,status_col)
	txt("Матч на паузе" if stopped else "Матч продолжается",x+87,y+115,730,21,status_col,0,true)
	txt("Вернитесь в игру, чтобы продолжить." if stopped else "Раунд и таймер не останавливаются, пока меню открыто.",x+87,y+143,730,16,W,0)
	var a=x+24
	var b=x+440
	txt("Звук   ·   "+order_names(),a,y+190,400,14,W,0,true)
	txt("Действия",b,y+190,416,21,W,0,true)
	audio_toggle(a,y+213,392,"Музыка","music",profile.music)
	audio_toggle(a,y+291,392,"Эффекты","sound",profile.sound)
	btn(a,y+368,392,49,"Советы "+("Вкл" if career.d.tips else "Выкл"),"career_option","tips")
	var save_allowed=offline() and mode in ["prep","result"]
	if save_allowed:
		btn(b,y+213,416,67,"Сохранить и выйти","menu",0,false,"box",19)
		txt("Продолжите эту партию позже.",b,y+292,416,15,D,0)
	else:
		rect(b,y+213,416,80,Color("171d1e"),L,7)
		icon("help",b+13,y+230,32,D)
		lines("Рейтинговые партии нельзя поставить на паузу." if not stopped else "Сохранение доступно между боями.",b+58,y+236,344,16)
	danger_btn(b,y+315,416,59,"Покинуть матч","online_leave" if online_active else "local_leave")
	txt("Результат повлияет на рейтинг." if online_active else "Текущая партия будет завершена.",b,y+392,416,15,R,0)
	btn(x+24,y+453,832,78,"Вернуться в игру","close",0,true,"arrow",24)

func draw_identity():
	var first=panel=="identify"
	var box=Rect2(-136,226,848,414)
	rect(-136,226,848,414,P,L)
	var art_box=Rect2(-135,227,284,412)
	var hero=holiday.hero if holiday.enabled else art.hero
	canvas.draw_texture_rect_region(hero,art_box,Visuals.cover(hero,art_box,.48))
	canvas.draw_rect(art_box,Color("10191f33"))
	canvas.draw_texture_rect(art.wordmark,Rect2(-113,256,240,34),false)
	canvas.draw_line(Vector2(149,228),Vector2(149,638),Color("ae8c51"),2)
	if not first and not online_busy: small("close",653,245,"close")
	txt("ПРОФИЛЬ КОМАНДИРА",182,266,420,14,G,0,true)
	txt("Смените позывной" if online_profile.get("renameRequired",false) else ("Выберите позывной" if first else "Сменить позывной"),182,305,470,30,W,0,true)
	txt("Рейтинг, победы и история матчей сохранятся." if online_profile.get("renameRequired",false) or not first else "Под этим именем вас увидят друзья и соперники.",182,344,494,17,D,0)
	if online_busy:
		rect(182,374,494,60,BG,L)
		txt("Загружаем профиль…" if first else "Сохраняем позывной…",182,404,494,19,T,1,true)
		return
	if online_status!="":
		lines(online_status,182,460,494,16)
	else:
		txt("При продолжении принимаете правила и политику данных." if first and net.token.is_empty() else "От 2 до 24 символов. Позывной можно изменить в профиле.",182,466,494,15,D,0)
	btn(182,516,494,60,"Принять и продолжить" if first and net.token.is_empty() else "Сохранить","nickname",0,true,"",20)
	if first and net.token.is_empty():
		btn(182,582,156,40,"Правила","legal_link","terms")
		btn(344,582,164,40,"Данные","legal_link","privacy")
		btn(514,582,162,40,"Восстановить","recover_open")
	else: txt("Изменение будет видно в следующих матчах.",182,608,494,15,D)

func draw_account():
	var x=-172
	var y=174
	var a=x+24
	var b=202
	var live=net.is_authorized() and online_named()
	var stats=profile.rank_cache
	rect(x,y,920,516,P,L)
	wide_header(x,y,920,"Мой профиль","Аккаунт командира","insignia")
	btn(x+557,y+17,284,47,"Безопасность и данные","safety_open",0,false,"shield",17)
	var area=Rect2(a,y+100,322,390)
	var hero=holiday.hero if holiday.enabled else art.hero
	canvas.draw_texture_rect_region(hero,area,Visuals.cover(hero,area,.48))
	canvas.draw_rect(area,Color("10181da0"))
	rect(a,y+100,322,390,Z,Color("776142"))
	icon("insignia",a+119,y+134,84,G)
	txt(leaderboard_nick(profile.me.name,249,true),a+12,y+256,298,25,W,1,true)
	txt("Синхронизировано" if live else ("Подключение…" if online_busy else "Нет подключения"),a+16,y+295,290,16,T if live else D)
	var pins="  ·  ".join(career.d.pins.map(func(id):return career.MEDALS[id][0]))
	if not pins.is_empty(): lines(pins,a+16,y+329,290,13)
	if online_busy:
		txt("Обновляем профиль…",a+18,y+423,286,17,D)
	elif net.is_authorized():
		btn(a+18,y+390,286,64,"Сменить позывной","panel","rename",true,"",20)
	else:
		var missing=net.token.is_empty() and not stats.is_empty()
		btn(a+18,y+390,286,64,"Войти заново" if missing else "Подключиться","account_retry",0,false,"refresh",19)
	txt("Рейтинговые матчи",b,y+119,494,21,W,0,true)
	for j in 3:
		var xx=b+j*168
		rect(xx,y+148,158,105,Color("171d1f"),L)
		txt(["Рейтинг","Матчи","Победы"][j],xx+14,y+176,130,16,D,0)
		var stat=["rating","games","wins"][j]
		txt(str(int(stats[stat])) if stats.has(stat) else "—",xx+14,y+218,130,32,G if j==0 else W,0,true)
	rect(b,y+263,494,75,Color("191f21"),L)
	icon("trophy",b+15,y+273,49,G)
	txt("Достижения",b+75,y+286,385,20,W,0,true)
	txt(career.rank_name()+"   ·   Медали %d"%career.d.medals.size(),b+75,y+315,385,15,D,0)
	icon("arrow",b+446,y+283,27,G)
	hot(b,y+263,494,75,"career_tab",1)
	var active=career.active_goal()
	rect(b,y+347,494,112,Color("191f21"),G if not active.is_empty() else L)
	if active.is_empty():
		txt("Активное задание",b+15,y+368,458,17,G,0,true)
		txt("Выбрать задание и награду  ›",b+15,y+413,458,21,W,0,true)
	else:
		var i=int(active[0])
		var j=int(active[1])
		var goal=career.LEGENDS[i][j]
		var count=career.legend_count(i,j)
		Arena.legend(canvas,i,Vector2(b+55,y+405),82,PI*.625)
		txt(("Выполнено" if count>=goal[2] else "Активное задание")+"  ›",b+111,y+366,366,15,T if count>=goal[2] else G,0,true)
		txt(goal[1],b+111,y+391,366,17,W,0,true)
		txt("Облик: "+LegendModel.SCHEMES[i][0]+"  ·  %d/%d"%[count,goal[2]],b+111,y+416,366,14,D,0)
		bar(b+111,y+439,366,float(count)/goal[2],T if count>=goal[2] else G)
	hot(b,y+347,494,112,"career_goal_open")
	var note="Прогресс сохранён на сервере." if career_server_ok else ("Ожидаем синхронизацию прогресса." if net.supports_career else "Прогресс пока на устройстве.")
	if career_account_mismatch: note="Прогресс принадлежит другому аккаунту."
	if not live: note="Для смены имени подключитесь к интернету."
	if online_status!="" and not online_busy: note=online_status
	lines(note,b,y+479,494,13)

func draw_rank_lobby():
	var x=-172.0
	var y=149.0
	var left_x=x+24
	var right_x=202.0
	rect(x,y,920,568,P,L,7)
	wide_header(x,y,920,"Рейтинговая игра","Онлайн · 4 участника","trophy")
	var image_area=Rect2(left_x,y+94,322,449)
	var image=holiday.hero if holiday.enabled else art.hero
	canvas.draw_texture_rect_region(image,image_area,Visuals.cover(image,image_area,.45))
	canvas.draw_rect(image_area,Color("101719ce"))
	rect(left_x+1,y+95,320,447,Color(0,0,0,0),Color("7d6948"),7)
	icon("trophy",left_x+106,y+132,110,G)
	if net.is_authorized() and online_named():
		txt("Ваш рейтинг",left_x+20,y+270,282,19,W,1,true)
		txt(str(int(online_profile.rating)),left_x+12,y+326,298,58,G,1,true)
		txt(leaderboard_nick(online_profile.name,292,false),left_x+15,y+383,292,20,W,1,true)
		txt("Результаты сохраняются на сервере",left_x+12,y+510,298,14,D)
		txt("Статистика командира",right_x,y+111,494,21,W,0,true)
		for i in 2:
			var xx=right_x+252*i
			rect(xx,y+137,242,91,Color("181e1f"),L,7)
			icon("insignia" if i==0 else "trophy",xx+13,y+160,38,G if i else T)
			txt(["Матчи","Победы"][i],xx+65,y+160,166,15,D,0)
			txt(str(int(online_profile.get("games" if i==0 else "wins",0))),xx+65,y+195,166,28,W,0,true)
		txt("Как проходит подбор",right_x,y+258,494,19,W,0,true)
		lines("Поиск до 30 секунд. Если мест не хватит, свободные слоты займут боты. Все покупки, бои и рейтинг рассчитываются сервером.",right_x,y+290,494,17)
		btn(right_x,y+393,494,72,"Начать подбор","online_join",0,true,"cross",22)
		btn(right_x,y+476,494,53,"Топ-50 игроков","panel","leaderboard",false,"trophy",18)
	else:
		txt("4 командира",left_x+16,y+275,290,30,G,1,true)
		txt("Один победитель",left_x+16,y+320,290,20,W,1,true)
		lines("Соберите взвод, сохраните штаб и поднимайтесь в таблице рейтинга.",left_x+24,y+388,274,17)
		if net.token.is_empty() and not profile.rank_cache.is_empty() and not online_busy:
			txt("Сессия недоступна",right_x,y+112,494,25,W,0,true)
			lines("Старый рейтинг не перенесётся в новый профиль. Продолжить с тем же позывным?",right_x,y+164,494,17)
			btn(right_x,y+280,494,66,"Создать новый профиль","new_session",0,true,"insignia",21)
		elif net.is_authorized() and not online_named() and not online_busy:
			btn(right_x,y+280,494,66,"Открыть профиль","panel","account",true,"insignia",21)
		elif online_busy:
			rect(right_x,y+206,494,125,Color("181e1f"),L,7)
			icon("refresh",right_x+25,y+249,40,T)
			txt("Подключаемся…",right_x+80,y+269,394,23,T,0,true)
		else:
			txt("Вход в профиль",right_x,y+112,494,25,W,0,true)
			lines("Профиль сохранён на устройстве. Проверьте соединение с интернетом.",right_x,y+160,494,17)
			btn(right_x,y+270,494,66,"Повторить подключение","online_retry",0,true,"refresh",18)
		if online_status!="":
			rect(right_x,y+417,494,101,Color("181e1f"),L,7)
			lines(online_status,right_x+15,y+444,464,16)
		else: lines("Вход сохранится на этом устройстве. При удалении игры доступ к профилю можно потерять.",right_x,y+453,494,17)
	if net.is_authorized() and online_named() and online_status!="": txt(online_status,left_x+12,y+480,298,15,R)

func draw_rank_queue():
	var x=-172.0
	var y=149.0
	rect(x,y,920,568,P,L,7)
	wide_header(x,y,920,"Подбор соперников","Онлайн · 4 участника","timer")
	var a=x+24
	var b=202.0
	var remaining_ms=maxi(0,online_deadline-Time.get_ticks_msec())
	var seconds=ceili(remaining_ms/1000.0)
	rect(a,y+94,322,376,Color("151b1c"),L,7)
	icon("timer",a+126,y+110,70,T)
	txt("До начала матча",a+12,y+202,298,18,D)
	txt("%02d с"%seconds,a+12,y+254,298,57,G,1,true)
	bar(a+25,y+297,272,remaining_ms/30000.0,T)
	txt("Найдено: %d / 4"%clampi(online_found,1,4),a+12,y+336,298,22,T,1,true)
	lines("Свободные места займут боты по истечении времени.",a+24,y+378,274,17)
	btn(a,y+482,322,61,"Отменить поиск","online_cancel",0,false,"close",19)
	for i in 4:
		var yy=y+96+i*107
		var found=i<clampi(online_found,1,4)
		rect(b,yy,494,96,Color("24362f") if found else Color("181e1f"),T.darkened(.4) if found else L,7)
		icon("check" if found else "friends",b+16,yy+22,49,T if found else D)
		txt("Вы" if i==0 else ("Игрок найден" if found else "Поиск игрока…"),b+78,yy+30,322,21,W if found else D,0,true)
		txt("Готов" if found else "Ожидание",b+78,yy+65,322,16,T if found else D,0)
		txt(str(i+1),b+425,yy+48,48,25,T if found else D,1,true)

func knowledge_tile(x,y,w,ht,symbol,title,body,destination=""):
	rect(x,y,w,ht,Color("1b2122"),L,7)
	rect(x+14,y+15,52,52,Color("292c28"),Color("675638"),7)
	icon(symbol,x+22,y+23,36,G)
	txt(title,x+80,y+40,w-96,22,W,0,true)
	lines(body,x+18,y+85,w-36,17)
	if destination!="":
		icon("arrow",x+w-43,y+ht-41,25,G)
		hot(x,y,w,ht,"panel",destination)

func draw_knowledge():
	var x=-254.0
	var y=122.0
	rect(x,y,1084,640,P,L,7)
	wide_header(x,y,1084,"База знаний","Техника, правила и развитие взвода","book")
	var labels=["Обзор","Техника","Синергии","Экономика","Правила боя"]
	var symbols=["book","box","insignia","coin","cross"]
	var subtitles=["С чего начать","36 моделей","Школы и роли","Доход и развитие","Подготовка и бой"]
	for i in KNOWLEDGE_SECTIONS.size():
		var yy=218+i*72
		var chosen=panel==KNOWLEDGE_SECTIONS[i]
		rect(x+22,yy,216,64,Color("393122") if chosen else Color("181e1f"),G if chosen else L,7)
		icon(symbols[i],x+34,yy+16,31,G if chosen else D)
		txt(labels[i],x+78,yy+20,146,18,G if chosen else W,0,true)
		txt(subtitles[i],x+78,yy+43,146,13,D,0)
		hot(x+22,yy,216,64,"panel",KNOWLEDGE_SECTIONS[i])
	canvas.draw_line(Vector2(x+248,212),Vector2(x+248,735),L)
	btn(x+22,596,216,54,"Сборки","career_tab",3,false,"box",18)
	btn(x+22,681,216,54,"В меню" if mode=="menu" else "В матч","close",0,false,"arrow",18)
	var cx=8.0
	var cw=798.0
	match panel:
		"library":
			txt("Выберите, что хотите узнать",cx,228,cw,24,W,0,true)
			var tiles=[
				["box","Техника и способности","36 моделей, 6 армий. Перед матчем случайно открываются три армии для всех игроков. Остальные три в бане до конца матча.","catalog"],
				["insignia","Школы и синергии","Собирайте разные модели одной школы или роли, чтобы получить бонусы к взводу.","schools"],
				["coin","Магазин и экономика","Обновляйте предложения, копите монеты и повышайте уровень командира.","economy"],
				["cross","Как проходит бой","Разместите машины, наблюдайте сражение и защищайте свой штаб до победы.","help"]]
			for i in tiles.size():
				var item=tiles[i]
				knowledge_tile(cx+(i%2)*404,260+(i/2)*231,394,218,item[0],item[1],item[2],item[3])
		"catalog": draw_knowledge_catalog(cx,cw)
		"schools": draw_knowledge_synergies(cx,cw)
		"economy":
			txt("Управляйте монетами и уровнем",cx,228,cw,23,W,0,true)
			var tiles=[
				["refresh","Магазин","Обновить предложения — 2 монеты. Купить 2 опыта — 3 монеты. Заморозка бесплатна. Продажа за цену модели плюс 2 монеты за каждую звезду сверх первой."],
				["coin","Доход за раунд","5 монет за раунд, +1 за победу, +1 за каждую третью победу подряд. За каждые два поражения подряд — ещё 1, максимум 3."],
				["box","Накопления","8 монет → +1 монета\n16 монет → +2 монеты\n24 монеты и больше → +3 монеты"],
				["level","Развитие","После раунда получите 1 опыт до 8 уровня. Уровень задаёт размер взвода. Три одинаковые машины одного ранга объединяются. Максимум — 3 звезды."]]
			for i in tiles.size():
				var item=tiles[i]
				var xx=cx+(i%2)*404
				var yy=260+(i/2)*231
				if i==2:
					rect(xx,yy,394,218,Color("1b2122"),L,7)
					icon("coin",xx+20,yy+22,41,G)
					txt("Накопления",xx+80,yy+40,298,22,W,0,true)
					for j in 3:
						rect(xx+17,yy+77+j*43,360,36,Color("111718"),L,6)
						txt("%d монет"%((j+1)*8),xx+30,yy+95+j*43,174,17,D,0,true)
						txt("+%d к доходу"%(j+1),xx+204,yy+95+j*43,160,17,G,2,true)
				else: knowledge_tile(xx,yy,394,218,item[0],item[1],item[2])
		"help":
			txt("Путь к победе",cx,228,cw,24,W,0,true)
			var tiles=[
				["box","Подготовка","Купите машины и перетащите их на три нижних ряда. Нажмите на свою технику, чтобы изучить, переместить или продать её."],
				["insignia","Состав взвода","Объедините три одинаковые машины одного ранга. Разные модели общей школы или роли включают синергии. Ярость 100 запускает способность."],
				["cross","Сражение","Бой идёт автоматически. Нажмите на карточку командира, чтобы увидеть его поле. Разведка в подготовке показывает прошлый раунд."],
				["shield","Победа","Урон штабу равен сумме звёзд выживших машин противника. Защитите свой штаб и останьтесь последним участником с прочностью выше нуля."]]
			for i in tiles.size():
				var item=tiles[i]
				knowledge_tile(cx+(i%2)*404,260+(i/2)*231,394,218,item[0],item[1],item[2])

func draw_knowledge_catalog(x,w):
	txt("Техника и способности",x,222,w,25,W,0,true)
	var nations=C.NATIONS.keys()
	for i in nations.size():
		var nation=nations[i]
		var xx=x+i*134
		var selected_nation=nation==catalog_nation
		rect(xx,245,128,51,Color("393122") if selected_nation else Color("181e1f"),G if selected_nation else L,7)
		icon(nation,xx+7,258,24)
		txt(C.NATIONS[nation].name,xx+35,270,89,15,G if selected_nation else W,0,true)
		hot(xx,245,128,51,"catalog_nation",nation)
	var indices=[]
	for i in C.roster.size():
		if C.roster[i].nation==catalog_nation: indices.append(i)
	for j in indices.size():
		var i=indices[j]
		var d=C.roster[i]
		var xx=x+(j%3)*268
		var yy=309+(j/3)*213
		var col=RARITY[d.cost]
		rect(xx,yy,262,203,Color("1b2122"),col.darkened(.3),7)
		rect(xx+1,yy+1,260,3,col,Z,2)
		txt(d.name,xx+13,yy+26,186,22,col,0,true)
		icon("coin",xx+210,yy+14,19,G)
		txt(str(d.cost),xx+231,yy+24,22,18,G,1,true)
		rect(xx+10,yy+43,242,105,Color("101718"),Z,7)
		Arena.tank(canvas,i,Vector2(xx+131,yy+96),103,PI+.28)
		unit_symbols(d,xx+14,yy+154,19,3)
		txt(C.ROLES[d.role].name,xx+86,yy+165,160,15,W,2,true)
		txt(C.ABILITIES[d.id].name,xx+14,yy+187,218,16,G,0,true)
		icon("arrow",xx+235,yy+177,18,D)
		if feed_stock.size()==C.roster.size():
			rect(xx+14,yy+47,90,21,Color("111819"),L,5)
			txt("В пуле: %d"%maxi(0,feed_stock[i]),xx+15,yy+57,88,12,D)
		hot(xx,yy,262,203,"inspect",i)
	txt("Нажмите на машину: характеристики, ранги и демонстрация способности.",x,751,w,15,D,0)

func draw_knowledge_synergies(x,w):
	txt("Школы и синергии",x,222,w,25,W,0,true)
	txt("Считаются разные модели. 6+2 — вся армия и две разные машины одной другой армии.",x,249,w,16,D,0)
	var j=0
	for table in [C.NATIONS,C.ROLES,C.SPIRITS]:
		for key in table:
			var d=table[key]
			var xx=x+(j%3)*268
			var yy=268+(j/3)*117
			rect(xx,yy,262,111,Color("1b2122"),L,7)
			Syn.draw_symbol(canvas,key,xx+12,yy+12,36,G)
			txt(d.name,xx+58,yy+28,192,19,W,0,true)
			txt(d.text,xx+13,yy+51,236,16,D,0)
			var levels=d.threshold.size()+int(d.has("combined") and d.combined>d.values[2])
			var tw=(236.0-6*(levels-1))/levels
			for i in levels:
				var tx=xx+13+i*(tw+6)
				rect(tx,yy+66,tw,39,Color("2e2a20"),Color("78623c"),6)
				txt("6+2" if i==3 else "%d маш."%d.threshold[i],tx,yy+76,tw,12,D)
				txt("+%d%%"%roundi((d.combined if i==3 else d.values[i])*100),tx,yy+94,tw,18,G,1,true)
			j+=1
	txt("Германия — та же цель. Британия — один резерв. Франция — союзник в 1,5 клетки.",x,750,w,15,T,0)

func draw_knowledge_vehicle(preview):
	var d=C.roster[info]
	var a=C.ABILITIES[d.id]
	var x=-172.0
	var y=149.0
	var lx=x+24
	var rx=202.0
	var col=RARITY[d.cost]
	rect(x,y,920,568,P,L,7)
	wide_header(x,y,920,d.name,"Способность в действии" if preview else "Характеристики и тактика","box")
	rect(lx,y+94,322,386,Color("141a1a"),col.darkened(.4),7)
	if preview:
		var area=Rect2(lx+3,y+97,316,380)
		canvas.draw_texture_rect_region(Arena.SUMMER,area,Visuals.cover(Arena.SUMMER,area))
		canvas.draw_rect(area,Color("10171948"))
		btn(lx,y+488,156,55,"Предыдущая","browse",-1,false,"",15)
		btn(lx+166,y+488,156,55,"Следующая","browse",1,false,"",15)
		txt(a.name,rx,y+125,494,26,G,0,true)
		lines(a.desc,rx,y+172,494,19)
		txt("Тактика",rx,y+308,494,22,W,0,true)
		lines(TIPS[d.id],rx,y+345,494,18)
		btn(rx,y+478,494,65,"Характеристики","panel","card",true,"book",20)
	else:
		icon(d.nation,lx+16,y+109,29)
		txt(C.NATIONS[d.nation].name,lx+54,y+124,170,17,W,0,true)
		icon("coin",lx+251,y+110,22,G)
		txt(str(d.cost),lx+279,y+121,29,18,G,1,true)
		draw_armour(info,Vector2(lx+161,y+282),226,PI+.32,star_rank,0)
		unit_symbols(d,lx+23,y+416,25,5)
		txt(C.ROLES[d.role].name,lx+131,y+431,176,19,W,2,true)
		txt(TIERS[d.cost],lx+12,y+463,298,16,col,1,true)
		btn(lx,y+488,322,55,"К списку техники","back_list",0,false,"arrow",18)
		for i in 3:
			btn(rx+i*168,y+97,158,49,"%d ранг"%(i+1),"rank_view",i+1,star_rank==i+1,"star",17)
		var mult=[0,1.0,1.65,2.65][star_rank]
		var labels=["Прочность","Урон","Броня"]
		var values=[str(roundi(d.hp*mult)),str(roundi(d.damage*mult)),str(roundi(d.armor*100))+"%"]
		for i in 3:
			var xx=rx+i*168
			rect(xx,y+159,158,86,Color("181e1f"),L,7)
			txt(labels[i],xx+5,y+179,148,15,D)
			txt(values[i],xx+5,y+215,148,27,[T,G,A][i],1,true)
		txt("Дальность %.2f   ·   Перезарядка %.2f с"%[d.range,d.reload],rx,y+265,494,16,D,0)
		txt(a.name,rx,y+301,494,22,G,0,true)
		lines(a.desc,rx,y+329,494,16)
		txt("Тактика",rx,y+403,494,17,W,0,true)
		lines(TIPS[d.id],rx,y+428,494,15)
		btn(rx,y+488,494,55,"Показать в бою","panel","preview",true,"cross",20)

func popup_body():
	match panel:
		"welcome":
			icon("insignia",236,205,104,G)
			txt("КОМАНДИР, К БОЮ!",60,344,456,26,W,1,true)
			lines("Научитесь покупать и расставлять технику, собирать синергии и вести взвод в бой. Обучение займёт несколько минут.",62,405,452,18)
			btn(62,555,452,68,"Курс молодого бойца","career_course",0,true,"school",20)
			btn(62,645,452,54,"Пропустить","welcome_skip",0,false,"cross",17)
		"local_leave_confirm":
			txt("Покинуть матч?",60,248,456,28,G,1,true)
			lines("Текущая партия и её сохранение будут удалены. Вы вернётесь в главное меню. Серверный рейтинг не изменится.",60,319,456,18)
			danger_btn(60,581,456,65,"Покинуть матч","local_confirm_leave")
			btn(60,663,456,65,"Продолжить игру","close")
		"leave_confirm":
			txt("Сдаться и выйти?",60,248,456,28,G,1,true)
			lines("Вы будете считаться выбывшим из партии. Рейтинг будет рассчитан по итогам матча. Остальные игроки продолжат сражаться.",60,319,456,18)
			danger_btn(60,581,456,65,"Сдаться и покинуть матч","online_confirm_leave")
			btn(60,663,456,65,"Продолжить игру","close")
		"eliminated":
			if mode!="end" and career.number==turn and career.best!="": btn(60,428,456,48,"Отчёт о бое","career_report")
			txt("Штаб уничтожен",60,247,456,27,G,1,true)
			lines("Для вас матч завершён. Можно выйти в главное меню или остаться и наблюдать за остальными игроками.",60,316,456,18)
			if mode=="end":
				txt("Место %d из 4"%online_place,60,449,456,25,W,1,true)
			txt("Рейтинг: %+d"%online_rating if online_rating!=null else "Рейтинг сохранится по итогам партии",60,505,456,17,T,1,true)
			btn(60,581,456,65,"Покинуть матч","online_confirm_leave",0,true)
			if mode!="end": btn(60,663,456,65,"Наблюдать","online_spectate")
			else: btn(60,663,456,65,"Посмотреть итоги","online_spectate")
		"leaving":
			txt("Ожидаем подтверждение сервера",60,273,456,23,G,1,true)
			lines("Запрос на выход будет повторён при потере связи. Не закрывайте игру до подтверждения.",60,347,456,18)
			txt("Подключение есть" if net.is_authorized() else "Нет связи · переподключение…",60,474,456,18,T)
		"replace":
			lines("Текущее сохранение будет заменено новой партией.",60,228,456,18)
			btn(60,618,456,58,"Начать","confirm",0,true)
			btn(60,684,456,58,"Отмена","close")
		"queue":
			txt("ОФЛАЙН    /    СНИМКИ ВЗВОДОВ",60,210,456,14,D)
			txt("%02d:%02d"%[remaining/60,remaining%60],60,259,456,39,G,1,true)
			bar(66,299,444,remaining/120.0,T)
			for i in 4:
				var y=319+i*54
				rect(62,y,452,45,BG)
				var found=i<=candidates.size()
				var nick=profile.me.name if i==0 else (candidates[i-1].name if found else "Свободное место")
				txt(nick,78,y+22,250,15,W if found else D,0)
				txt(("Вы" if i==0 else "Снимок") if found else "Ожидание",336,y+22,162,14,T if found else D,2)
			txt("После отсчёта свободные места займут боты",63,564,450,15,D)
			btn(62,599,452,58,"Заполнить ботами сейчас","fill",0,true)
			btn(62,675,246,49,"Вставить код друга","join_code")
			btn(316,675,198,49,"Отменить","cancel")
		"card":
			var d=C.roster[info]
			var mult=[0,1.0,1.65,2.65][star_rank]
			rect(60,193,456,145,BG,L)
			draw_armour(info,Vector2(138,264),112,PI+.32,star_rank,0)
			txt(d.name,213,225,290,25,RARITY[d.cost],0,true)
			Syn.draw_symbol(canvas,d.nation,213,247,22,W)
			txt(C.NATIONS[d.nation].name,240,258,110,15,W,0)
			Syn.draw_symbol(canvas,d.role,352,247,22,W)
			txt(C.ROLES[d.role].name,378,258,124,15,W,0)
			txt("%d мон.   •   "%d.cost+TIERS[d.cost],213,287,290,14,G,0)
			if d.spirit:
				Syn.draw_symbol(canvas,"spirit",213,304,19,G)
				txt("Боевой дух",237,314,262,14,G,0)
			if card_slot>=0:
				rect(60,350,456,42,BG,L)
				stars(star_rank,103+(star_rank-1)*5,372)
				txt("Ранг %d   ·   "%star_rank+("На поле" if card_slot<15 else "В резерве"),136,371,365,19,W,0,true)
			else:
				for i in 3:
					btn(60+i*155,350,146,42,"%d ранг"%(i+1),"rank_view",i+1,star_rank==i+1)
			txt("Прочность %d    Урон %d    Броня %d%%"%[roundi(d.hp*mult),roundi(d.damage*mult),roundi(d.armor*100)],60,420,456)
			txt("Дальность %.2f    Перезарядка %.2f с"%[d.range,d.reload],60,446,456,15,D)
			txt(C.ABILITIES[d.id].name,60,482,456,19,G,0,true)
			lines(C.ABILITIES[d.id].desc,60,513,456,15)
			lines(TIPS[d.id],60,599,456,15)
			if card_slot>=0:
				if owned_card_valid():
					btn(60,674,220,62,"Переместить","card_move",0,false,"arrow",18)
					if course_active:
						txt("Выберите «Переместить»",286,705,230,16,G)
					else:
						rect(290,674,226,62,Color("55282a"),R,10)
						icon("coin",304,692,25,G)
						txt("Продать за %d"%price(card_unit),333,705,174,18,W,1,true)
						hot(290,674,226,62,"card_sell")
				else:
					txt("Машина больше недоступна",60,661,456,16,R)
					btn(60,691,456,48,"Закрыть","close")
			else:
				btn(60,674,148,62,"К списку","back_list")
				btn(217,674,299,62,"Показать в бою","panel","preview",true,"cross",17)
		"preview":
			rect(60,200,456,310,BG)
			var d=C.roster[info]
			txt(d.name+"   /   "+C.ABILITIES[d.id].name,60,546,456,18,G)
			lines(C.ABILITIES[d.id].desc,60,593,456)
			btn(60,691,100,50,"Назад","browse",-1)
			btn(170,691,236,50,"Характеристики","panel","card")
			btn(416,691,100,50,"Далее","browse",1)
		"odds":
			for i in 5:
				txt(TIERS[i+1],65,234+i*49,263,16,RARITY[i+1],0)
				txt(str(C.SHOP_ODDS[str(players[0].lv)][i])+"%",350,234+i*49,140,19,W,2)
			lines("Шансы зависят от уровня. Если модели закончились, магазин перераспределит их шанс.",65,518,446)
			btn(60,666,456,56,"Все способности","panel","catalog",true)
		"enemy":
			var state=synergy_side(1)
			var team=state.board.slice(0,15).filter(func(u):return u!=null)
			if not state.known:
				txt("Состав пока неизвестен" if not state.unavailable else "Нет соперника в этом раунде",60,237,456,17,D)
			elif team.is_empty():
				txt("Нет техники на поле",60,237,456,17,D)
			else:
				txt(names[state.id]+(" · разведка раунда %d"%(turn-1) if mode=="prep" else ""),60,197,456,16,R,0,true)
			for j in team.size():
				var i=team[j].i
				var d=C.roster[i]
				var y=218+j*53
				rect(60,y,456,49,BG)
				Arena.tank(canvas,i,Vector2(89,y+24),40,.28)
				txt(d.name,122,y+14,225,16,RARITY[d.cost],0,true)
				txt(C.ABILITIES[d.id].name,122,y+35,235,13,D,0)
				unit_symbols(d,362,y+15,18,3)
				stars(team[j].star,498,y+25)
				hot(60,y,456,49,"inspect",i)
			btn(60,700,456,48,"Синергии противника","panel","enemy_syn",true)
		"syn": synergy_details(0)
		"enemy_syn": synergy_details(1)

# Full-width, compact leaderboard. Keep the pager steady across multiple pages;
# fewer than five players use a shorter, vertically centered dialog.
func leaderboard_layout(total:int)->Dictionary:
	var page_count=maxi(1,ceili(float(total)/LEADERBOARD_PER_PAGE))
	var row_count=clampi(total,1,LEADERBOARD_PER_PAGE) if total>0 and not net.leaderboard_loading and not net.leaderboard_error else 2
	var height=228+64*row_count+(62 if page_count>1 else 0)
	return {"pages":page_count,"rows":row_count,"height":height,"top":443.0-height*.5}

func leaderboard_nick(name_text:String,width:float,bold:bool,font_size:int=22)->String:
	var font=B if bold else F
	var name_fit=name_text
	while name_fit.length()>1 and font.get_string_size(name_fit+("…" if name_fit!=name_text else ""),0,-1,font_size).x>width:
		name_fit=name_fit.substr(0,name_fit.length()-1)
	return name_fit+("…" if name_fit!=name_text else "")

func draw_leaderboard():
	var entries=net.leaderboard
	var shape=leaderboard_layout(entries.size())
	page=clampi(page,0,shape.pages-1)
	var y=shape.top
	var x=-162
	var body_y=y+132
	var body_end=body_y+shape.rows*64
	rect(-192,y,960,shape.height,P,L,18)
	icon("trophy",x,y+20,36,G)
	txt("Топ-50 игроков",x+50,y+38,580,29,W,0,true)
	small("close",710,y+19,"close")
	if net.leaderboard_loading:
		rect(540,y+15,158,46,Color("1b2022"),L,10)
		txt("Загрузка…",540,y+38,158,17,D)
	else:
		btn(540,y+15,158,46,"Обновить","leaderboard_refresh",0,false,"refresh",16)
	var subtitle="Рейтинговые матчи"
	if not net.leaderboard_loading and not net.leaderboard_error and not entries.is_empty():
		subtitle+="   •   В таблице: %d / 50"%entries.size()
	txt(subtitle,x,y+76,900,17,D,0)

	# Every row uses the same columns, including just one player.
	if net.leaderboard_loading or net.leaderboard_error or entries.is_empty():
		rect(x,y+100,900,body_end-y-103,BG,L,10)
		icon("refresh" if net.leaderboard_loading or net.leaderboard_error else "trophy",266,y+117,44,D if net.leaderboard_loading else G)
		var heading="Загружаем рейтинг…" if net.leaderboard_loading else ("Не удалось загрузить рейтинг" if net.leaderboard_error else "Пока нет игроков в рейтинге")
		txt(heading,x+15,y+183,870,23,W,1,true)
		var hint="Проверьте интернет и нажмите «Обновить»." if net.leaderboard_error else ("Сыграйте рейтинговый матч, чтобы попасть в таблицу." if not net.leaderboard_loading else "")
		txt(hint,x+15,y+219,870,17,D)
	else:
		rect(x,y+97,900,30,Color("171c1d"),Z,6)
		txt("Место",x+8,y+112,98,15,D)
		txt("Командир",x+124,y+112,400,15,D,0)
		txt("Матчи",x+538,y+112,100,15,D,2)
		txt("Победы",x+648,y+112,102,15,D,2)
		txt("Рейтинг",x+766,y+112,116,15,G,2)
		for i in range(page*LEADERBOARD_PER_PAGE,mini(entries.size(),(page+1)*LEADERBOARD_PER_PAGE)):
			var entry=entries[i]
			var row_y=body_y+(i%LEADERBOARD_PER_PAGE)*64
			var mine=entry.id==net.own_rank.get("id",online_profile.get("id",""))
			var medal=[G,Color("c7d6e5"),Color("e4a775")][i] if i<3 else D
			var tint=Color("302c22") if i==0 else (Color("303536") if i==1 else Color("332b28"))
			var row_bg=Color("243e36") if mine else (tint if i<3 else Color("1c2223"))
			rect(x,row_y,900,58,row_bg,T if mine else (medal.darkened(.56) if i<3 else L),9)
			if i<3:
				rect(x+1,row_y+9,4,40,medal,Z,2)
			rect(x+14,row_y+7,81,44,Color("0f202c"),medal.darkened(.55) if i<3 else Z,8)
			if i<3:
				icon("trophy",x+24,row_y+18,22,medal)
				txt(str(i+1),x+49,row_y+29,37,23,medal,1,true)
			else:
				txt("#%d"%(i+1),x+18,row_y+29,73,21,D,1,true)
			var nickname_width=300 if mine else 338
			var nickname=leaderboard_nick(entry.name,nickname_width,mine)
			txt(nickname,x+124,row_y+29,nickname_width,22,W,0,mine)
			if not mine and net.is_authorized() and net.supports_safety: btn(x+470,row_y+7,51,44,"!","player_safety",entry,false,"",20)
			if mine:
				var tag_x=x+124+minf(nickname_width,B.get_string_size(nickname,0,-1,22).x)+12
				rect(tag_x,row_y+17,42,24,Color("36584c"),Z,5)
				txt("ВЫ",tag_x,row_y+29,42,13,T,1,true)
			txt(str(int(entry.games)),x+538,row_y+29,100,20,D,2)
			txt(str(int(entry.wins)),x+648,row_y+29,102,20,W,2)
			txt(str(int(entry.rating)),x+766,row_y+29,116,25,G,2,true)

	# Personal rank is independent of the public top (can be outside the top-50).
	var own=net.own_rank
	var foot=body_end+12
	rect(x,foot,900,64,Color("141a1a"),L,10)
	if not net.own_rank_loading and net.own_rank_error.is_empty() and not own.is_empty() and own.get("place")!=null:
		icon("insignia",x+16,foot+14,36,T)
		txt("Ваше место",x+66,foot+17,216,14,D,0)
		txt("#%d"%int(own.place),x+66,foot+41,216,24,T,0,true)
		canvas.draw_line(Vector2(x+302,foot+12),Vector2(x+302,foot+52),L)
		txt("Рейтинг",x+327,foot+17,220,14,D,0)
		txt(str(int(own.rating)),x+327,foot+41,220,24,G,0,true)
		canvas.draw_line(Vector2(x+565,foot+12),Vector2(x+565,foot+52),L)
		txt("Победы / матчи",x+590,foot+17,280,14,D,0)
		txt("%d / %d"%[int(own.wins),int(own.games)],x+590,foot+41,280,24,W,0,true)
	else:
		var status="Войдите в рейтинговую игру, чтобы увидеть своё место"
		if net.own_rank_loading: status="Определяем ваше место…"
		elif not net.own_rank_error.is_empty(): status=net.own_rank_error
		elif not own.is_empty(): status="Сыграйте первый рейтинговый матч, чтобы получить место"
		txt(status,x+15,foot+32,870,19,D,1,true)

	if shape.pages>1:
		var nav=foot+76
		if page>0: btn(x,nav,184,46,"Назад","page",page-1,false,"",18)
		if page+1<shape.pages: btn(x+716,nav,184,46,"Далее","page",page+1,false,"",18)
		txt("%d–%d из %d  ·  %d / %d"%[page*LEADERBOARD_PER_PAGE+1,mini(entries.size(),(page+1)*LEADERBOARD_PER_PAGE),entries.size(),page+1,shape.pages],x+190,nav+23,520,18,D,1,true)

func draw_preview():
	if panel!="preview": return
	canvas=frame_node
	renderer.bind(canvas,glow)
	demo(info,Vector2(-270,60) if library_mode else Vector2.ZERO)

func demo(index,shift):
	var src=shift+Vector2(288,445)
	var foe=shift+Vector2(288,267)
	var ally=shift+Vector2(167,407)
	var side=shift+Vector2(399,298)
	var id=C.roster[index].id
	var a=C.ABILITIES[id]
	var samples={"chall":[src,ally],"pzh":[foe,foe],"amx30":[foe,foe],"leclerc":[foe,foe],"dcl":[ally],"fv":[ally],"berge":[ally],"caesar":[foe,side],"as90":[foe,side],"t90":[foe,foe],"bradley":[foe,foe,foe],"brem":[shift+Vector2(366,455)],
		"abrams":[src,ally,shift+Vector2(407,412)],"m113":[ally],"wz":[ally,src],"type99":[foe,side],
		"isu":[foe,side],"plz":[foe,side],"m109":[foe,side]}
	var targets=samples.get(id,[foe] if a.kind=="attack" else [src])
	Arena.tank(canvas,index,src,74,0.0)
	var shown=[src]
	for dst in targets:
		if dst in shown: continue
		shown.append(dst)
		Arena.tank(canvas,4 if id=="brem" else (12 if a.kind=="attack" else 0),dst,57,PI if a.kind=="attack" else 0.0)
	if preview_age<1.2: renderer.skill(id,src,targets,preview_age/1.2,src)

func draw_upgrades():
	if mode!="prep": return
	canvas=overlay
	var order=matchup_order()
	if wide_prep(): return # Upgrade markers now follow seats inside each pair.
	var gap=5
	var w=(-left-18-gap*(names.size()-1))/names.size()
	for i in range(1,upgrade_time.size()):
		if upgrade_time[i]<=0 or i>=players.size() or players[i].hp<=0: continue
		var x=left+9+order.find(i)*(w+gap)
		var gold=Color(G,.55+.4*sin((5-upgrade_time[i])*9))
		canvas.draw_rect(Rect2(x,5,w,48),gold,false,2)
		var event=advances[i]
		var caption="Ур. %d"%players[i].lv if event.level else ("★%d"%3 if event.three else "★2")
		rect(x+w-56,26,51,18,BG)
		txt(caption,x+w-56,35,51,12,G,1,true)

func lesson_state():
	if guide in [2,3]:
		return ("place" if players[0].slots.slice(15).count(null)<8 else "buy")
	return "battle" if guide==6 else "read"

func draw_lesson():
	var step=lesson_state()
	# Leave the top of the board free for the coach and the lower rows free for drops.
	var x=field_x+10
	var w=-x-16
	var y=grid_y+20
	var titles=["Задача командира","Как устроен магазин","Первая машина","Разведка","Синергия взвода","Экономика","Первый бой"]
	var texts=[
		"Сохраните свой штаб и победите трёх соперников. Каждый уцелевший танк наносит штабу урон по числу своих звёзд.",
		"Каждая карточка показывает цену, школу и роль. Купленный танк попадает в резерв. Три одинаковые машины одного ранга объединяются.",
		"Нажмите на подсвеченную карточку Т-55. Она стоит одну монету.",
		"Купите БМП-1. Две разные модели одной школы усилят друг друга.",
		"Т-55 и БМП-1 дают +16% прочности. Золотой значок показывает активную синергию. Нажмите на строку синергий после обучения. Повторы не считаются.",
		"Обновление меняет ассортимент. Опыт повышает лимит взвода. Заморозка сохраняет карточки. Каждые 8 монет дают ещё одну после боя.",
		"Нажмите «В бой». Танки атакуют сами. Зелёная полоска показывает прочность, жёлтая — ярость. При 100 ярости машина применяет способность."
	]
	var body=texts[guide]
	if step=="place": body="Перетащите танк из резерва в одну из трёх нижних строк. Можно просто нажать на свободную клетку, пока танк выбран."
	var allow=["done","options","music","sound"]
	if step=="buy": allow.append("buy")
	if step=="place": allow.append("slot")
	if step=="battle": allow.append("battle")
	buttons=buttons.filter(func(b):return b[1] in allow and (b[1]!="buy" or b[2]==guide-2))
	rect(x,y,w,226,Color("171b1dfa"),G,13)
	txt(titles[guide],x+18,y+28,w-116,20,G,0,true)
	txt("%d / 7"%(guide+1),x+w-90,y+28,70,15,D,2)
	lines(body,x+18,y+65,w-36,16)
	btn(x+14,y+168,151,46,"Пропустить","done")
	if step=="read":
		btn(x+w-164,y+168,150,46,"Далее","guide_next",0,true)
	else:
		txt({"place":"Выберите клетку","buy":"Купите машину","battle":"Начните бой"}[step],x+175,y+191,w-192,15,T,2,true)

func highlight_lesson():
	var focus=[]
	var step=lesson_state()
	if guide==0: focus=[Rect2(left+8,h-60,-left-16,54)]
	elif guide==1: focus=[Rect2(16,210,544,180)]
	elif step=="buy": focus=[Rect2(20+108*(guide-2),214,103,172)]
	elif step=="place":
		for j in range(15,23):
			if players[0].slots[j]: focus.append(slot_rect(j))
		focus.append(Rect2(field_x,grid_y+3*row,5*cell_w,3*row))
	elif guide==4: focus=[Rect2(10,115,554,28)]
	elif guide==5: focus=[Rect2(17,391,543,84)]
	elif guide==6: focus=[Rect2(261,h-66,303,55)]
	for r in focus:
		var pulse=(1+sin(ui_time*5))*.5
		overlay.draw_rect(r.grow(2+pulse*3),Color(G,.25+.35*pulse),false,3)
		overlay.draw_rect(r,Color(G,.05+.08*pulse))
		overlay.draw_rect(r,G,false,2)

# Career screens use the same modal canvas, touch coordinates and type as the knowledge base.
const BUILDS=[
	["Стальная стена","Броня впереди, ремонт за ней",[3,9,11,4,7]],
	["Артиллерийский кулак","САУ в тылу под прикрытием тяжёлых машин",[2,8,14,3,9]],
	["Мобильная группа","Разведка и основные танки",[1,10,13,0,5]],
	["Долгая оборона","Ремонт по центру, броня по флангам",[4,7,16,9,12]],
	["Общевойсковой взвод","Первая доступная армия и разные роли",[0,1,2,3,4,5]]]
var section=0
var tank_idx=0
var paint_angle=PI/2
var last_help=0

func dispatch_career(key,k):
	match key:
		"career_tab":
			if panel!="career":
				tank_idx=career.d.favorite
				preview_rank=1
				paint_angle=PI/2
			section=k
			career.reset_periods()
			show_panel("career")
		"career_report":
			if panel=="orders": return
			report_metric=""
			show_panel("report")
		"career_sort": report_metric=k
		"career_course": begin_course()
		"career_skip": leave_course()
		"career_order":
			if online_active:
				if online_can_edit() and k in choices: net.action("doctrine",{"slot":k})
			else: select_order(k)
		"career_option":
			if k=="tips": career.d.tips=not career.d.tips
		"career_build": career.d.build=k if career.d.build!=k else -1
		"career_rank": preview_rank=k
		"career_select":
			tank_idx=k
			career.d.favorite=tank_idx
		"career_rotate":
			if tank_idx>=18 or tank_idx in career.LEGENDS: legend_target+=PI/4
			else: paint_angle+=PI/2
		"career_legend":
			if not career.LEGENDS.has(k): return
			if panel!="legends": legend_from_account=false
			tank_idx=k
			legend_yaw=-.53
			legend_target=legend_yaw
			show_panel("legends")
		"career_spin": legend_target+=float(k)*PI/4
		"career_goal":
			if panel=="legends": career.select_goal(tank_idx,int(k))
		"career_goal_open":
			legend_from_account=panel=="account"
			var active=career.active_goal()
			tank_idx=int(active[0]) if not active.is_empty() else career.first_open_legend()
			legend_yaw=-.53
			legend_target=legend_yaw
			show_panel("legends")
		"career_legend_apply":
			if panel=="legends" and career.legend_unlocked(tank_idx):
				career.model(tank_idx).legend=not career.legend_equipped(tank_idx)
				career.d.favorite=tank_idx
				last_party_presence=-1
		"career_paint":
			preview_paint=career.model(tank_idx).paint
			show_panel("paints")
		"career_swatch": preview_paint=k
		"career_apply":
			if preview_paint in career.paints(tank_idx):
				career.model(tank_idx).paint=preview_paint
				career.model(tank_idx).legend=false
				last_party_presence=-1
				show_panel("career")
		"career_pin":
			if k in career.d.pins: career.d.pins.erase(k)
			elif k in career.d.medals:
				if career.d.pins.size()==3: career.d.pins.pop_front()
				career.d.pins.append(k)
	career.save()

func draw_extension():
	if panel=="career" and section==0:
		draw_hangar()
		return
	var x=-240
	rect(x,122,1056,640,P,L,9)
	if panel=="report":
		draw_report()
		return
	if panel=="orders":
		txt("Доктрина  /  Раунд %d"%turn,x+32,180,770,29,G,0,true)
		txt("Выберите один бонус до конца партии. Повторений нет.",x+32,236,960,19,W,0)
		for n in choices.size():
			var id=choices[n]
			var xx=x+28+n*336
			rect(xx,287,322,284,BG,L)
			icon(["shield","cross","timer","heavy","main","support","artillery","recon","insignia"][id],xx+125,310,72,G)
			txt(Doctrine.ITEMS[id][0],xx+6,417,310,21,W,1,true)
			txt(Doctrine.ITEMS[id][1],xx+4,456,314,16,T)
			btn(xx+18,491,286,58,"Принять","career_order",id,false)
		txt("До боя: %d с  ·  Если не выбрать — первый вариант"%ceili(clock),x+28,612,1000,18,G)
		txt("Уже действуют  ·  "+order_names(),x+28,682,1000,18,D)
		return
	wide_header(x,122,1056,career.rank_name(),"Опыт %d   /   Раундов %d   /   Прогресс на этом устройстве"%[career.d.xp,career.d.rounds],"insignia")
	for n in 5:
		btn(x+20+n*204,216,198,50,["Ангар","Медали","Задания","Сборки","Сезон"][n],"career_tab",n,section==n,"",17)
	match section:
		1:
			txt("Нажмите на полученную медаль, чтобы закрепить её в профиле  ·  до трёх",x+27,296,1000,16,D,0)
			for j in career.MEDALS.size():
				var xx=x+24+j%2*506
				var yy=322+j/2*69
				var earned=j in career.d.medals
				rect(xx,yy,497,62,BG,G if j in career.d.pins else L)
				icon("trophy" if earned else "lock",xx+12,yy+12,36,G if earned else D)
				txt(career.MEDALS[j][0],xx+58,yy+19,427,17,T if earned else W,0,true)
				txt(career.MEDALS[j][1],xx+58,yy+43,427,14,D,0)
				if earned: hot(xx,yy,497,62,"career_pin",j)
		2:
			for j in 6:
				var xx=x+25+j/3*505
				var yy=360+j%3*109
				var goal=career.GOALS[j]
				if j%3==0: txt("Сегодня" if not j else "На этой неделе",xx,318,490,22,G,0,true)
				var v=(career.d.daily if j<3 else career.d.weekly)[j%3]
				rect(xx,yy,490,96,BG,L)
				txt(goal[0],xx+14,yy+23,306,18,W,0,true)
				txt("Получено" if v>=goal[2] else "+%d опыта"%goal[3],xx+314,yy+23,160,16,T,2)
				txt("%s   %d / %d"%[goal[1],v,goal[2]],xx+14,yy+54,462,16,D,0)
				bar(xx+14,yy+76,462,float(v)/goal[2],T)
			txt("Награды начисляются сразу. Смена дня и недели — в полночь по Москве, неделя с понедельника.",x+25,714,1006,16,D)
		3:
			for j in BUILDS.size():
				var y=286+89*j
				var b=BUILDS[j]
				rect(x+22,y,1010,81,BG,G if career.d.build==j else L)
				txt(b[0],x+38,y+24,370,19,G,0,true)
				txt(b[1],x+38,y+55,510,15,D,0)
				var available=available_build(j)
				for n in available.size(): Arena.tank(canvas,available[n],Vector2(x+514+n*53,y+40),44,.2)
				btn(x+836,y+14,180,53,"Снять" if career.d.build==j else "Подсвечивать","career_build",j,career.d.build==j)
		4:
			txt("Полярный фронт  ·  23 декабря — 10 января включительно",x+28,329,990,24,G,0,true)
			txt(("Сезонный опыт" if Winter.active_at(Time.get_unix_time_from_system()) else "Архив") +"   %d / 500"%mini(career.d.winter,500),x+28,382,990,19,W,0)
			bar(x+28,409,990,minf(1,career.d.winter/500.0),A)
			for j in 5:
				var xx=x+28+j*200
				var unlocked=career.d.rewards>j
				rect(xx,462,190,192,BG,T if unlocked else L)
				icon(["level","insignia","box","shield","trophy"][j],xx+63,484,64,T if unlocked else D)
				txt(["+50 опыта","+100 опыта","Полярный окрас","+200 опыта","Медаль"][j],xx,580,190,17,W)
				txt("Получено" if unlocked else str(100*(j+1))+" очков",xx,620,190,15,G)
			txt("Опыт раундов и заданий идёт в сезон. Призы не усиливают технику.",x+28,704,990,17,D)

func order_names():
	return "  ·  ".join(orders[0].map(func(id):return Doctrine.ITEMS[id][0])) if orders[0].size() else "нет"

var preview_rank=1
func hangar_bay(area):
	# Floodlit maintenance bay with floor markings and recessed overhead doors.
	var x=area.position.x
	var y=area.position.y
	var w=area.size.x
	var floor_y=area.end.y-86
	rect(x,y,w,area.size.y,Color("121b21"),L,5)
	for j in 16:
		canvas.draw_line(Vector2(x+6,y+9+j*13),Vector2(x+w-6,y+9+j*13),Color("202e35"),2)
	for j in 5:
		var col=x+15+j*(w-30)/4.0
		canvas.draw_rect(Rect2(col-5,y+4,10,floor_y-y),Color("0f181e"))
		canvas.draw_rect(Rect2(col-3,y+4,2,floor_y-y),Color("445057"))
		if j%2:
			var points=PackedVector2Array([Vector2(col-44,y+9),Vector2(col+44,y+9),Vector2(col+140,floor_y+26),Vector2(col-140,floor_y+26)])
			canvas.draw_colored_polygon(points,Color("98cdf209"))
			canvas.draw_texture_rect(glow,Rect2(col-138,y-4,276,175),false,Color("b6eaff36"))
			canvas.draw_rect(Rect2(col-42,y+9,84,3),Color("cff4ff"))
	canvas.draw_rect(Rect2(x+1,floor_y,w-2,85),Color("2b363b"))
	for j in 4:
		canvas.draw_line(Vector2(x+1,floor_y+j*j*8),Vector2(x+w-1,floor_y+j*j*8),Color("1a262b"),2)
	for j in range(-3,4):
		canvas.draw_line(Vector2(x+w*.5+j*61,floor_y),Vector2(x+w*.5+j*105,area.end.y-1),Color("172126"),1.5)
	for j in 20:
		var start=Vector2(x+14+j*(w-25)/20.0,area.end.y-12)
		canvas.draw_line(start,start+Vector2(10,-6),Color("b99150"),4)
	canvas.draw_texture_rect(glow,Rect2(x+40,floor_y-65,w-80,136),false,Color("080d12cc"))

func draw_hangar():
	var m=career.model(tank_idx)
	var d=C.roster[tank_idx]
	var lv=career.level(tank_idx)
	var x=-245.0
	var y=119.0
	rect(x,y,1066,646,Color("10181d"),L,8)
	icon("insignia",x+16,130,36,G)
	txt("АНГАР",x+62,148,146,23,W,0,true)
	for j in 4:
		btn(x+206+j*151,128,142,41,["Медали","Задания","Сборки","Сезон"][j],"career_tab",j+1,false,"",16)
	btn(574,128,168,41,"Легенды","career_legend",tank_idx if tank_idx in career.LEGENDS else 5,true,"insignia",16)
	small("close",755,127,"close")
	hangar_bay(Rect2(-230,183,654,320))
	icon(d.nation,-210,203,36)
	txt(d.name,-163,219,284,29,W,0,true)
	txt(C.ROLES[d.role].name+"   /   "+TIERS[d.cost],-207,259,330,16,G,0,true)
	for j in 3:
		btn(200+j*71,202,65,39,"★".repeat(j+1),"career_rank",j+1,preview_rank==j+1,"",16)
	var side=absf(sin(paint_angle))>.75
	if tank_idx>=18 or tank_idx in career.LEGENDS:
		legend_preview(tank_idx,Rect2(-153,242,504,246),career.legend_equipped(tank_idx),m.paint,preview_rank)
	else:
		draw_armour(tank_idx,Vector2(94,369),336 if side else 185,paint_angle,preview_rank,0)
	hot(-223,278,626,170,"career_rotate")
	btn(262,444,144,41,"Ракурс","career_rotate",0,false,"refresh",15)
	rect(438,183,368,320,Color("1c272d"),L,6)
	txt("МАСТЕРСТВО",457,211,210,16,D,0,true)
	txt("%d / 30"%lv,666,211,120,21,G,2,true)
	bar(458,235,328,1.0 if lv==30 else (m.xp%50)/50.0,G)
	txt("Максимальный уровень" if lv==30 else "До уровня %d ещё %d опыта"%[lv+1,50-m.xp%50],458,259,325,14,D,0)
	for j in 4:
		var xx=457+j%2*171
		var yy=300+j/2*60
		txt(["Раунды","Победы","Уничтожено","Ремонт"][j],xx,yy,150,14,D,0)
		txt(str([m.rounds,m.wins,m.kills,m.repair][j]),xx,yy+24,150,21,W,0,true)
	txt("Урон  %d    /    Лучший ранг  %d"%[m.damage,m.max_star],457,414,326,15,A,0)
	if tank_idx in career.LEGENDS:
		btn(455,439,139,49,"Окраски","career_paint",0,false,"",16)
		btn(601,439,188,49,LegendModel.SCHEMES[tank_idx][0],"career_legend",tank_idx,true,"",16)
	else:
		btn(455,439,334,49,"Все окраски  ·  "+career.PAINT[m.paint],"career_paint",0,false,"arrow",16)
	for j in 6:
		var nation=C.NATIONS.keys()[j]
		btn(-230+j*174,519,166,47,C.NATIONS[nation].name,"career_select",j*6,tank_idx/6==j,nation,17)
	for n in 6:
		var idx=tank_idx/6*6+n
		var xx=-230+n*174
		var chosen=idx==tank_idx
		rect(xx,580,166,166,Color("373124") if chosen else Color("1e2a30"),G if chosen else L,6)
		if chosen: canvas.draw_rect(Rect2(xx+3,581,160,3),G)
		Syn.draw_symbol(canvas,C.roster[idx].role,xx+9,591,22,A)
		txt("Ур. "+str(career.level(idx)),xx+56,601,97,15,G if chosen else D,2,true)
		draw_armour(idx,Vector2(xx+83,656),113,PI/2,1,0)
		txt(C.roster[idx].name,xx+5,722,156,18,W,1,true)
		hot(xx,580,166,166,"career_select",idx)

var report_metric=""
const METRICS=["dealt","taken","blocked","repaired","kills"]
const HEADINGS=["Урон","Принято","Щит","Ремонт","Убито"]
func draw_scores(rows,top,step,interactive=false):
	for j in 5:
		var x=159+j*126
		var active_sort=interactive and report_metric==METRICS[j]
		txt(HEADINGS[j]+(" ↓" if active_sort else ""),x,top,120,16,G if active_sort else D,1,true)
		if interactive: hot(x,top-20,120,40,"career_sort",METRICS[j])
	txt("Место   /   Машина",-196,top,315,16,D,0,true)
	for j in rows.size():
		var r=rows[j]
		var y=top+22+step*j
		rect(-214,y,1004,step-3,Color("353026") if j==0 else (BG if j%2 else Color("1b2328")),Z,4)
		txt(str(j+1),-212,y+step*.48,44,18,G if not j else D,1,true)
		draw_armour(r.i,Vector2(-128,y+step*.47),step*1.07,PI/2,r.star,0 if not r.side else -1)
		txt(C.roster[r.i].name,-81,y+step*.47,147,17,W,0,true)
		txt("★".repeat(r.star),64,y+step*.47,84,15,G)
		for n in 5:
			txt(str(roundi(r[METRICS[n]])),159+n*126,y+step*.47,120,18,[W,D,A,T,G][n],1,true)

func draw_result():
	rect(-240,122,1056,640,P,L,9)
	var rows=career.standings_for(0) if career.number==turn else []
	var col=T if last_damage>0 else (R if last_damage<0 else G)
	rect(-240,122,1056,72,Color("141e23"),L)
	icon("trophy",-215,136,42,col)
	txt(finish_text,-157,148,445,26,col,0,true)
	txt("Раунд %d   /   Штаб %d из 50   /   %s %d"%[turn,players[0].hp,"Получено" if last_damage<0 else "Нанесено",absi(last_damage)],-156,177,500,15,W,0)
	txt("+%d мон.    +%d опыта    Серия %d"%[report[0],report[3],players[0].streak],333,146,453,19,G,2,true)
	txt("База %d    Запас +%d    Бонусы +%d"%[report[0]-report[1]-report[2],report[1],report[2]],333,176,453,15,D,2)
	if rows.size():
		var lead=rows[0]
		rect(-214,207,436,118,Color("172329"),L)
		for stripe in 7:
			canvas.draw_line(Vector2(-210,215+stripe*17),Vector2(217,215+stripe*17),Color("22343e"),1)
		draw_armour(lead.i,Vector2(-6,263),153,PI/2,lead.star,0)
		txt("MVP   /   "+C.roster[lead.i].name+"   "+"★".repeat(lead.star),248,234,520,24,G,0,true)
		txt("Урон %d    Принято %d    Ремонт %d"%[roundi(lead.dealt),roundi(lead.taken),roundi(lead.repaired)],248,272,541,17,W,0,true)
		txt("Места по вкладу в бой",248,304,520,15,D,0)
		draw_scores(rows,349,mini(58,304/rows.size()))
	else:
		txt("В этом раунде нет данных о технике",-214,432,1004,21,D)
	if career.number==turn and career.rows.size(): btn(-214,691,240,52,"Подробный отчёт","career_report",0,false,"trophy")
	if course_active:
		txt("Курс пройден · Учебный окрас открыт" if turn==2 else "Далее — опыт и расширение взвода",43,718,457,17,T)
		btn(520,691,270,52,"В меню" if turn==2 else "Далее","next",0,true)
	elif online_active:
		var status="Рейтинг сохраняется…" if online_rating==null else "Рейтинг %+d"%online_rating
		if mode!="end": status="Восстанавливаем связь…" if online_reconnecting else "Далее через %d с"%ceili(result_wait)
		txt(status,48,718,438,18,T)
		btn(509,691,281,52,"В меню" if mode=="end" else "Покинуть матч","online_leave",0,mode=="end")
	elif mode=="end": btn(509,691,281,52,"В меню","menu",0,true)
	else:
		btn(269,691,247,52,"Покинуть матч","local_leave")
		btn(529,691,261,52,"Далее","next",0,true)

func draw_report():
	wide_header(-240,122,1056,"Отчёт   /   Раунд %d"%career.number,"Нажмите на показатель для сортировки. Вклад учитывает урон, защиту, ремонт и уничтожения.","trophy")
	for j in 2: btn(-215+j*212,215,203,47,["Наш взвод","Противник"][j],"page",j,page==j)
	btn(219,215,181,47,"По вкладу","career_sort","",report_metric=="")
	if online_active and mode!="end": txt("До смены фазы  %d с"%ceili(clock if mode=="prep" else result_wait),415,238,357,16,G,2)
	draw_scores(career.standings_for(page,report_metric),290,43,true)
	for j in mini(3,career.notes.size()): txt(career.notes[j],-195,673+j*28,964,16,T,0)

func available_build(index):
	var sample=BUILDS[index][2]
	if mode=="menu": return sample
	if index==4:
		var key="ru" if "ru" in armies else armies[0]
		var base=C.NATIONS.keys().find(key)*6
		return range(base,base+6)
	var result=[]
	for wanted in sample:
		var role=C.roster[wanted].role
		var pick=-1
		for j in C.roster.size():
			var unit=C.roster[j]
			if unit.nation not in armies or unit.role!=role or j in result: continue
			if j==wanted:
				pick=j
				break
			if pick<0 or abs(unit.cost-C.roster[wanted].cost)<abs(C.roster[pick].cost-C.roster[wanted].cost): pick=j
		if pick>=0: result.append(pick)
	return result

func shop_tag(p,i):
	var build=career.d.build
	var prefix="◆ " if build>=0 and build<BUILDS.size() and i in available_build(build) else ""
	if p.slots.count({"i":i,"star":1})>=2: return prefix+"Объединение"
	var board=p.slots.slice(0,15)
	if null in board:
		var before=Syn.entries(board)
		board[board.find(null)]={"i":i,"star":1}
		var after=Syn.entries(board)
		for j in before.size():
			if after[j].level>before[j].level:
				return prefix+("Усиление" if before[j].level else "Синергия")
	return "◆ Сборка" if prefix!="" else ""

func draw_prediction():
	var k=drag_slot if drag_slot>=0 else selected
	if view or k<0 or supply_visible() or not players[0].slots[k]: return
	var place=slot_at(pointer) if drag_slot>=0 else k
	if place<0 or place>=15: return
	var d=C.roster[players[0].slots[k].i]
	var src=Vector2(place%5,3+place/5)
	var target=null
	var nearest=INF
	var enemy=seen(pairs[0][1])
	for j in 30:
		var p=Vector2(j%5,j/5)
		var dist=src.distance_to(p)
		var cell=Rect2(field_x+p.x*cell_w+3,grid_y+p.y*row+3,cell_w-6,row-6)
		if dist<=d.range: canvas.draw_rect(cell,Color(G,.12))
		if d.role=="support" and j>=15 and dist<=3.2: canvas.draw_rect(cell,T,false,2)
		if j<15 and pairs[0][0]!=pairs[0][1] and enemy[14-j] and dist<nearest:
			nearest=dist
			target=cell.get_center()
	if target!=null:
		var origin_pt=slot_rect(place).get_center()
		canvas.draw_dashed_line(origin_pt,target,G,3,9)
		canvas.draw_arc(target,26,0,TAU,28,R,3)
		if d.role=="artillery" or d.id=="type99":
			var reach=2.8 if d.id=="type99" else 1.4
			for j in 15:
				var mid=Vector2(field_x+(j%5+.5)*cell_w,grid_y+(j/5+.5)*row)
				if ((mid-target)/Vector2(cell_w,row)).length()<=reach:
					canvas.draw_rect(Rect2(mid-Vector2(cell_w,row)*.46,Vector2(cell_w,row)*.92),R,false,2)
		txt("Прогноз по разведке",field_x,grid_y+14,230,14,G,0,true)

func draw_armour(i,pos,size,angle,rank,seat):
	var tint=Color.WHITE
	var marks=0
	if seat>0 and online_active and players[seat].get("styles",[]).size()==C.roster.size():
		var code=clampi(int(players[seat].styles[i]),0,23)
		if code>=20 and i in career.LEGENDS:
			Arena.legend(canvas,i,pos,size,angle,rank,code%4)
			return
		if code>=20: code=0
		tint=career.COLORS[code/4]
		marks=code%4
	if seat==0:
		var m=career.model(i)
		tint=career.COLORS[m.paint]
		var lv=career.level(i)
		marks=int(lv>=5)+int(lv>=15)+int(lv>=25)
		if career.legend_equipped(i):
			Arena.legend(canvas,i,pos,size,angle,rank,marks)
			return
	Arena.tank(canvas,i,pos,size,angle,tint,true,rank,marks)

func draw_damage(pos,size,hp):
	if hp>37: return
	for n in (1 if hp>25 else 3):
		var p=pos+Vector2(-.22+n*.17,-.04+n*.015)*size
		canvas.draw_polyline(PackedVector2Array([p,p+Vector2(4,5),p+Vector2(1,10),p+Vector2(7,16)]),BG,2,true)
		if hp<=25:
			var phase=fposmod(Time.get_ticks_msec()*.0005+n*.33,1.0)
			Visuals.effect(canvas,2,p-Vector2(0,phase*22),size*.52,.7-phase*.5,phase,Color("645953"))
		if hp<=12: Visuals.effect(canvas,1,p,size*(.31 if hp else .74),.78)
	if hp==0: canvas.draw_circle(pos,size*.24,Color("100f11a0"))

func update_tips():
	if not active or players.is_empty() or mode!="prep" or panel!="" or tutorial or view or players[0].hp<=0: return
	var p=players[0]
	if course_active or not career.d.tips or msg!="" or Time.get_ticks_msec()<last_help: return
	last_help=Time.get_ticks_msec()+750
	var tips=["8 монет в запасе дают +1 к доходу.","Третья копия повышает ранг машины.","Ромб в магазине отмечает выбранную сборку.","Скройте магазин для прогноза цели при переносе."]
	for n in 4:
		if n in career.d.shown: continue
		if n==0 and p.coins<8: continue
		if n==1 and not shop.any(func(i):return i>=0 and p.slots.count({"i":i,"star":1})>=2): continue
		if n==2 and career.d.build<0: continue
		if n==3 and (turn<2 or not count_field(p)): continue
		career.d.shown.append(n)
		career.save()
		last_help=Time.get_ticks_msec()+9000
		notice(tips[n])
		break


# Two scripted offers. Board, shop, movement, XP, settlement and combat are the match's own.
func begin_course():
	if online_active or mode!="menu": return
	course_active=true
	start()
	net.track_event(operation,"course_start")
	players[0].coins=12
	course_setup()

func course_setup():
	shop=[0,0,0,1,6] if turn==1 else [3,0,6,1,12]
	var foe=players[pairs[0][1]]
	foe.slots.fill(null)
	foe.slots[7]={"i":6,"star":1}
	if turn==2: foe.slots[9]={"i":6,"star":1}
	upgrade_time.fill(0)
	redraw()

func leave_course():
	if course_active and activity_course_finished!=operation: net.track_event(operation,"course_leave")
	reset_input()
	clear_owned_card()
	course_active=false
	menu_open=false
	mode="menu"
	panel=""
	fields=[]
	pairs=[]
	players=[]
	selected=-1
	career.clear_report()
	profile.taught=true
	profile.save()
	redraw()

func course_goal():
	var p=players[0]
	var n=count_field(p)
	if turn==1:
		if n==0 and not p.slots[15]: return ["buy",0,"Купите Т-55 в магазине. Машина попадёт в резерв."]
		if n==0: return ["slot",7,"Перетащите Т-55 из резерва в центр или нажмите на него и выберите «Переместить»."]
		if shop[1]>=0: return ["buy",1,"Купите второй Т-55. Для повышения ранга нужны три одинаковые машины."]
		if shop[2]>=0: return ["buy",2,"Купите третий Т-55. Все три объединятся в одну машину второго ранга."]
		if shop[3]>=0: return ["buy",3,"Добавьте БМП-1. Разные машины одной школы дают бонус взводу."]
		if n<2: return ["slot",3,"Выставьте БМП-1 на подсвеченную клетку. Справа появится бонус школы."]
		return ["battle",0,"Оставьте 8 монет для бонуса +1. Нажмите «В бой». Машины сражаются сами."]
	if p.lv<3: return ["xp",0,"За бой вы получили 1 опыт. Купите ещё 2 за 3 монеты, чтобы открыть третье место."]
	if shop[0]>=0: return ["buy",0,"Купите Т-72. Тяжёлый танк прикроет остальные машины."]
	if n<3: return ["slot",2,"Поставьте Т-72 перед Т-55 в подсвеченную клетку."]
	return ["battle",0,"Начните второй бой. Следите за щитом Т-72 и здоровьем штабов."]

func draw_course_hint():
	if panel!="": return
	if mode=="battle":
		buttons=[]
		btn(450,6,116,44,"Выйти","career_skip")
		return
	var goal=course_goal()
	buttons=buttons.filter(func(b):
		if b[1]!=goal[0]: return false
		if b[1]=="slot": return b[2]==15 if selected<0 else b[2]==goal[1]
		return b[1]!="buy" or b[2]==goal[1])
	for b in buttons: canvas.draw_rect(b[0].grow(-2),G,false,3)
	if goal[0]=="slot": canvas.draw_rect(slot_rect(goal[1]).grow(-2),G,false,3)
	rect(left,0,576-left,57,Color("141b20"),L,0)
	txt("КМБ   %d / 2"%turn,left+15,17,147,17,G,0,true)
	txt("%d мон. · ур. %d"%[players[0].coins,players[0].lv],left+15,40,150,15,W,0)
	txt(goal[2],left+166,28,257-left,17,W,0,true)
	btn(437,6,129,44,"Пропустить","career_skip")

var social_tab=0
var contacts={}
var social_note=""
var friend_view="list"
var friend_selected={}
var friend_messages:Array=[]
var friend_unread={}
var friend_chat_page=0
var friend_chat_status=""
var friend_sent_text=""
var party_notice=""
var next_social_refresh=0

func _direct_received(kind:String,data:Dictionary):
	var target=data.get("target","")
	if kind=="direct_message" and (panel!="friends" or friend_view!="chat" or target!=friend_selected.get("id","")):
		if data.get("message",{}).get("sender")!=net.profile.get("id"): friend_unread[target]=true
		redraw()
		return
	if panel!="friends" or friend_view!="chat" or target!=friend_selected.get("id",""): return
	if kind=="direct_error":
		if name_edit.text=="" and friend_sent_text!="": name_edit.text=friend_sent_text
		friend_sent_text=""
		friend_chat_status="Пишите чуть медленнее" if data.get("code")=="CHAT_WAIT" else "Переписка доступна только друзьям"
	elif kind=="direct_history":
		var incoming:Array=data.get("messages",[])
		for m in friend_messages:
			if not incoming.any(func(row):return row.id==m.id): incoming.append(m)
		friend_messages=incoming
		friend_chat_status=""
	elif kind=="direct_message":
		var m=data.get("message",{})
		if m.get("sender")==net.profile.get("id"): friend_sent_text=""
		if not friend_messages.any(func(row):return row.id==m.get("id","")): friend_messages.append(m)
		friend_chat_status=""
		friend_chat_page=0
	friend_messages=friend_messages.slice(maxi(0,friend_messages.size()-50))
	redraw()

func draw_social():
	rect(-240,122,1056,640,P,L,9)
	if friend_view!="list":
		draw_friend_detail()
		return
	var ready=net.is_authorized() and net.supports_social
	var members:Array=net.party_state.get("members",[])
	var invitation=net.party_state.get("invite")
	wide_header(-240,122,1056,"Друзья","Личные сообщения  ·  Совместный рейтинговый бой","friends")
	if ready:
		btn(192,212,182,48,"Добавить","friend_add",0,true)
	else: txt("Подключитесь к серверу",-214,236,600,18,D,0)
	btn(388,212,166,48,"Обновить","friend_refresh",0,false,"refresh")
	for j in 4:
		btn(-214+j*194,274,184,44,["Друзья · %d"%contacts.get("friends",[]).size(),"Соперники","Входящие · %d"%contacts.get("incoming",[]).size(),"Исходящие"][j],"friend_tab",j,social_tab==j,"",15)
	var items:Array=contacts.get(["friends","recent","incoming","outgoing"][social_tab],[]) if ready else []
	page=clampi(page,0,maxi(0,(items.size()-1)/4))
	txt(social_note if social_note!="" else ["Ваши контакты","Последние соперники","Заявки в друзья","Отправленные заявки"][social_tab],-210,344,756,16,G,0)
	if items.is_empty():
		rect(-214,365,756,294,BG,L)
		icon("friends",124,419,60,D)
		txt(["Добавьте друга по позывному","Пока нет соперников","Нет входящих заявок","Нет исходящих заявок"][social_tab],-204,514,736,19,W)
		if social_tab==0: txt("После подтверждения вы сможете общаться и играть вместе.",-204,549,736,16,D)
	for i in range(page*4,mini(items.size(),page*4+4)):
		var person=items[i]
		var y=363+i%4*77
		rect(-214,y,756,70,BG,L)
		icon("friends",-202,y+16,31,T if person.get("online",false) else D)
		txt(leaderboard_nick(person.name,248,true),-157,y+21,248,20,W,0,true)
		var subtitle=person.get("note","")
		if subtitle=="": subtitle="Рейтинг %d"%int(person.rating)+" · "+("В сети" if person.get("online",false) else "Не в сети")
		else: subtitle="Заметка: "+subtitle
		txt(leaderboard_nick(subtitle,285,false),-157,y+47,285,14,D,0)
		var state=social_tab
		if state==1:
			for j in [0,2,3]:
				if contacts.get(["friends","recent","incoming","outgoing"][j],[]).any(func(f):return f.id==person.id): state=j
		if state==0 and social_tab==0:
			var in_group=members.any(func(m):return m.id==person.id)
			if net.supports_party and not in_group and (members.is_empty() or net.party_state.leader==net.profile.id and members.size()<4):
				btn(142,y+9,52,52,"+","friend_party",["invite",person.id],true,"",27)
			else: txt("✓" if in_group else "—",142,y+34,52,18,D)
			if net.supports_direct:
				btn(202,y+9,101,52,"Чат"+(" •" if friend_unread.has(person.id) else ""),"friend_chat",person,false,"",16)
				btn(311,y+9,110,52,"Заметка","friend_note",person,false,"",15)
			btn(429,y+9,104,52,"Удалить","friend_remove",person,false,"",15)
		elif state==2:
			btn(208,y+9,158,52,"Отклонить","friend_change",["remove",person.name,person.id])
			btn(374,y+9,159,52,"Принять","friend_change",["add",person.name,person.id],true)
		elif social_tab==1 and state in [0,3]:
			txt("В друзьях" if state==0 else "Отправлено",270,y+35,250,16,T)
		else:
			btn(354,y+9,179,52,"Добавить" if state==1 else "Отозвать","friend_change",["add" if state==1 else "remove",person.name,person.id],state==1)
	if page>0: btn(-214,684,130,44,"Назад","page",page-1)
	if (page+1)*4<items.size(): btn(412,684,130,44,"Далее","page",page+1)
	txt("%d / %d"%[page+1,maxi(1,ceili(items.size()/4.0))],-84,705,496,15,D)
	rect(564,212,224,516,Color("141c20"),L,8)
	txt("МОЯ ГРУППА",576,238,200,16,G,0,true)
	if invitation is Dictionary:
		txt("Приглашает",576,277,200,15,D,0)
		txt(leaderboard_nick(invitation.name,200,true),576,307,200,19,W,0,true)
		btn(576,329,200,46,"Принять","friend_party",["accept",invitation.id],true)
		btn(576,384,200,46,"Отклонить","friend_party",["decline",invitation.id])
	elif not net.supports_party:
		lines("Совместный подбор доступен после обновления сервера.",576,286,200,15)
	else:
		var roster=members if not members.is_empty() else [{"id":net.profile.get("id",""),"name":profile.me.name}]
		for j in 4:
			var yy=260+j*68
			rect(576,yy,200,60,BG,L)
			if j<roster.size():
				var m=roster[j]
				txt(leaderboard_nick(m.name,181,true),585,yy+20,182,15,W,0,true)
				txt("Лидер" if j==0 else "Участник",585,yy+43,182,13,T,0)
			else: txt("+  Свободное место",581,yy+30,190,14,D)
		if not members.is_empty(): btn(576,541,200,43,"Выйти из группы","friend_party",["leave",""],false,"",15)
		if members.is_empty() or net.party_state.get("leader","")==net.profile.get("id",""):
			btn(576,592,200,55,"В рейтинг","online_join",0,true,"cross",20)
		else: txt("Поиск запускает лидер",575,619,202,14,D)
		txt("До 4 участников",576,661,200,14,D)
		if party_notice!="" or online_status!="": lines(party_notice if party_notice!="" else online_status,576,682,200,13)

func draw_friend_detail():
	var name=friend_selected.get("name","Друг")
	wide_header(-240,122,1056,name,"Личный чат" if friend_view=="chat" else "Заметка видна только вам" if friend_view=="note" else "Удаление из друзей","friends")
	btn(-214,211,154,44,"Назад","friend_back",0,false,"arrow",16)
	if net.supports_safety: btn(-50,211,228,44,"Жалоба / блок","player_safety",friend_selected,false,"",15)
	if friend_view=="note":
		txt("Как вы знаете этого игрока?",-214,302,950,22,W,0,true)
		btn(578,350,210,52,"Сохранить","friend_note_save",0,true)
		txt("Позывной останется прежним.",-214,429,1002,17,D,0)
	elif friend_view=="remove":
		txt("Удалить "+name+" из друзей?",-214,382,1002,25,W)
		txt("Личный чат и приглашения станут недоступны.",-214,426,1002,17,D)
		btn(52,490,216,58,"Отмена","friend_back")
		btn(282,490,216,58,"Удалить","friend_remove_confirm",0,true)
	else:
		rect(-214,268,1002,376,BG,L)
		if not net.is_authorized(): txt("Нет связи с сервером",-204,444,982,20,D)
		elif friend_messages.is_empty(): txt(friend_chat_status if friend_chat_status!="" else "Начните общение с другом",-204,444,982,20,D)
		var total=friend_messages.size()
		friend_chat_page=clampi(friend_chat_page,0,maxi(0,(total-1)/4))
		var end=maxi(0,total-friend_chat_page*4)
		var start=maxi(0,end-4)
		for i in range(start,end):
			var m=friend_messages[i]
			var mine=m.get("sender")==net.profile.get("id")
			var yy=276+(i-start)*91
			var xx=22 if mine else -202
			rect(xx,yy,764,85,Color("243d38") if mine else Color("27343d"),Z,7)
			txt("Вы" if mine else name,xx+12,yy+14,740,13,T if mine else G,0,true)
			var body=str(m.get("text",""))
			# Wrap at glyph boundaries as well as spaces, so even long unbroken text stays inside the bubble.
			var line=""
			var line_y=yy+33
			for c in body:
				if F.get_string_size(line+c,0,-1,15).x>736:
					txt(line,xx+12,line_y,740,15,W,0)
					line=""
					line_y+=19
				line+=c
			txt(line,xx+12,line_y,740,15,W,0)
			if not mine and net.supports_safety: btn(xx+700,yy+3,56,28,"!","direct_report",m,false,"",14)
		if total>4 and end<total: btn(624,211,164,44,"Новые","friend_chat_page",friend_chat_page-1)
		if start>0: btn(451,211,164,44,"Ранее","friend_chat_page",friend_chat_page+1)
		if net.is_authorized(): btn(578,664,210,52,"Отправить","friend_send",0,true)
		if friend_chat_status!="": txt(friend_chat_status,-208,736,990,14,D)

const LegendView=preload("res://legend_view.gd")
const LegendModel=preload("res://legend_model.gd")
var legend_from_account=false
var legend_view=null
var legend_yaw=-.53
var legend_target=-.53

func legend_preview(i,area,kit=true,paint=0,rank=1):
	var tint=Color.WHITE if kit else career.COLORS[paint]
	if DisplayServer.get_name()=="headless":
		if i>=18: Arena.tank(canvas,i,area.get_center(),area.size.y*1.24,PI*.5,tint,true,rank)
		else: Arena.legend(canvas,i,area.get_center(),area.size.y*1.24,PI*.5,rank,0,tint,kit)
		return
	if legend_view==null:
		legend_view=LegendView.new()
		add_child(legend_view)
	legend_view.display(i,legend_yaw,false,kit,rank)
	var shadow_size=Vector2(area.size.x*.85,area.size.y*.32)
	canvas.draw_texture_rect(glow,Rect2(area.get_center()+Vector2(-30,area.size.y*.31)-shadow_size*.5,shadow_size),false,Color("000000df"))
	canvas.draw_texture_rect(legend_view.get_texture(),area,false,tint)

func draw_legends():
	var scheme=LegendModel.SCHEMES[tank_idx]
	var owned=career.legend_unlocked(tank_idx)
	var active_skin=career.legend_equipped(tank_idx)
	rect(-240,122,1056,640,Color("131b20"),L,9)
	wide_header(-240,122,1056,"Легендарные облики","Бессрочные задания. Нажмите на невыполненное, чтобы отслеживать его.","insignia")
	hangar_bay(Rect2(-214,217,602,337))
	var hue=Color(scheme[3])
	canvas.draw_texture_rect(glow,Rect2(-210,222,595,325),false,Color(hue,.19))
	txt(C.roster[tank_idx].name,-192,246,165,21,hue,0,true)
	txt(scheme[0],-192,277,539,28,W,0,true)
	legend_preview(tank_idx,Rect2(-175,287,522,255))
	hot(-214,219,602,333,"career_spin",1)
	btn(-199,489,57,51,"‹","career_spin",-1,false,"",28)
	btn(315,489,57,51,"›","career_spin",1,false,"",28)
	rect(404,217,386,337,Color("1c272d"),L,8)
	txt("Задания на "+C.roster[tank_idx].name,423,246,345,21,W,0,true)
	var active=career.active_goal()
	for j in 3:
		var goal=career.LEGENDS[tank_idx][j]
		var count=career.legend_count(tank_idx,j)
		var done=count>=goal[2]
		var tracked=active==[tank_idx,j]
		var col=T if done else G
		var y=285+j*59
		rect(417,y-19,359,54,BG,G if tracked else L,5)
		txt(goal[1],426,y-4,274,15,W if not done else T,0,true)
		txt("%d / %d"%[count,goal[2]],704,y-4,62,14,col,2,true)
		bar(426,y+10,340,float(count)/goal[2],col)
		txt("Выполнено" if done else ("Активное · снять" if tracked else "Выбрать  ›"),426,y+25,336,12,T if done else (G if tracked else D),0)
		if not done: hot(417,y-19,359,54,"career_goal",j)

	if owned:
		btn(423,475,345,57,"Снять облик" if active_skin else "Установить облик","career_legend_apply",0,not active_skin)
	else:
		txt("Выполните все три задания",421,486,346,17,G,1,true)
		txt("Рейтинговые цели — один раз за матч",421,514,346,13,D,1)
	for j in 3:
		var i=[5,11,17][j]
		var x=-214+j*338
		var focus=tank_idx==i
		rect(x,573,327,154,Color("332d23") if focus else P,G if focus else L,7)
		Arena.legend(canvas,i,Vector2(x+79,650),137,PI*.625)
		txt(C.roster[i].name,x+157,607,158,17,D,0,true)
		txt(LegendModel.SCHEMES[i][0],x+157,643,157,18,W,0,true)
		var label="Установлен" if career.legend_equipped(i) else ("Доступен" if career.legend_unlocked(i) else "Задания")
		txt(label,x+157,686,154,15,T if career.legend_unlocked(i) else G,0,true)
		hot(x,573,327,154,"career_legend",i)
	txt("Облик меняет внешний вид машины и не влияет на её характеристики.",-214,743,1000,13,D)

var preview_paint=0
func paint_label(paint):
	# The T-90 contract and the level-10 paint would otherwise share a name.
	return "Бронзовый" if tank_idx==5 and paint==2 else career.PAINT[paint]

func draw_paints():
	rect(-240,122,1056,640,P,L,9)
	wide_header(-240,122,1056,C.roster[tank_idx].name+"   /   Окраски","Примеряйте любой вариант. В бой попадёт только выбранная окраска.","box")
	btn(584,136,153,51,"‹  Назад","close",0,false,"",19)
	var unlocked=career.paints(tank_idx)
	hangar_bay(Rect2(-214,216,615,319))
	if tank_idx>=18 or tank_idx in career.LEGENDS:
		legend_preview(tank_idx,Rect2(-182,229,547,267),false,preview_paint,preview_rank)
	else:
		Arena.tank(canvas,tank_idx,Vector2(88,373),350 if absf(sin(paint_angle))>.75 else 210,paint_angle,career.COLORS[preview_paint],true,preview_rank)
	hot(-214,216,615,319,"career_rotate")
	txt("Нажмите для поворота",-207,512,600,15,D)
	txt(paint_label(preview_paint),423,250,350,27,G,0,true)
	for j in 3: btn(423+j*120,285,112,45,"★".repeat(j+1),"career_rank",j+1,preview_rank==j+1)
	var equipped=-1 if career.legend_equipped(tank_idx) else career.model(tank_idx).paint
	lines(["Доступен изначально","Пройдите курс молодого бойца","Достигните уровня мастерства 10","Наберите 300 очков зимнего сезона","Достигните уровня мастерства 30"][preview_paint],426,369,349,17)
	if preview_paint==equipped: txt("Установлен",421,480,350,22,T)
	elif preview_paint in unlocked: btn(422,453,354,56,"Применить","career_apply",0,true)
	else: txt("Пока закрыт",422,482,350,20,D)
	for j in career.PAINT.size():
		var x=-214+j*202
		rect(x,552,194,185,BG,G if preview_paint==j else L)
		Arena.tank(canvas,tank_idx,Vector2(x+97,616),134,PI/2,career.COLORS[j],true,preview_rank)
		txt(paint_label(j),x,684,194,18,W,1,true)
		txt("Установлен" if equipped==j else ("Доступен" if j in unlocked else "Закрыт"),x,711,194,14,T if j in unlocked else D)
		hot(x,552,194,185,"career_swatch",j)

func draw_bell(x,y,size,col):
	var pts=PackedVector2Array([Vector2(x+2,y+size*.78),Vector2(x+size*.22,y+size*.53),Vector2(x+size*.22,y+size*.27),Vector2(x+size*.5,y+size*.08),Vector2(x+size*.78,y+size*.27),Vector2(x+size*.78,y+size*.53),Vector2(x+size-2,y+size*.78),Vector2(x+2,y+size*.78)])
	canvas.draw_polyline(pts,col,2.4,true)
	canvas.draw_circle(Vector2(x+size*.5,y+size*.91),2,col)

func draw_inbox():
	rect(-240,122,1056,640,P,L,9)
	wide_header(-240,122,1056,"Уведомления","События игры, сообщения и приглашения","friends")
	if not inbox_detail.is_empty():
		btn(-214,212,190,48,"Назад","inbox_back",0,false,"arrow")
		txt(leaderboard_nick(inbox_detail.get("title",""),980,true),-214,302,1000,25,W,0,true)
		var line=""
		var yy=358
		for c in str(inbox_detail.get("body","")):
			if c=="\n" or F.get_string_size(line+c,0,-1,20).x>970:
				txt(line,-214,yy,980,20,W,0)
				line=""
				yy+=28
				if c=="\n":continue
			line+=c
		txt(line,-214,yy,980,20,W,0)
		return
	for i in 3:
		btn(-214+i*188,212,180,48,["Все","Социальные","Системные"][i],"inbox_filter",i,inbox_filter==i,"",17)
	btn(364,212,188,48,"Прочитать всё","inbox_read_all",0,false,"",15)
	var visible=inbox.filter(func(n):return inbox_filter==0 or (inbox_filter==2)==(n.kind in ["game","system"]))
	page=clampi(page,0,maxi(0,ceili(visible.size()/4.0)-1))
	if not net.is_authorized():txt("Подключаемся к серверу…",-214,440,766,20,D)
	elif not net.supports_notifications:txt("Обновите сервер для уведомлений",-214,440,766,19,D)
	elif visible.is_empty():txt("Здесь появятся новые события" if inbox_loaded else "Загрузка…",-214,440,766,20,D)
	for i in range(page*4,mini(visible.size(),page*4+4)):
		var n=visible[i]
		var y=277+i%4*96
		var unread=not n.get("read",false)
		rect(-214,y,766,86,Color("213a38") if unread else BG,T if unread else L,8)
		draw_bell(-198,y+17,28,T if unread else D)
		txt(leaderboard_nick(n.title,595,true),-153,y+23,601,19,W,0,true)
		txt(leaderboard_nick(str(n.get("body","")),595,false),-153,y+55,620,15,D,0)
		txt("›",502,y+41,37,29,G)
		hot(-214,y,766,86,"inbox_open",n)
	if page>0:btn(-214,681,130,45,"Назад","page",page-1)
	if (page+1)*4<visible.size():btn(422,681,130,45,"Далее","page",page+1)
	txt("%d / %d"%[page+1,maxi(1,ceili(visible.size()/4.0))],-84,704,506,16,D)
	rect(564,212,224,514,BG,L,8)
	txt("PUSH НА ТЕЛЕФОН",578,241,196,16,G,0,true)
	lines("Уведомления при закрытой игре",578,278,194,16)
	if push.bridge:
		txt("Друзья и чат",578,348,196,16,W,0,true)
		btn(578,364,196,50,"Включены" if push.social else "Выключены","inbox_push","social",push.social)
		txt("Новости игры",578,451,196,16,W,0,true)
		btn(578,467,196,50,"Включены" if push.system else "Выключены","inbox_push","system",push.system)
		lines(push.status,578,552,194,15)
	else:
		lines(push.status if push.status!="" else "Доступно в Android-сборке с Firebase.",578,354,194,16)




func draw_release_panel():
	var x=-172
	rect(x,150,920,550,P,L)
	var title={"legal":"Правила и данные","safety":"Безопасность аккаунта","recover":"Восстановление аккаунта","delete_account":"Удаление аккаунта","player_safety":"Безопасность общения"}[panel]
	wide_header(x,150,920,title,"Танкобатлер","shield")
	if panel=="legal":
		lines("Перед онлайн-игрой примите правила общения и политику конфиденциальности. Запрещены угрозы, травля, оскорбления и спам.",x+32,270,856,20)
		btn(x+32,365,418,60,"Правила игры","legal_link","terms")
		btn(x+462,365,426,60,"Конфиденциальность","legal_link","privacy")
		btn(x+32,505,856,66,"Принимаю правила и политику","terms_accept",0,true,"",21)
		btn(x+32,584,856,55,"Пока играть офлайн","close")
	elif panel=="recover":
		lines("Введите код восстановления со старого устройства. Сессии на других устройствах будут закрыты.",x+32,270,856,20)
		btn(x+32,465,856,64,"Восстановить","recover_submit",0,true,"",21)
		lines(release_status,x+32,560,856,17)
	elif panel=="delete_account":
		lines("Будут безвозвратно удалены профиль, рейтинг, облики, прогресс, друзья и сообщения. Предварительно завершите рейтинговый матч.",x+32,270,856,20)
		btn(x+32,434,856,68,"Удалить аккаунт навсегда","delete_confirm",0,false,"",21)
		btn(x+32,515,856,54,"Отмена","close")
		lines(release_status,x+32,595,856,17)
	elif panel=="player_safety":
		txt(str(safety_target.get("name","Игрок")),x+32,275,856,27,W,0,true)
		btn(x+32,335,856,60,"Пожаловаться на позывной","name_report")
		btn(x+32,410,856,60,"Заблокировать игрока","player_block",safety_target.get("id",""))
		lines(release_status,x+32,500,856,17)
	else:
		btn(x+32,236,420,48,"Правила игры","legal_link","terms")
		btn(x+462,236,426,48,"Конфиденциальность","legal_link","privacy")
		if net.is_authorized() and net.supports_safety:
			btn(x+32,297,856,52,"Создать новый код восстановления","recovery_issue",0,true)
			txt(release_code if release_code!="" else "Новый код отменяет предыдущий.",x+32,375,856,20,G)
			if release_code!="": btn(x+32,395,856,42,"Копировать код","recovery_copy")
			var blocked=net.safety.get("blocked",[])
			if blocked.size()>0:
				var target=blocked[0]
				var labels=net.safety.get("blockedNames",{})
				btn(x+32,451,856,46,"Разблокировать "+str(labels.get(target,"игрока"))+"  (%d)"%blocked.size(),"player_unblock",target)
			btn(x+32,509,856,55,"Удалить аккаунт","delete_open",0,false)
		elif net.token.is_empty(): btn(x+32,297,856,55,"Восстановить аккаунт","recover_open",0,true)
		else: btn(x+32,297,856,55,"Подключиться","account_retry")
		btn(x+32,576,856,44,"Удаление через сайт","legal_link","delete-account")
		lines(release_status,x+32,650,856,15)

func _release_account_result(kind:String,ok:bool,data:Dictionary):
	release_busy=false
	release_deadline=0
	if not ok:
		release_status="Не удалось выполнить. Проверьте код или завершите текущую партию."
		redraw()
		return
	net.disconnect_session()
	net.token=""
	net.profile={}
	net.activity_events=[]
	for path in [online_session_path,online_session_path+".tmp",career.FILE,career.FILE+".bak",career.FILE+".new",SAVE,net.ACTIVITY_FILE,profile.PATH,profile.PATH+".tmp",profile.PATH+".bak"]:
		if FileAccess.file_exists(path): DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var preferences=[profile.music,profile.sound,profile.reactions_enabled]
	profile=preload("res://profile.gd").new()
	profile.music=preferences[0]
	profile.sound=preferences[1]
	profile.reactions_enabled=preferences[2]
	career=preload("res://career.gd").new()
	online_profile={}
	online_busy=false
	online_retry=0
	signup_retry_at=0
	online_active=false
	nickname_conflict=false
	career_account_mismatch=false
	career_server_ok=false
	contacts={}
	friend_messages=[]
	inbox=[]
	inbox_detail={}
	inbox_unread=0
	release_code=""
	mode="menu"
	if kind=="recover":
		net.token=data.token
		net.profile=data.profile
		career.d.server_owner=str(data.profile.id)
		career_restore_pending=true
		profile.taught=true
		profile.terms_version=1
		panel="account"
		_guest_created()
	else:
		career_restore_pending=false
		profile.terms_version=0
		profile.save()
		panel="identify"
		notice("Аккаунт удалён")
	redraw()

func _reaction_room_id()->String:
	return online_id if online_active else operation

func _reaction_received(data:Dictionary):
	if not profile.reactions_enabled or not online_active:return
	var sender=str(data.get("sender",""))
	var source=net.match_state.get("players",[])
	for seat in online_global.size():
		if online_global[seat]<source.size() and str(source[online_global[seat]].get("id",""))==sender:
			_set_reaction(seat,int(data.get("reaction",-1)))
			break

func _set_reaction(seat:int,idx:int):
	if idx<0 or idx>=REACTION_NAMES.size() or not profile.reactions_enabled:return
	reaction_marks[seat]={"idx":idx,"until":Time.get_ticks_msec()+2500}
	redraw()

# Sliding window: at most two sends in any 60 seconds, and a short gap.
# The same pure limiter is used by local players and offline bots.
func _reaction_wait(history:Array,now:int)->int:
	while not history.is_empty() and now-int(history.front())>=REACTION_WINDOW_MS:
		history.pop_front()
	var wait=0
	if not history.is_empty(): wait=maxi(0,REACTION_GAP_MS+int(history.back())-now)
	if history.size()>=2: wait=maxi(wait,REACTION_WINDOW_MS+int(history.front())-now)
	return wait

func _player_reaction_wait(now:int)->int:
	return maxi(_reaction_wait(reaction_history,now),maxi(0,reaction_server_until-now) if online_active else 0)

func _send_reaction(idx:int):
	var now=Time.get_ticks_msec()
	if not _can_open_reactions() or idx<0 or idx>=REACTION_NAMES.size() or not profile.reactions_enabled:return
	if _player_reaction_wait(now)>0:return
	if online_active:
		if not net.reaction(online_id,idx):
			notice("Реакция не отправлена. Проверьте соединение и профиль.")
			return
	else: _set_reaction(0,idx)
	reaction_history.append(now)
	reaction_open=false

func _reaction_tick():
	var room=_reaction_room_id() if mode in ["prep","battle","result"] else ""
	var now=Time.get_ticks_msec()
	if room!=reaction_room:
		reaction_room=room
		reaction_marks.clear()
		bot_reaction_history.clear()
		reaction_open=false
		bot_reaction_next=now+12000
	if reaction_open and not _can_open_reactions():
		reaction_open=false
		queue_redraw()
	if room=="" or not profile.reactions_enabled:return
	if _can_open_reactions():
		var wait=ceili(float(_player_reaction_wait(now))/1000.0)
		if wait!=reaction_wait_label:
			reaction_wait_label=wait
			queue_redraw()
	var changed=false
	for seat in reaction_marks.keys():
		if now>=reaction_marks[seat].until:
			reaction_marks.erase(seat)
			changed=true
	if not online_active and mode in ["prep","battle"] and now>=bot_reaction_next:
		bot_reaction_next=now+reaction_rng.randi_range(12000,27000)
		var candidates=[]
		for seat in range(1,players.size()):
			if players[seat].hp>0:
				if not bot_reaction_history.has(seat): bot_reaction_history[seat]=[]
				if _reaction_wait(bot_reaction_history[seat],now)==0: candidates.append(seat)
		if not candidates.is_empty() and reaction_rng.randf()<0.5:
			var seat=candidates[reaction_rng.randi_range(0,candidates.size()-1)]
			bot_reaction_history[seat].append(now)
			_set_reaction(seat,reaction_rng.randi_range(0,5))
	if changed or not reaction_marks.is_empty(): queue_redraw()

# Draw exactly one cell, keeping the transparent gutter and aspect ratio.
func _draw_reaction_art(idx:int,center:Vector2,size:float,alpha:float=1.0):
	var cell=Vector2(REACTION_ATLAS.get_width()/3.0,REACTION_ATLAS.get_height()/2.0)
	var src=Rect2(Vector2(idx%3,floori(idx/3.0))*cell,cell)
	var dim=cell/maxf(cell.x,cell.y)*size
	canvas.draw_texture_rect_region(REACTION_ATLAS,Rect2(center-dim*.5,dim),src,Color(1,1,1,alpha))

# Non-blocking, expressive sticker entrance and a short fade before expiry.
func _draw_live_reaction(seat:int,center:Vector2,size:float):
	var mark=reaction_marks[seat]
	var remaining=float(mark.until-Time.get_ticks_msec())
	var t=clampf((2500.0-remaining)/260.0,0.0,1.0)
	var scale_factor=lerpf(.65,1.0,t*t*(3.0-2.0*t))
	_draw_reaction_art(int(mark.idx),center+Vector2(0,3*(1-t)),size*scale_factor,clampf(remaining/230.0,0.0,1.0))

func _reaction_lane_point(sidebar_x:float,row_y:float)->Vector2:
	return Vector2(sidebar_x-27.0,row_y+3.0)

# Only the player's own visible HQ opens the picker. It is not a modal:
# the preparation countdown and the combat replay continue normally.
func _can_open_reactions()->bool:
	return mode in ["prep","battle","result"] and not tutorial and not course_active and panel=="" and not players.is_empty() and not pairs.is_empty() and view==0 and pairs[view][0]==0

# Only the launcher stays at the HQ. All received emojis appear beside
# the corresponding player in the same list, including other battlefields.
func _draw_hq_reaction_menu():
	if not _can_open_reactions(): return
	var pos=hq_point(false)
	var x=pos.x-184.0
	var wait=ceili(float(_player_reaction_wait(Time.get_ticks_msec()))/1000.0)
	var label="Реакции"
	if not profile.reactions_enabled: label="Выкл."
	elif wait>0: label="%d с"%wait
	rect(x,pos.y-18,124,36,Color("141c20e8"),G if reaction_open else L,6)
	_draw_reaction_art(0,Vector2(x+20,pos.y),36,.5 if wait>0 else 1.0)
	txt(label,x+38,pos.y,82,14,G if wait>0 else W,1,true)
	hot(x,pos.y-36,240,72,"reaction_toggle")
	if reaction_open: _register_reaction_picker(pos)

# Six original art medallions on a shallow half-circle over the own HQ.
# Each button has its own touch target; no blanket overlay over the field.
func _reaction_arc_point(pos:Vector2,idx:int)->Vector2:
	var angle=deg_to_rad(lerpf(-162.0,-18.0,idx/5.0))
	return pos+Vector2(cos(angle),sin(angle))*REACTION_ARC_RADIUS

func _reaction_picker_available()->bool:
	return profile.reactions_enabled and (not online_active or net.supports_reactions) and _player_reaction_wait(Time.get_ticks_msec())==0

func _register_reaction_picker(pos:Vector2):
	var allowed=_reaction_picker_available()
	var half=REACTION_BUTTON_SIZE*.5
	for idx in 6:
		var point=_reaction_arc_point(pos,idx)
		hot(point.x-half,point.y-half,REACTION_BUTTON_SIZE,REACTION_BUTTON_SIZE,"reaction_send" if allowed else "reaction_noop",idx)
	hot(pos.x-62,pos.y-68,124,36,"reaction_mute")
	hot(pos.x+68,pos.y-68,36,36,"reaction_close")

# Render the picker ABOVE combat units and snow, but BELOW actual modals.
# Hitboxes are registered by the main draw pass, never by this layer.
func _draw_reaction_menu_layer():
	if not reaction_open or not _can_open_reactions(): return
	canvas=reaction_layer
	var pos=hq_point(false)
	var allowed=_reaction_picker_available()
	var wait=ceili(float(_player_reaction_wait(Time.get_ticks_msec()))/1000.0)
	canvas.draw_arc(pos,REACTION_ARC_RADIUS,deg_to_rad(-162),deg_to_rad(-18),48,Color("101719e8"),8.0,true)
	canvas.draw_arc(pos,REACTION_ARC_RADIUS,deg_to_rad(-162),deg_to_rad(-18),48,Color("a98b52aa"),1.5,true)
	for idx in 6:
		var point=_reaction_arc_point(pos,idx)
		canvas.draw_circle(point,REACTION_BUTTON_SIZE*.5,Color("b6a47b") if allowed else Color("697171"),true,-1.0,true)
		canvas.draw_circle(point,REACTION_BUTTON_SIZE*.5-2,Color("1e292af8"),true,-1.0,true)
		_draw_reaction_art(idx,point,REACTION_BUTTON_SIZE-4,1.0 if allowed else .36)
	var status=""
	if online_active and not net.supports_reactions: status="Недоступно"
	elif not profile.reactions_enabled: status="Выключены"
	elif wait>0: status="%d с"%wait
	if status!="":
		rect(pos.x-65,pos.y-108,130,32,Color("141c20f5"),L,6)
		txt(status,pos.x-63,pos.y-92,126,16,G if wait>0 else D,1,true)
	rect(pos.x-62,pos.y-68,124,36,P,L,7)
	txt("Отключить" if profile.reactions_enabled else "Включить",pos.x-60,pos.y-50,120,14,W,1,true)
	rect(pos.x+68,pos.y-68,36,36,P,L,7)
	txt("×",pos.x+68,pos.y-50,36,22,W,1,true)
	canvas=self


func draw_app_update():
	var x=-172.0
	var y=170.0
	rect(x,y,920,472,P,L,9)
	wide_header(x,y,920,"Обновление игры","Танкобатлер","insignia")
	var offers=updates.offers()
	txt("Установлена версия "+_installed_version()+( " · сборка %d"%updates.version_code if updates.version_code>0 else ""),x+32,y+104,856,17,D,0,true)
	if offers.is_empty():
		txt("Доступных обновлений пока нет",x+32,y+167,856,22,W,0,true)
		btn(x+32,y+367,856,52,"Закрыть","update_later",0,false,"",18)
		return
	if updates.required():
		txt("Чтобы играть в рейтинге, обновите игру. Офлайн доступен.",x+32,y+142,856,19,G,0,true)
	else:
		txt("Доступна новая версия",x+32,y+142,856,21,G,0,true)
	var count=offers.size()
	var width=(856-12*(count-1))/count
	for i in count:
		var item=offers[i]
		var xx=x+32+i*(width+12)
		rect(xx,y+165,width,174,BG,L,7)
		var apk=updates.link_for(item.channel).get_slice("?",0).get_slice("#",0).to_lower().ends_with(".apk")
		var source="APK для Android" if apk else updates.NAMES[item.channel]
		txt(source+" · "+item.version,xx+14,y+187,width-28,19,W,0,true)
		var notes=str(item.notes).replace("\n"," ").left(120 if count==2 else 230)
		if not notes.is_empty():
			canvas.draw_multiline_string(F,Vector2(xx+14,y+216),notes,HORIZONTAL_ALIGNMENT_LEFT,width-28,15,3,D)
		btn(xx+8,y+286,width-16,46,("Скачать APK · " if apk else "Открыть ")+updates.destination(item.channel),"update_open",item.channel,true,"",16)
	btn(x+32,y+360,856,54,"Позже · играть офлайн" if updates.required() else "Позже","update_later",0,false,"",18)
