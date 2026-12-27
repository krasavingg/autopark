extends "res://match.gd"
## Adapts authoritative snapshots to the existing native renderer.
const Net=preload("res://online_client.gd")
const RemoteFight=preload("res://online_fight.gd")
const DEFAULT_API="https://api.tankobattler.ru"
var net=Net.new()
var online_active=false
var online_busy=false
var online_status=""
var online_id=""
var last_party_presence=-1
var online_profile={}
var online_rating=null
var online_place=0
var online_found=1
var online_deadline=0
var online_sync_at=0
var online_retry=0
var online_pairs=[]
var online_flip=[]
var online_global=[]
var online_bye=false
var online_stock=[]
var online_suppressed=""
var online_leave_pending=""
var online_leave_retry_at=0
var online_elimination_prompted=false
var online_strike_start=[]
var online_strike_end=[]
var online_reconnecting=false
var signup_retry_at=0
var renaming=false
var career_pending_at=0
var career_next_sync=0
var career_sent={}
var career_last_payload={}
var career_server_ok=false
var career_account_mismatch=false
var career_restore_pending=false

var online_session_path="user://online_session.dat"

func init_online():
	add_child(net)
	var address=OS.get_environment("TANK_API_URL") if OS.get_name()!="Android" else ""
	net.configure(DEFAULT_API if address.is_empty() else address)
	var test_session=OS.get_environment("TANK_SESSION_PATH")
	if OS.get_name()!="Android" and not test_session.is_empty(): online_session_path=test_session
	net.guest_created.connect(_guest_created)
	net.authenticated.connect(_online_authenticated)
	net.queue_changed.connect(_online_queue)
	net.match_changed.connect(_online_state)
	net.match_left.connect(_online_left)
	net.rating_changed.connect(_online_rating)
	net.profile_changed.connect(_online_profile_changed)
	net.career_received.connect(_career_received)
	net.leaderboard_changed.connect(func():
		if panel=="leaderboard": refresh.emit())
	net.failed.connect(_online_error)
	net.disconnected.connect(_online_disconnected)
	var temp=online_session_path+".tmp"
	if FileAccess.file_exists(online_session_path):
		net.token=FileAccess.get_file_as_string(online_session_path).strip_edges()
	elif FileAccess.file_exists(temp):
		var pending=FileAccess.get_file_as_string(temp).strip_edges()
		if pending.length()==43:
			net.token=pending
			DirAccess.rename_absolute(ProjectSettings.globalize_path(temp),ProjectSettings.globalize_path(online_session_path))

func _save_guest_session():
	# Store the HTTP result before opening the socket. Never truncate a good
	# session on reconnect. A finished temporary write survives process death.
	var temp=online_session_path+".tmp"
	var file=FileAccess.open(temp,FileAccess.WRITE)
	if file:
		file.store_string(net.token)
		file.flush()
		var ok=file.get_error()==OK
		file.close()
		if ok and FileAccess.get_file_as_string(temp)==net.token:
			if DirAccess.rename_absolute(ProjectSettings.globalize_path(temp),ProjectSettings.globalize_path(online_session_path))==OK:
				return true
	online_status="Не удалось сохранить вход. Проверьте свободное место."
	return false

func init_identity():
	online_profile=profile.rank_cache.duplicate()
	# Pre-0.4.2 installs can have an offline nickname unrelated to the token.
	# Restore the existing account before suggesting any new registration.
	if not net.token.is_empty() and not online_named():
		panel="identify"
		connect_profile()
	elif not profile.valid_name(profile.me.name):
		panel="identify"
	else:
		panel="" if profile.taught else "welcome"
		if net.token.is_empty() and profile.rank_cache.is_empty():
			if profile.terms_version<1: panel="legal"
			else: register_profile()
		elif not net.token.is_empty(): connect_profile()

func register_profile():
	if nickname_conflict or int(profile.terms_version)<1: return
	if online_busy or not net.token.is_empty() or not profile.valid_name(profile.me.name): return
	# Persist the same secret before each retry, including across process death.
	if profile.signup_key.is_empty(): profile.signup_key=Crypto.new().generate_random_bytes(32).hex_encode()
	if profile.signup_key.length()!=64 or not profile.save():
		online_status="Проверьте свободное место на устройстве."
		refresh.emit()
		return
	signup_retry_at=0
	online_busy=true
	online_status="Сохраняем профиль…"
	net.guest_login(profile.me.name,profile.signup_key,profile.terms_version)
	refresh.emit()

func _guest_created():
	nickname_conflict=false
	online_busy=false
	online_status=""
	if _save_guest_session(): profile.signup_key=""
	_cache_profile(net.profile)
	# Connect once after guest registration so online alerts arrive from any screen.
	connect_profile()
	refresh.emit()

func _cache_profile(p):
	online_profile=p
	if p.get("renameRequired",false):
		profile.rank_cache=p.duplicate()
		profile.me.name=str(p.name)
		profile.save()
		if mode=="menu": panel="identify"
		return
	if not online_named(): return
	if profile.rank_cache!=p or profile.me.name!=p.name:
		profile.me.name=p.name
		profile.rank_cache=p.duplicate()
		profile.save()
	if panel=="identify": panel="" if profile.taught else "welcome"

func _online_profile_changed(p):
	_cache_profile(p)
	online_busy=false
	online_status=""
	if renaming and panel=="rename": panel="account"
	renaming=false
	refresh.emit()

func online_named():
	return not online_profile.get("renameRequired",false) and profile.valid_name(str(online_profile.get("name","")))

func connect_profile():
	if online_busy: return
	if net.token.is_empty():
		if profile.rank_cache.is_empty(): register_profile()
		return
	online_retry=0
	if net.is_authorized():
		net.resume_session()
	else:
		online_busy=true
		online_status="Подключение…"
		net.connect_session(net.token)
	refresh.emit()

func submit_nickname(raw):
	if panel not in ["identify","rename"] or online_busy: return
	var nick=profile.clean_name(raw)
	if not profile.valid_name(nick):
		_online_error("NAME_REQUIRED")
		return
	if online_profile.get("renameRequired",false):
		if not net.is_authorized():
			online_status="Подключитесь к интернету, чтобы сменить позывной."
			refresh.emit()
			return
		_send_rename(nick)
		return
	if panel=="rename":
		if not net.is_authorized():
			_online_error("WS_CONNECT_FAILED")
			return
		if nick==online_profile.get("name",""):
			panel="account"
			refresh.emit()
			return
		_send_rename(nick)
		return
	# The first local choice unlocks training immediately, even in airplane mode.
	var previous=profile.me.name
	nickname_conflict=false
	profile.me.name=nick
	if not profile.save():
		profile.me.name=previous
		online_status="Не удалось сохранить имя. Проверьте свободное место."
		refresh.emit()
		return
	panel="" if profile.taught else "welcome"
	online_status=""
	if net.is_authorized(): _send_rename(nick)
	elif net.token.is_empty(): register_profile()
	else: connect_profile()
	refresh.emit()

func _send_rename(nick):
	online_busy=true
	renaming=true
	online_status="Сохраняем позывной…"
	if not net.rename_profile(nick): _online_error("WS_CONNECT_FAILED")
	refresh.emit()

func online_resume():
	if not profile.signup_key.is_empty() and net.token.is_empty(): register_profile()
	if not online_active and mode!="menu" and panel not in ["rank","online_queue","account","rename","identify","friends","notifications"]: return
	if net.is_authorized():
		net.resume_session()
	elif not net.token.is_empty() and not online_busy:
		online_retry=0
		online_busy=true
		net.connect_session(net.token)

func offline():
	return not online_active and super.offline()

func save():
	# Server owns ranked matches; never overwrite a local PvE save.
	if not online_active: super.save()

func stock_left():
	if online_active and online_stock.size()==C.roster.size(): return online_stock.duplicate()
	return super.stock_left()

func online_open_rank():
	panel="rank"
	connect_profile()
	refresh.emit()

func online_styles():
	var styles=[]
	for i in C.roster.size():
		var lv=career.level(i)
		var skin=5 if career.legend_equipped(i) else career.model(i).paint
		styles.append(skin*4+int(lv>=5)+int(lv>=15)+int(lv>=25))
	return styles

func update_party_presence():
	if not net.is_authorized() or not net.supports_party:
		last_party_presence=-1
		return
	var available=(mode=="menu" or online_active) and not online_profile.get("renameRequired",false)
	if last_party_presence!=int(available) and net.presence(available,online_styles()):
		last_party_presence=int(available)

func online_join():
	if not net.is_authorized():
		online_open_rank()
		return
	if not online_named() or online_busy or not net.can_communicate(): return
	if not net.party_state.get("members",[]).is_empty() and net.party_state.get("leader","")!=net.profile.get("id",""):
		notice("Поиск запускает лидер группы")
		return
	update_party_presence()
	if net.join_queue(online_styles()):
		online_found=1
		online_deadline=Time.get_ticks_msec()+30000
		online_status=""
		panel="online_queue"
		refresh.emit()
	else: notice("Нет соединения с сервером")

func online_cancel():
	net.cancel_queue()
	panel="rank"
	online_found=1
	refresh.emit()

func _online_authenticated(p):
	_cache_profile(p)
	career_pending_at=0
	career_next_sync=0
	career_server_ok=false
	career_account_mismatch=not str(career.d.server_owner).is_empty() and career.d.server_owner!=p.id

	if panel=="friends": net.social()
	last_party_presence=-1
	update_party_presence()
	if online_active: view=0
	online_busy=false
	online_reconnecting=false
	online_retry=0
	online_status=""
	if FileAccess.file_exists(online_session_path) or _save_guest_session():
		if not profile.signup_key.is_empty():
			profile.signup_key=""
			profile.save()
	if p.get("renameRequired",false):
		online_status="Ваш позывной нарушает правила игры. Выберите новый."
	elif not online_named() and profile.valid_name(profile.me.name):
		_send_rename(profile.me.name)
	if not online_leave_pending.is_empty():
		_send_online_leave()
	refresh.emit()

func _online_queue(q):
	# The server has no active room for this account (e.g. API restart).
	# Don't surrender or manufacture a result. Keep already received standings.
	if online_active and mode!="end" and online_leave_pending.is_empty():
		_clear_online_match()
		panel="rank"
		online_status="Матч больше недоступен"
	if q is Dictionary:
		online_found=int(q.found)
		online_deadline=Time.get_ticks_msec()+maxi(0,int(q.deadline)-int(q.serverTime))
		if mode=="menu" and panel!="identify": panel="online_queue"
	elif panel=="online_queue":
		panel="rank"
	refresh.emit()

func _online_disconnected(code):
	online_busy=false
	renaming=false
	if panel=="online_queue": panel="rank"
	if code==4003:
		online_leave_pending=""
		net.token=""
		online_profile={}
		online_retry=0
		online_reconnecting=false
		for path in [online_session_path,online_session_path+".tmp"]:
			if FileAccess.file_exists(path): DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
		online_status="Сессия недействительна. Создайте новый профиль для рейтинга."
		profile.signup_key=""
		profile.save()
		if online_active:
			online_active=false
			mode="menu"
			panel="rank"
	elif code==4000:
		online_leave_pending=""
		online_status="Аккаунт открыт на другом устройстве"
		online_retry=0
		online_reconnecting=false
		if online_active:
			online_active=false
			mode="menu"
			panel="rank"
	else:
		online_status="Нет связи с сервером. Можно продолжить офлайн."
		if online_active or mode=="menu" or panel in ["rank","online_queue","friends","notifications"]:
			online_status="Связь потеряна. Переподключение…"
			online_retry=Time.get_ticks_msec()+(3000 if online_active else 15000)
			online_reconnecting=true
	refresh.emit()

var nickname_conflict=false
func _online_error(code):
	if code in ["GUEST_LOGIN_FAILED_409","GUEST_LOGIN_FAILED_400"]:
		nickname_conflict=true
		signup_retry_at=0
		if mode=="menu": panel="identify"
		code="NAME_TAKEN" if code=="GUEST_LOGIN_FAILED_409" else "NAME_REQUIRED"
	online_busy=false
	renaming=false
	if net.token.is_empty() and not profile.signup_key.is_empty() and code not in ["NAME_REQUIRED","NAME_TAKEN"]:
		signup_retry_at=Time.get_ticks_msec()+60000
	var labels={
		"NAME_TAKEN":"Позывной уже занят. Выберите другой.",
		"NAME_REQUIRED":"Выберите допустимый позывной от 2 до 24 символов, без оскорблений и ненормативной лексики.",
		"PARTY_LEADER":"Поиск запускает лидер группы.",
		"PARTY_BUSY":"Участники должны быть в меню и не находиться в другом матче.",
		"PARTY_UPDATE_REQUIRED":"Одному из участников группы необходимо обновить игру.",
		"NAME_LOCKED":"Сменить имя можно между матчами, вне очереди.",
		"GUEST_LOGIN_FAILED_400":"Проверьте позывной. Введите от 2 до 24 видимых символов.",
		"UPDATE_REQUIRED":"Обновите игру: версия сервера отличается.",
		"GUEST_LOGIN_FAILED_403":"Тестовый вход на сервере пока закрыт",
		"GUEST_LOGIN_FAILED_0":"Сервер недоступен",
		"WS_CONNECT_FAILED":"Не удалось подключиться",
		"STALE_STATE":"Состояние изменилось. Повторите действие.",
		"FIELD_FULL":"Взвод заполнен. Повысьте уровень",
		"FIELD_EMPTY":"Сначала выставьте машину из резерва",
		"NOT_AVAILABLE":"Не хватает монет или карточка недоступна",
		"RESERVE_FULL":"Резерв заполнен",
		"NOT_ENOUGH_COINS":"Недостаточно монет",
		"PHASE_LOCKED":"Подготовка уже завершена",
		"BAD_SLOT":"Неверная клетка",
		"SERVER_ERROR":"Ошибка сервера. Попробуйте ещё раз."
	}
	if not online_leave_pending.is_empty() and code in ["UNKNOWN_MESSAGE","BAD_MATCH_ID","UPDATE_REQUIRED"]:
		online_leave_pending=""
		panel="eliminated" if online_active and players[0].hp<=0 else ("result" if mode=="end" else "leave_confirm")
		notice("Сервер не поддерживает выход. Попробуйте позже.")
		refresh.emit()
		return
	if panel=="online_queue" and code in ["PARTY_LEADER","PARTY_BUSY","PARTY_UPDATE_REQUIRED"]: panel="friends"
	if panel=="online_queue" and code=="UPDATE_REQUIRED": panel="rank"
	var message=labels.get(code,"Не удалось выполнить действие: "+code)
	if code=="UPDATE_REQUIRED": online_retry=0;online_reconnecting=false
	elif code=="WS_CONNECT_FAILED" and (online_active or panel=="rank") and not net.token.is_empty():
		online_retry=Time.get_ticks_msec()+3000
		online_reconnecting=true
	if not online_active: online_status=message
	else: notice(message)
	refresh.emit()

func _online_rating(data):
	if data.get("matchId")!=online_id: return
	for s in data.standings:
		if s.id==online_profile.get("id",""):
			online_rating=int(s.delta)
			online_place=int(s.place)
	refresh.emit()

func online_can_edit():
	return online_active and online_leave_pending.is_empty() and mode=="prep" and not players.is_empty() and players[0].hp>0 and not players[0].ready and view==0 and net.is_authorized() and clock>0.0

func _slots(raw):
	var slots=[]
	for c in raw:
		slots.append({"i":int(c.i),"star":int(c.star)} if c is Dictionary else null)
	slots.resize(23)
	return slots

# JSON decodes numbers as floats. Array.has() in Godot compares types too.
func _contains_seat(indices,seat):
	for index in indices:
		if int(index)==int(seat): return true
	return false

func _online_state(state):
	if state.id==online_suppressed: return
	# Don't replace offline gameplay with an unsolicited snapshot.
	if not online_active and (mode!="menu" or panel not in ["rank","online_queue"]): return
	var first=not online_active or online_id!=state.id
	if first:
		online_elimination_prompted=false
		online_leave_pending=""
		online_leave_retry_at=0
	var previous_phase=mode
	var was_reconnecting=online_reconnecting
	var previous_panel=panel
	var previous_view=view
	var previous_turn=turn
	var new_round=first or previous_turn!=int(state.round)
	var mode_changed=first or previous_phase!=state.phase
	online_active=true
	if first: career.clear_report()
	online_id=state.id
	trial=false
	armies=state.get("armies",["ru","us","cn"])
	choices=state.get("choices",[]).map(func(n):return int(n))
	orders=[state.get("orders",[]).map(func(n):return int(n)),[],[],[]]
	tutorial=false
	ranked=true
	rival=null
	online_reconnecting=false
	online_status=""
	turn=int(state.round)
	mode=state.phase
	online_global=[int(state.me)]
	for i in state.players.size():
		if i!=int(state.me): online_global.append(i)
	var normalized=[]
	names=[]
	for i in online_global:
		var src=state.players[i]
		var p=src.duplicate()
		for key in ["hp","lv","coins","xp","streak","income","xpGain","roundDamage","revision"]:
			p[key]=int(src.get(key,0))
		p.slots=_slots(src.slots)
		normalized.append(p)
		names.append("Вы" if i==int(state.me) else (src.name+(" · Бот" if src.bot else "")))
	players=normalized
	scouting=players.map(func(p):return p.slots)
	upgrade_time=[0.0,0.0,0.0,0.0]
	advances=[{},{},{},{}]
	online_stock=[]
	if state.stock is Array:
		for n in state.stock: online_stock.append(int(n))
	shop=[]
	for i in players[0].get("shop",[]): shop.append(int(i))
	while shop.size()<5: shop.append(-1)
	frozen=bool(players[0].get("frozen",false))
	if selected>=0 and not players[0].slots[selected]: selected=-1
	var old_pairs=online_pairs.duplicate()
	var own_pair=-1
	for i in state.pairs.size():
		if _contains_seat(state.pairs[i],state.me): own_pair=i
	online_bye=_contains_seat(state.get("bye",[]),state.me)
	online_pairs=[]
	if own_pair>=0: online_pairs.append(own_pair)
	elif mode=="prep": online_pairs.append(-1)
	for i in state.pairs.size():
		if i!=own_pair: online_pairs.append(i)
	if online_pairs.is_empty(): online_pairs=[-1]
	pairs=[]
	online_flip=[]
	for i in online_pairs:
		if i<0:
			pairs.append([0,0])
			online_flip.append(false)
		else:
			var raw=state.pairs[i]
			var swap=int(raw[1])==int(state.me)
			var pair=[online_global.find(int(raw[0])),online_global.find(int(raw[1]))]
			if swap: pair.reverse()
			pairs.append(pair)
			online_flip.append(swap)
	if new_round or old_pairs!=online_pairs or fields.size()!=pairs.size():
		fields=[]
		strikes=[]
		strike_delays=[]
		online_strike_start=[]
		online_strike_end=[]
		for _i in pairs.size():
			fields.append(RemoteFight.new())
			strikes.append(-1.0)
			strike_delays.append(0.0)
			online_strike_start.append(0)
			online_strike_end.append(0)
		view=0
		elapsed=0.0
	if new_round or mode_changed:
		selected=-1
		opened=mode=="prep" and players[0].hp>0 and not players[0].ready
		menu_open=false
		panel="result" if mode in ["result","end"] else ""
		page=0
		if first:
			online_rating=null
			online_place=0
		if mode in ["prep","battle"]:
			view=0
			# Older servers can carry a spectator selection over to the next fight.
			if mode=="battle" and own_pair>=0 and int(state.watch)!=own_pair:
				net.watch_field(own_pair)
	online_deadline=Time.get_ticks_msec()+maxi(0,int(state.deadline)-int(state.serverTime))
	# Battles stream every 100 ms, including while the other pair finishes.
	# Preparation and results may legitimately be silent until their deadlines.
	match mode:
		"battle": online_sync_at=Time.get_ticks_msec()+3000
		"prep","result": online_sync_at=online_deadline+1500
		_: online_sync_at=0
	if mode=="prep": clock=maxf(0.0,float(int(state.deadline)-int(state.serverTime))/1000.0)
	if mode=="battle":
		for i in online_pairs.size():
			var server_index=online_pairs[i]
			var statuses=state.get("battleStatuses",[])
			if server_index>=0 and server_index<statuses.size():
				var status=statuses[server_index]
				if status.result!=null:
					online_strike_start[i]=Time.get_ticks_msec()+int(status.strikeStartAt)-int(state.serverTime)
					online_strike_end[i]=Time.get_ticks_msec()+int(status.strikeUntil)-int(state.serverTime)
		var watched=online_pairs.find(int(state.watch))
		# Never let an older watch reply switch the user's current field.
		if watched==view and state.battle is Dictionary:
			var sim=fields[view]
			if sim.apply(state.battle,online_flip[view]):
				elapsed=0.0
				if (state.battle.shots.size() or state.battle.casts.size()) and not fx.playing:
					play_fx(preload("res://assets/audio/cannon.wav"))
			if sim.result!=null:
				online_strike_start[view]=Time.get_ticks_msec()+int(state.battle.get("strikeStartAt",state.battle.strikeUntil))-int(state.serverTime)
				online_strike_end[view]=Time.get_ticks_msec()+int(state.battle.strikeUntil)-int(state.serverTime)
			_update_remote_strikes()
	if mode in ["result","end"]:
		for i in strikes.size(): strikes[i]=0.0
		var own=players[0]
		var delta=0
		var participated=false
		var report_side=0
		if state.results is Dictionary and int(state.results.get("round",turn))==turn:
			for i in state.results.pairs.size():
				var raw=state.results.pairs[i]
				if _contains_seat(raw,state.me):
					delta=int(state.results.deltas[i])*(1 if int(raw[0])==int(state.me) else -1)
					participated=true
					report_side=int(int(raw[1])==int(state.me))
					if state.get("report") is Array:
						career.record(state.report,int(raw[1])==int(state.me),turn,delta,own.hp,mode=="end" and own.hp>0,online_id+"/"+str(turn))
		last_damage=delta
		var interest=mini(3,maxi(0,own.coins-own.income)/8) if own.income>0 else 0
		report=[own.income,interest,maxi(0,own.income-5-interest),own.xpGain]
		finish_text=("Победа" if delta>0 else ("Поражение" if delta<0 else "Ничья")) if participated else ("Выбыли" if own.hp==0 else "Пропуск раунда")
		if mode=="end":
			for p in state.placements:
				if p.id==own.id: online_place=int(p.place)
			finish_text="Место %d из 4"%online_place
		# A round snapshot is authoritative; never count a reserve-only machine.
		var star3=false
		if participated and state.get("report") is Array:
			star3=state.report.any(func(u):return int(u.get("side",-1))==report_side and not u.get("aux",false) and int(u.get("star",0))>=3)
		if not net.supports_career: career.record_ranked_match(online_id,int(own.lv),int(own.streak),star3,online_place if mode=="end" else 0,participated)
		# Keep the battle timer display valid even after reconnecting straight to results.
		view=clampi(view,0,pairs.size()-1)
	if mode=="prep" and panel=="" and not choices.is_empty() and not players[0].ready: panel="orders"
	if panel=="orders" and choices.is_empty(): panel=""
	# Keep the decision modal across round transitions; only show elimination
	# once, even if another pair is still fighting or the player reconnects.
	if not online_leave_pending.is_empty():
		panel="leaving"
	elif players[0].hp<=0 and not online_elimination_prompted:
		online_elimination_prompted=true
		panel="eliminated"
		menu_open=false
		opened=false
	elif previous_panel=="eliminated" and players[0].hp<=0:
		panel="eliminated"
	elif previous_panel in ["options","leave_confirm"] and mode!="end" and not first:
		panel=previous_panel
		menu_open=true
	if mode!="battle" or mode_changed or new_round or previous_view!=view or panel!=previous_panel or was_reconnecting: refresh.emit()

func _update_remote_strikes():
	var now=Time.get_ticks_msec()
	var changed=false
	for i in online_strike_end.size():
		if online_strike_end[i]==0: continue
		var before=strikes[i]
		strike_delays[i]=maxf(0.0,(online_strike_start[i]-now)/1000.0)
		strikes[i]=-1.0 if strike_delays[i]>0.0 else maxf(0.0,(online_strike_end[i]-now)/1000.0)
		if signf(before)!=signf(strikes[i]): changed=true
		if i==view and strikes[i]>0.0 and (before<0.0 or floori((SALVO_DURATION-before)/1.05)<floori((SALVO_DURATION-strikes[i])/1.05)):
			play_fx(preload("res://assets/audio/salvo.wav"))
	# The watched simulation's clock stops at the last shot, before HQ damage.
	if changed: refresh.emit()

func online_watch(index):
	if index<0 or index>=online_pairs.size(): return
	view=index
	selected=-1
	opened=false
	panel=""
	if mode=="battle" and online_pairs[index]>=0: net.watch_field(online_pairs[index])
	refresh.emit()

func online_prep_action(key,k):
	if key in ["toggle","store_open","store_close"]:
		opened=not opened if key=="toggle" else key=="store_open"
		return
	if not online_can_edit(): return
	if net.action_pending(): return
	var p=players[0]
	match key:
		"slot":
			if selected<0: selected=k if p.slots[k] else -1
			elif selected==k: selected=-1
			else:
				if net.action("move",{"from":selected,"to":k}): selected=-1
		"buy":
			if net.action("buy",{"slot":k}): selected=-1
		"sell":
			if selected>=0 and net.action("sell",{"slot":selected}): selected=-1
		"roll","xp","freeze": net.action(key)

func online_ready():
	if not online_can_edit(): return
	if count_field(players[0])==0:
		notice("Сначала выставьте машину")
		return
	net.action("ready")
	selected=-1

func online_request_leave():
	if not online_active or not online_leave_pending.is_empty(): return
	if mode=="end" or players[0].hp<=0:
		online_confirm_leave()
	else:
		panel="leave_confirm"
		refresh.emit()

func online_confirm_leave():
	if not online_active or not online_leave_pending.is_empty(): return
	online_leave_pending=online_id
	panel="leaving"
	opened=false
	selected=-1
	_send_online_leave()
	refresh.emit()

func _send_online_leave():
	if online_leave_pending.is_empty(): return
	online_leave_retry_at=Time.get_ticks_msec()+3000
	if net.is_authorized():
		net.leave_match(online_leave_pending)
	elif not net.token.is_empty() and not online_busy and online_retry==0:
		online_retry=Time.get_ticks_msec()+1

func _online_left(match_id):
	if match_id!=online_leave_pending or match_id!=online_id: return
	online_suppressed=match_id
	_clear_online_match()
	refresh.emit()

func _clear_online_match():
	online_sync_at=0
	online_reconnecting=false
	online_leave_pending=""
	online_leave_retry_at=0
	online_active=false
	online_id=""
	ranked=false
	menu_open=false
	opened=false
	selected=-1
	mode="menu"
	panel=""

func online_leave_end():
	online_request_leave()

func tick(dt):
	if mode=="menu" and online_profile.get("renameRequired",false) and panel!="identify":
		panel="identify"
		online_status="Ваш позывной нарушает правила игры. Выберите новый."
		refresh.emit()
	_career_tick()
	if nickname_conflict and mode=="menu" and panel!="identify":
		panel="identify"
		online_status="Позывной уже занят. Выберите другой."
		refresh.emit()
	var now=Time.get_ticks_msec()
	if active and signup_retry_at>0 and now>=signup_retry_at:
		signup_retry_at=0
		register_profile()
	if active and not online_leave_pending.is_empty() and now>=online_leave_retry_at:
		_send_online_leave()
	if online_retry>0 and now>=online_retry and active:
		online_retry=0
		online_busy=true
		net.connect_session(net.token)
	if panel=="online_queue":
		var sec=maxi(0,ceili((online_deadline-now)/1000.0))
		if sec!=remaining:
			remaining=sec
			refresh.emit()
	if not online_active:
		super.tick(minf(dt,.15))
		return
	if not active: return
	if online_sync_at>0 and now>=online_sync_at and net.is_authorized() and online_leave_pending.is_empty():
		online_sync_at=0
		online_reconnecting=true
		net.resume_session()
		refresh.emit()
	if msg_age>0:
		msg_age-=dt
		if msg_age<=0: msg="";refresh.emit()
	if mode=="prep":
		var sec=ceili(clock)
		clock=maxf(0.0,(online_deadline-now)/1000.0)
		if sec!=ceili(clock): refresh.emit()
	elif mode=="battle":
		elapsed=minf(.1,elapsed+dt)
		for f in fields: f.age_fx(dt)
		_update_remote_strikes()
	elif mode=="result":
		var before=ceili(result_wait)
		result_wait=maxf(0.0,(online_deadline-now)/1000.0)
		if before!=ceili(result_wait): refresh.emit()



func _career_tick():
	if not net.is_authorized() or not net.supports_career or career_account_mismatch: return
	var now=Time.get_ticks_msec()
	if career_pending_at>0 and now-career_pending_at<10000: return
	if now<career_next_sync: return
	var payload=career.sync_payload()
	# Sync after changes promptly, and poll for authoritative ranked results.
	var dirty=not career_restore_pending and (not career_server_ok or payload!=career_last_payload)
	career_next_sync=now+(2000 if dirty else 15000)
	if (net.sync_career(payload,int(career.d.server_revision)) if dirty else net.get_career()):
		career_sent=payload
		career_pending_at=now
		career_last_payload=payload

func _career_received(state):
	if career_account_mismatch: return
	var current=career.sync_payload()
	# Do not overwrite a newer local choice made while a request was in flight.
	var accept=current==career_sent
	career.merge_server(state,str(net.profile.get("id","")),accept)
	career_restore_pending=false
	career_server_ok=true
	career_pending_at=0
	if not accept: career_next_sync=0
	else: career_last_payload=career.sync_payload()
	last_party_presence=-1
	refresh.emit()
