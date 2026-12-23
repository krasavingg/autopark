extends Control
## Match-local, plain text only. The server echoes accepted messages to the sender.
var room=""
var muted=false
var unread=0
var lines:Array[String]=[]
var launcher=Button.new()
var box=Panel.new()
var history=RichTextLabel.new()
var edit=LineEdit.new()
var send=Button.new()
var mute=Button.new()
var transport
var next_send=0

func setup(net,font):
	transport=net
	net.chat_received.connect(receive)
	mouse_filter=MOUSE_FILTER_IGNORE
	hide()
	theme=Theme.new()
	theme.default_font=font
	theme.default_font_size=18
	add_child(launcher)
	launcher.size=Vector2(86,45)
	launcher.pressed.connect(toggle)
	add_child(box)
	box.position=Vector2(0,51)
	box.size=Vector2(570,244)
	var bg=StyleBoxFlat.new()
	bg.bg_color=Color("141a1efa")
	bg.set_corner_radius_all(8)
	bg.set_border_width_all(1)
	bg.border_color=Color("877654")
	box.add_theme_stylebox_override("panel",bg)
	box.hide()
	var title=Label.new()
	title.text="ЧАТ МАТЧА"
	title.modulate=Color("ffca66")
	var dismiss=Button.new()
	for spec in [[title,15,5,184,40],[mute,203,5,240,40],[dismiss,452,5,108,40],[history,14,50,542,133],[edit,10,188,418,46],[send,435,188,125,46]]:
		box.add_child(spec[0])
		spec[0].position=Vector2(spec[1],spec[2])
		spec[0].size=Vector2(spec[3],spec[4])
	dismiss.text="Закрыть"
	dismiss.pressed.connect(toggle)
	mute.pressed.connect(func():
		muted=not muted
		edit.editable=not muted
		if muted: edit.release_focus()
		update_text())
	history.scroll_following=true
	history.selection_enabled=false
	edit.max_length=160
	edit.placeholder_text="Сообщение всем игрокам"
	edit.text_submitted.connect(submit)
	send.text="Отправить"
	send.pressed.connect(func():submit(edit.text))
	update_text()

func sync(id:String,available:bool,x:float):
	position=Vector2(x+7,6)
	if id!=room:
		room=id
		lines.clear()
		edit.clear()
		unread=0
		next_send=0
		collapse()
		update_text()
	visible=available and room!="" and transport.supports_chat
	if not visible and box.visible: collapse()
	send.disabled=muted or not transport.is_authorized() or Time.get_ticks_msec()<next_send

func collapse():
	edit.release_focus()
	box.hide()

func toggle():
	if box.visible:
		collapse()
	else:
		unread=0
		box.show()
		update_text()

func submit(value:String):
	var body=value.strip_edges()
	if body.is_empty() or muted or not box.is_visible_in_tree() or Time.get_ticks_msec()<next_send: return
	if transport.send_chat(room,body):
		edit.clear()
		next_send=Time.get_ticks_msec()+1550
		send.disabled=true

func receive(data:Dictionary):
	if muted or room=="" or data.matchId!=room: return
	if data.has("text"):
		lines.append(str(data.name)+"  ·  "+str(data.text))
	else:
		lines.append("Сообщение не отправлено. Подождите пару секунд.")
	if lines.size()>50: lines.pop_front()
	if not box.visible: unread=mini(99,unread+1)
	update_text()

func update_text():
	launcher.text="Чат" if not unread else "Чат "+str(unread)
	launcher.modulate=Color("ffca66") if unread else Color.WHITE
	mute.text="Включить чат" if muted else "Отключить чат"
	history.text="Чат отключён" if muted else ("Здесь видны сообщения участников матча." if lines.is_empty() else "\n".join(lines))
