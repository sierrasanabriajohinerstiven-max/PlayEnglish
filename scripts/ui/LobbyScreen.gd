class_name LobbyScreen
extends MenuScreen
## LOBBY: jugadores de la sala, moto, estado (listo / no listo), anfitrión,
## selección de moto y botón de inicio para el anfitrión.

signal room_left

var _code_label: Label
var _list: VBoxContainer
var _ready_btn: Button
var _start_btn: Button
var _hint: Label
var _vehicle_label: Label
var _stage: GarageStage
var _track_label: Label


func _ready() -> void:
	setup_screen("SALA", "SALIR")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 28)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(row)

	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 8)
	row.add_child(left)
	var code_row := HBoxContainer.new()
	code_row.add_theme_constant_override("separation", 14)
	_code_label = UITheme.title("", 44, UITheme.TEXT)
	code_row.add_child(_code_label)
	var copy := UITheme.button("COPIAR CÓDIGO", _copy_code, false, 22)
	copy.custom_minimum_size = Vector2(220, 56)
	code_row.add_child(copy)
	left.add_child(code_row)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left.add_child(scroll)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 8)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list)

	var right := VBoxContainer.new()
	right.custom_minimum_size = Vector2(430, 0)
	right.add_theme_constant_override("separation", 12)
	row.add_child(right)
	right.add_child(UITheme.label("TU MOTO", 20, UITheme.TEXT_DIM))
	_stage = GarageStage.new()
	_stage.custom_minimum_size = Vector2(0, 190)
	right.add_child(_stage)
	var switcher := HBoxContainer.new()
	var prev := UITheme.button("<", func() -> void: _cycle_vehicle(-1), false, 28)
	prev.custom_minimum_size = Vector2(70, 70)
	var next := UITheme.button(">", func() -> void: _cycle_vehicle(1), false, 28)
	next.custom_minimum_size = Vector2(70, 70)
	_vehicle_label = UITheme.title("", 34, UITheme.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	_vehicle_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_vehicle_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	switcher.add_child(prev)
	switcher.add_child(_vehicle_label)
	switcher.add_child(next)
	right.add_child(switcher)
	right.add_child(UITheme.label("PISTA", 20, UITheme.TEXT_DIM))
	_track_label = UITheme.label("", 30, UITheme.TEXT)
	right.add_child(_track_label)
	right.add_child(UITheme.spacer(6))
	_ready_btn = UITheme.button("LISTO", _toggle_ready, false, 32)
	right.add_child(_ready_btn)
	_start_btn = UITheme.button("INICIAR CARRERA", func() -> void: NetworkManager.lobby.start_race(), true, 32)
	right.add_child(_start_btn)
	_hint = UITheme.label("", 20, UITheme.TEXT_DIM)
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right.add_child(_hint)

	var lobby := NetworkManager.lobby
	lobby.room_changed.connect(func(_r: Dictionary) -> void: refresh())
	lobby.left.connect(func(_reason: String) -> void:
		if visible:
			room_left.emit())
	lobby.error_raised.connect(func(_c: String, message: String) -> void:
		if visible:
			toast(message, UITheme.BAD))
	back_requested.connect(func() -> void: NetworkManager.lobby.leave())


func refresh() -> void:
	var lobby := NetworkManager.lobby
	if _list == null or not lobby.in_room:
		return
	_code_label.text = "SALA: %s" % lobby.code()
	clear(_list)
	for p: Dictionary in lobby.players():
		_list.add_child(_player_row(p))
	var me := lobby.my_entry()
	var v := GameData.vehicle(StringName(str(me.get("vehicle", "rookie"))))
	_vehicle_label.text = v.display_name.to_upper() if v != null else "?"
	if v != null and (_stage.vehicle == null or _stage.vehicle.id != v.id):
		_stage.show_vehicle(Customization.apply(SaveManager.data, v), false, 1)
	var t := GameData.track(StringName(str(lobby.room.get("track", ""))))
	_track_label.text = t.display_name if t != null else "?"
	var host := lobby.is_host()
	_ready_btn.visible = not host
	_ready_btn.text = "NO ESTOY LISTO" if me.get("ready", false) else "LISTO"
	UITheme.style_button(_ready_btn, not me.get("ready", false), 32)
	_start_btn.visible = host
	_start_btn.disabled = not lobby.can_start()
	if host:
		var connected := 0
		for p: Dictionary in lobby.players():
			if p.connected:
				connected += 1
		var need := int(lobby.room.get("min_players", NetProtocol.MIN_PLAYERS_TO_START))
		if connected < need:
			_hint.text = "Faltan jugadores: se necesitan al menos %d. Comparte el código." % need
		elif not lobby.all_ready():
			_hint.text = "Esperando a que todos estén listos."
		else:
			_hint.text = "¡Todo listo! Pulsa INICIAR CARRERA."
	else:
		_hint.text = "Marca LISTO cuando quieras. El anfitrión inicia la carrera."


func _player_row(p: Dictionary) -> Control:
	var mine := int(p.id) == NetworkManager.my_peer_id
	var panel := UITheme.panel(UITheme.PANEL)
	if mine:
		(panel as NeonPanel).border = UITheme.ACCENT
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 14)
	panel.add_child(hb)
	var v := GameData.vehicle(StringName(str(p.vehicle)))
	var mini := MiniBike.new()
	mini.vehicle = Customization.with_indices(v, int(p.get("paint", 0)), int(p.get("suit", 0)))
	mini.custom_minimum_size = Vector2(150, 74)
	hb.add_child(mini)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var name_text := str(p.name) + ("   ★ ANFITRIÓN" if p.host else "")
	info.add_child(UITheme.title(name_text, 26, UITheme.ACCENT if mine else UITheme.TEXT))
	info.add_child(UITheme.label((v.display_name.to_upper() if v != null else "?"), 19, UITheme.TEXT_DIM))
	hb.add_child(info)
	var state_text := "DESCONECTADO" if not p.connected else ("LISTO" if p.ready else "ESPERANDO")
	var state_col := UITheme.BAD if not p.connected else (UITheme.GOOD if p.ready else UITheme.TEXT_DIM)
	var st := UITheme.title(state_text, 22, state_col, HORIZONTAL_ALIGNMENT_RIGHT)
	st.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(st)
	return panel


func _toggle_ready() -> void:
	var me := NetworkManager.lobby.my_entry()
	NetworkManager.lobby.set_ready(not me.get("ready", false))


func _cycle_vehicle(dir: int) -> void:
	var list := GameData.vehicle_list()
	var me := NetworkManager.lobby.my_entry()
	var idx := 0
	for i in list.size():
		if String(list[i].id) == str(me.get("vehicle", "")):
			idx = i
	NetworkManager.lobby.set_vehicle(String(list[(idx + dir + list.size()) % list.size()].id))


func _copy_code() -> void:
	DisplayServer.clipboard_set(NetworkManager.lobby.code())
	toast("Código copiado: %s" % NetworkManager.lobby.code(), UITheme.GOOD)


## Moto pequeña para las tarjetas de jugador.
class MiniBike extends Control:
	var vehicle: VehicleData

	func _draw() -> void:
		if vehicle == null:
			return
		var k := 0.62
		BikeArt.draw_static(self, vehicle, Vector2(size.x * 0.5, size.y * 0.42), k, 0.3, false)
