extends RefCounted
const PATH="user://push_settings.cfg"
var bridge: Object
var config=ConfigFile.new()
var installation=""
var social=false
var system=false
var status=""
var refresh_at=0
var register_at=0
var next_poll=0
var last_signature=""
var last_owner=""
var pending_signature=""
var pending_owner=""
var opened=""
var network
func setup(net):
	network=net
	config.load(PATH)
	installation=str(config.get_value("push","installation",""))
	if installation.length()!=64:
		installation=Crypto.new().generate_random_bytes(32).hex_encode()
	social=bool(config.get_value("push","social",false))
	system=bool(config.get_value("push","system",false))
	save()
	if OS.get_name()=="Android" and Engine.has_singleton("TankPush"):
		bridge=Engine.get_singleton("TankPush")
		bridge.refreshToken()
	elif OS.get_name()=="Android":
		status="В APK нет TankPush. Соберите через Gradle после setup.ps1."
	else: status="Доступно на Android с Firebase."
	network.authenticated.connect(func(_profile):last_signature="";next_poll=0)
	network.push_registered.connect(func(data):
		if bridge and bool(data.get("social",false))==(social and bool(bridge.notificationsAllowed())) and bool(data.get("system",false))==(system and bool(bridge.notificationsAllowed())):
			last_signature=pending_signature
			last_owner=pending_owner
			register_at=Time.get_ticks_msec()+600000
			status="FCM на сервере не настроен" if network.push_ready==false else "Настройки синхронизированы")
func save():
	config.set_value("push","installation",installation)
	config.set_value("push","social",social)
	config.set_value("push","system",system)
	config.save(PATH)
func toggle(category:String):
	if not bridge: return
	if category=="social": social=not social
	else: system=not system
	save()
	if social or system:
		bridge.requestPermission()
		bridge.refreshToken()
	last_signature=""
	next_poll=0
func poll():
	if not bridge: return false
	var now=Time.get_ticks_msec()
	if now<next_poll:return false
	next_poll=now+2000
	var old=status
	var clicked=str(bridge.takeNotice())
	if clicked!="":opened=clicked
	var token=str(bridge.currentToken())
	var allowed=bool(bridge.notificationsAllowed())
	if now>=refresh_at:
		refresh_at=now+(60000 if token=="" else 900000)
		bridge.refreshToken()
	if token=="":
		var reason=str(bridge.tokenState()) if bridge.has_method("tokenState") else "WAITING"
		status="Ошибка Firebase: проверьте настройки проекта" if reason=="INIT_FAILED" else ("Не удалось получить FCM-токен. Проверьте Google Play Services и сеть." if reason=="TOKEN_FAILED" else "Ожидаем Firebase")
	elif not network.is_authorized() or not network.supports_notifications:
		status="Нет подключения к серверу"
	elif network.push_ready==false:
		status="FCM на сервере не настроен"
	elif social or system:
		status="Уведомления разрешены" if allowed else "Разрешите уведомления в настройках Android"
	else:status="Push отключены"
	if token!="" and network.is_authorized() and network.supports_notifications:
		var owner=str(network.profile.get("id",""))
		var signature=owner+token+str(social and allowed)+str(system and allowed)
		if signature!=last_signature or owner!=last_owner or now>=register_at:
			if network.register_push(installation,token,social and allowed,system and allowed):
				pending_signature=signature
				pending_owner=owner
	return old!=status or clicked!=""

