class_name SettingsScreen
extends MenuScreen
## CONFIGURACIÓN: volúmenes por bus, opacidad de los controles táctiles,
## nombre de jugador, panel de depuración y reinicio de progreso.

const SLIDERS := [
	["vol_master", "Volumen general"], ["vol_music", "Música"], ["vol_sfx", "Efectos"],
	["vol_engine", "Motor"], ["vol_ui", "Interfaz"], ["vol_env", "Ambiente"],
	["touch_opacity", "Opacidad de controles táctiles"],
]

var _name_edit: LineEdit
var _reset_btn: Button
var _reset_armed: bool = false


func _ready() -> void:
	setup_screen("AJUSTES")
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content.add_child(scroll)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(box)

	var name_row := HBoxContainer.new()
	var nl := UITheme.label("Nombre de jugador", 26, UITheme.TEXT)
	nl.custom_minimum_size.x = 420
	name_row.add_child(nl)
	_name_edit = LineEdit.new()
	_name_edit.max_length = 16
	_name_edit.custom_minimum_size = Vector2(380, 60)
	_name_edit.add_theme_font_size_override("font_size", 26)
	_name_edit.text_submitted.connect(func(_t: String) -> void: _commit_name())
	_name_edit.focus_exited.connect(_commit_name)
	name_row.add_child(_name_edit)
	box.add_child(name_row)

	for entry: Array in SLIDERS:
		box.add_child(_slider_row(entry[0], entry[1]))

	var blood := CheckButton.new()
	blood.text = "Efectos de sangre en las caídas"
	blood.add_theme_font_size_override("font_size", 24)
	blood.button_pressed = bool(SaveManager.data.settings.get("blood", true))
	blood.toggled.connect(func(on: bool) -> void:
		SaveManager.data.settings["blood"] = on
		SaveManager.commit())
	box.add_child(blood)

	var debug := CheckButton.new()
	debug.text = "Mostrar panel de depuración (FPS, física)"
	debug.add_theme_font_size_override("font_size", 24)
	debug.button_pressed = bool(SaveManager.data.settings.get("show_debug", false))
	debug.toggled.connect(func(on: bool) -> void:
		SaveManager.data.settings["show_debug"] = on
		SaveManager.commit())
	box.add_child(debug)

	var perf := CheckButton.new()
	perf.text = "Modo rendimiento (física a 60 Hz, para móviles lentos)"
	perf.add_theme_font_size_override("font_size", 24)
	perf.button_pressed = bool(SaveManager.data.settings.get("performance_mode", false))
	perf.toggled.connect(func(on: bool) -> void:
		SaveManager.data.settings["performance_mode"] = on
		GameManager.apply_performance_mode()
		SaveManager.commit())
	box.add_child(perf)

	_reset_btn = UITheme.button("REINICIAR TODO EL PROGRESO", _on_reset, false, 24)
	_reset_btn.custom_minimum_size.y = 64
	box.add_child(_reset_btn)


func on_shown() -> void:
	_reset_armed = false
	_reset_btn.text = "REINICIAR TODO EL PROGRESO"
	_name_edit.text = SaveManager.data.player_name
	super.on_shown()


func _slider_row(key: String, label_text: String) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	var l := UITheme.label(label_text, 26, UITheme.TEXT)
	l.custom_minimum_size.x = 420
	row.add_child(l)
	var s := HSlider.new()
	s.min_value = 0.1 if key == "touch_opacity" else 0.0
	s.max_value = 1.0
	s.step = 0.05
	s.value = float(SaveManager.data.settings.get(key, 1.0))
	s.custom_minimum_size = Vector2(380, 44)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var val := UITheme.label("%d%%" % int(round(s.value * 100.0)), 24, UITheme.ACCENT)
	val.custom_minimum_size.x = 80
	s.value_changed.connect(func(v: float) -> void:
		SaveManager.data.settings[key] = v
		val.text = "%d%%" % int(round(v * 100.0))
		SaveManager.mark_dirty()
		AudioManager.apply_settings())
	s.drag_ended.connect(func(_changed: bool) -> void: SaveManager.commit())
	row.add_child(s)
	row.add_child(val)
	return row


func _commit_name() -> void:
	var n := _name_edit.text.strip_edges()
	if n == "":
		n = "Piloto"
	if n != SaveManager.data.player_name:
		SaveManager.data.player_name = n
		SaveManager.commit()


func _on_reset() -> void:
	if not _reset_armed:
		_reset_armed = true
		_reset_btn.text = "¿SEGURO? PULSA DE NUEVO PARA BORRAR"
		return
	var keep_settings := SaveManager.data.settings.duplicate()
	var keep_name := SaveManager.data.player_name
	SaveManager.data = PlayerData.new_profile()
	SaveManager.data.settings = keep_settings
	SaveManager.data.player_name = keep_name
	SaveManager._ensure_defaults()
	SaveManager.commit()
	_reset_armed = false
	_reset_btn.text = "REINICIAR TODO EL PROGRESO"
	toast("Progreso reiniciado", UITheme.BAD)


func back_pressed_commit() -> void:
	_commit_name()
	SaveManager.commit()
