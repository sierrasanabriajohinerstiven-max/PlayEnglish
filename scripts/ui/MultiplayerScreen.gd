class_name MultiplayerScreen
extends MenuScreen
## MULTIJUGADOR: conexión al servidor dedicado y entrada a una sala
## (crear una nueva o unirse con el código que te pasó un amigo).

signal entered_room

const CONNECT_TIMEOUT_S := 8.0

var _address_edit: LineEdit
var _code_edit: LineEdit
var _status: Label
var _create_btn: Button
var _join_btn: Button
var _enter_btn: Button
var _code_row: Control
var _pending: Callable = Callable()
var _connecting: bool = false
var _attempt: int = 0


func _ready() -> void:
	setup_screen("MULTIPLAYER")
	var card := UITheme.panel(UITheme.PANEL)
	card.custom_minimum_size = Vector2(700, 0)
	card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	card.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	content.add_child(card)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	card.add_child(box)
	box.add_child(UITheme.title("PLAY ONLINE", 34, UITheme.TEXT))

	box.add_child(UITheme.label("SERVER", 18, UITheme.TEXT_DIM))
	_address_edit = LineEdit.new()
	_address_edit.custom_minimum_size = Vector2(0, 62)
	_address_edit.add_theme_font_size_override("font_size", 26)
	_address_edit.placeholder_text = "address:port (e.g. 203.0.113.5:24680)"
	_address_edit.text_submitted.connect(func(_t: String) -> void: _save_address())
	_address_edit.focus_exited.connect(_save_address)
	box.add_child(_address_edit)

	_create_btn = UITheme.button("CREATE ROOM", func() -> void: _connect_then(_do_create), true, 32)
	box.add_child(_create_btn)
	_join_btn = UITheme.button("JOIN ROOM", _toggle_join, false, 30)
	box.add_child(_join_btn)

	_code_row = HBoxContainer.new()
	_code_row.visible = false
	_code_row.add_theme_constant_override("separation", 12)
	_code_edit = LineEdit.new()
	_code_edit.custom_minimum_size = Vector2(0, 66)
	_code_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_code_edit.max_length = 8
	_code_edit.placeholder_text = "MX-48291"
	_code_edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_code_edit.add_theme_font_size_override("font_size", 34)
	_code_edit.text_submitted.connect(func(_t: String) -> void: _connect_then(_do_join))
	_code_row.add_child(_code_edit)
	_enter_btn = UITheme.button("ENTER", func() -> void: _connect_then(_do_join), true, 28)
	_enter_btn.custom_minimum_size = Vector2(190, 66)
	_code_row.add_child(_enter_btn)
	box.add_child(_code_row)

	_status = UITheme.label("", 24, UITheme.TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_status)

	var net := NetworkManager
	net.welcomed.connect(_on_welcomed)
	net.connection_failed.connect(func() -> void: _fail("Could not connect to the server"))
	net.disconnected.connect(func() -> void:
		if visible:
			_fail("Lost connection to the server"))
	net.error_received.connect(func(_code: String, message: String) -> void:
		if visible:
			_busy(false)
			_set_status(message, UITheme.BAD))
	net.lobby.room_changed.connect(_on_room_changed)


func on_shown() -> void:
	var saved := str(SaveManager.data.settings.get("server_address", ""))
	# Perfiles creados antes de publicar guardaron localhost: en la versión pública pasan al servidor real.
	if saved == "" or (not OS.is_debug_build() and saved.begins_with("127.0.0.1")):
		saved = NetProtocol.default_server_address()
	_address_edit.text = saved
	_busy(false)
	_set_status("You play as “%s”. Share the room code with your friends." % SaveManager.data.player_name, UITheme.TEXT_DIM)
	super.on_shown()


func _save_address() -> void:
	var addr := _address_edit.text.strip_edges()
	if addr != "" and addr != SaveManager.data.settings.get("server_address", ""):
		SaveManager.data.settings["server_address"] = addr
		SaveManager.commit()


func _toggle_join() -> void:
	_code_row.visible = not _code_row.visible
	if _code_row.visible:
		_code_edit.grab_focus()


func _set_status(text: String, color: Color = UITheme.TEXT_DIM) -> void:
	_status.text = text
	_status.add_theme_color_override("font_color", color)


func _busy(on: bool) -> void:
	_connecting = on
	_create_btn.disabled = on
	_join_btn.disabled = on
	_enter_btn.disabled = on


## Parte "host:puerto" (el puerto por defecto si no se indica).
func parse_address(text: String) -> Dictionary:
	var t := text.strip_edges()
	var port := NetProtocol.DEFAULT_PORT
	var host := t
	var idx := t.rfind(":")
	if idx > 0 and t.substr(idx + 1).is_valid_int():
		host = t.substr(0, idx)
		port = int(t.substr(idx + 1))
	return {"host": host, "port": clampi(port, 1, 65535)}


func _connect_then(action: Callable) -> void:
	if _connecting:
		return
	_save_address()
	if NetworkManager.is_client_connected() and NetworkManager.is_welcomed:
		action.call()
		return
	var addr := parse_address(_address_edit.text)
	if addr.host == "":
		_set_status("Type the server address", UITheme.BAD)
		return
	_pending = action
	_busy(true)
	_set_status("Connecting to %s:%d…" % [addr.host, addr.port], UITheme.ACCENT)
	var err := NetworkManager.connect_to_server(addr.host, addr.port, SaveManager.data.player_name, SaveManager.data.player_id)
	if err != OK:
		_fail("Could not start the connection (error %d)" % err)
		return
	_attempt += 1
	var my_attempt := _attempt
	await get_tree().create_timer(CONNECT_TIMEOUT_S, true, false, true).timeout
	if _connecting and my_attempt == _attempt:
		_fail("The server is not answering. Check the address and that it is running.")


func _on_welcomed(_info: Dictionary) -> void:
	if not _connecting:
		return
	_busy(false)
	_set_status("Connected.", UITheme.GOOD)
	var action := _pending
	_pending = Callable()
	if action.is_valid():
		action.call()


func _fail(message: String) -> void:
	_busy(false)
	_pending = Callable()
	NetworkManager.stop()
	_set_status(message, UITheme.BAD)


func _do_create() -> void:
	_busy(true)
	NetworkManager.lobby.create_room(SaveManager.data.selected_vehicle, SaveManager.data.selected_track)


func _do_join() -> void:
	var code := NetProtocol.normalize_code(_code_edit.text)
	if not NetProtocol.is_valid_room_code(code):
		_set_status("The code looks like MX-48291", UITheme.BAD)
		return
	_busy(true)
	NetworkManager.lobby.join_room(code, SaveManager.data.selected_vehicle)


func _on_room_changed(_room: Dictionary) -> void:
	if visible and _connecting:
		_busy(false)
		entered_room.emit()
	elif visible and NetworkManager.lobby.in_room:
		entered_room.emit()


## Al volver atrás se cierra la conexión (no se deja una sesión inactiva abierta).
func disconnect_if_idle() -> void:
	if not NetworkManager.lobby.in_room:
		NetworkManager.stop()
