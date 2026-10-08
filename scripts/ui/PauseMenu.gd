class_name PauseMenu
extends CanvasLayer
## Menú de pausa. Se abre con ESC/P, con el botón "atrás" de Android y
## automáticamente cuando la app pierde el foco.

signal resumed
signal restart_requested
signal quit_requested

var _root: Control
var _box: Control
var _restart_btn: Button
var _quit_btn: Button
var enabled: bool = true   ## Desactivado, ignora la entrada (p. ej. en pantalla de resultados).
## Online la carrera no puede detenerse (los demás siguen corriendo): el menú
## se superpone sin pausar el árbol y no ofrece reiniciar.
var freeze_game: bool = true


func _ready() -> void:
	layer = 80
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.visible = false
	add_child(_root)

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 16)
	box.custom_minimum_size = Vector2(380, 0)
	center.add_child(box)
	_box = box

	var title := Label.new()
	title.text = "PAUSA"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 56)
	title.add_theme_font_override("font", UITheme.heading_font())
	title.add_theme_color_override("font_color", UITheme.TEXT)
	box.add_child(title)

	box.add_child(_make_button("CONTINUAR", resume))
	_restart_btn = _make_button("REINICIAR", func() -> void:
		resume()
		restart_requested.emit())
	box.add_child(_restart_btn)
	_quit_btn = _make_button("SALIR", func() -> void:
		resume()
		quit_requested.emit())
	box.add_child(_quit_btn)


func _make_button(text: String, on_press: Callable) -> Button:
	var b := UITheme.button(text, on_press, text == "CONTINUAR", 30)
	b.custom_minimum_size = Vector2(0, 76)
	return b


## Entrada con fundido y escala (el menú "salta" ligeramente al aparecer).
func _pop_in(c: Control) -> void:
	c.pivot_offset = c.size * 0.5
	c.modulate.a = 0.0
	c.scale = Vector2(0.92, 0.92)
	var tw := c.create_tween().set_parallel(true).set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(c, "modulate:a", 1.0, 0.18)
	tw.tween_property(c, "scale", Vector2.ONE, 0.26).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func is_open() -> bool:
	return _root.visible


## Configuración para carreras online: no congela el juego ni permite reiniciar.
func set_online_mode() -> void:
	freeze_game = false
	_restart_btn.visible = false
	_quit_btn.text = "ABANDONAR CARRERA"


func open() -> void:
	if not enabled or _root.visible:
		return
	_root.visible = true
	_pop_in(_box)
	if freeze_game:
		get_tree().paused = true


func resume() -> void:
	if not _root.visible:
		return
	_root.visible = false
	if freeze_game:
		get_tree().paused = false
	resumed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(InputConfig.PAUSE):
		if _root.visible:
			resume()
		else:
			open()
		get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_WM_GO_BACK_REQUEST:
			if _root.visible:
				resume()
			else:
				open()
		NOTIFICATION_APPLICATION_PAUSED:
			open()  # Android/iOS: la app pasa a segundo plano.
