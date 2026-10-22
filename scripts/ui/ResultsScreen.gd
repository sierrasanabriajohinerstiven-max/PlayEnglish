class_name ResultsScreen
extends CanvasLayer
## Pantalla de "RACE FINISHED": puestos, tiempo, récord, desglose de
## monedas y botones. Es solo presentación: recibe los datos ya calculados
## (offline: por el cliente local; online: por el servidor).

signal replay_requested
signal back_requested   ## Menú principal (offline) o lobby (online).

var _root: Control
var _panel: Control
var _content: VBoxContainer
var _scroll: ScrollContainer
var _buttons: HBoxContainer
var _replay_btn: Button
var _back_btn: Button
var online: bool = false


func _ready() -> void:
	layer = 70
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	UITheme.full_rect(_root)
	_root.visible = false
	add_child(_root)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	UITheme.full_rect(dim)
	_root.add_child(dim)
	var center := CenterContainer.new()
	UITheme.full_rect(center)
	_root.add_child(center)
	var panel := UITheme.panel(UITheme.PANEL, 30)
	panel.custom_minimum_size = Vector2(780, 0)
	center.add_child(panel)
	_panel = panel
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	panel.add_child(column)
	# El contenido se desplaza si no cabe; los botones quedan fijos debajo y siempre se ven.
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(_scroll)
	_content = VBoxContainer.new()
	_content.add_theme_constant_override("separation", 6)
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_content)
	_buttons = HBoxContainer.new()
	_buttons.add_theme_constant_override("separation", 18)
	column.add_child(_buttons)
	get_viewport().size_changed.connect(_fit_scroll)


## Altura del área desplazable: lo que quede de pantalla menos márgenes, botones y rótulo.
func _fit_scroll() -> void:
	var avail := get_viewport().get_visible_rect().size.y - 220.0
	_scroll.custom_minimum_size.y = clampf(minf(_content.get_combined_minimum_size().y, avail), 120.0, avail)


func _pop_in(c: Control) -> void:
	c.pivot_offset = c.size * 0.5
	c.modulate.a = 0.0
	c.scale = Vector2(0.92, 0.92)
	var tw := c.create_tween().set_parallel(true).set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(c, "modulate:a", 1.0, 0.2)
	tw.tween_property(c, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func is_open() -> bool:
	return _root.visible


func hide_screen() -> void:
	_root.visible = false


## standings: Array de { name, position, time, finished, is_local }.
## breakdown: resultado de RewardCalculator.compute().
func show_result(result: RaceResult, breakdown: Dictionary, standings: Array, track_name: String) -> void:
	for c in _content.get_children():
		c.queue_free()
	_content.add_child(UITheme.title("DEFEAT" if result.lost else "RACE FINISHED", 44, UITheme.BAD if result.lost else UITheme.TEXT, HORIZONTAL_ALIGNMENT_CENTER))
	if result.lost:
		_content.add_child(UITheme.label("You crossed the line without every letter", 20, UITheme.BAD, HORIZONTAL_ALIGNMENT_CENTER))
	_content.add_child(UITheme.label(track_name, 20, UITheme.TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER))

	for e: Dictionary in standings:
		_content.add_child(_standing_row(e))
	_content.add_child(UITheme.label("Time", 20, UITheme.TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER))
	_content.add_child(UITheme.title(RaceResult.format_time(result.time), 60, UITheme.ACCENT, HORIZONTAL_ALIGNMENT_CENTER))
	if result.new_record:
		_content.add_child(UITheme.label("NEW PERSONAL BEST!", 28, UITheme.GOOD, HORIZONTAL_ALIGNMENT_CENTER))
	elif result.previous_record > 0.0:
		_content.add_child(UITheme.label("Best: " + RaceResult.format_time(result.previous_record), 22, UITheme.TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER))
	_content.add_child(UITheme.spacer(2))
	var lines := [
		["Finish", breakdown.get("finish", 0)],
		["Time bonus", breakdown.get("time_bonus", 0)],
		["Position", breakdown.get("position_bonus", 0)],
		["Coins collected", breakdown.get("pickups", 0)],
		["Word", breakdown.get("word", 0)],
		["Tricks", breakdown.get("tricks", 0)],
	]
	for l: Array in lines:
		if int(l[1]) > 0:
			_content.add_child(_money_row(l[0], int(l[1])))
	_content.add_child(UITheme.label("+%d" % int(breakdown.get("total", 0)), 48, UITheme.GOLD, HORIZONTAL_ALIGNMENT_CENTER))

	for c in _buttons.get_children():
		c.queue_free()
	_replay_btn = UITheme.button("PLAY AGAIN", func() -> void: replay_requested.emit(), true, 28)
	_replay_btn.custom_minimum_size.y = 64
	_replay_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_back_btn = UITheme.button("BACK TO LOBBY" if online else "MENU", func() -> void: back_requested.emit(), false, 28)
	_back_btn.custom_minimum_size.y = 64
	_back_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_buttons.add_child(_replay_btn)
	_buttons.add_child(_back_btn)

	_root.visible = true
	_fit_scroll.call_deferred()
	_pop_in(_panel)
	_replay_btn.grab_focus()


func _standing_row(e: Dictionary) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	var pos: int = e.get("position", 1)
	var badge := PositionBadge.new()
	badge.position_number = pos
	badge.custom_minimum_size = Vector2(40, 40)
	row.add_child(badge)
	var name_col := UITheme.ACCENT if e.get("is_local", false) else UITheme.TEXT
	var name_label := UITheme.label(str(e.get("name", "Player")), 26, name_col)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(name_label)
	var t := "LEFT" if not e.get("finished", true) else RaceResult.format_time(float(e.get("time", 0.0)))
	row.add_child(UITheme.label(t, 24, UITheme.TEXT_DIM, HORIZONTAL_ALIGNMENT_RIGHT))
	return row


func _money_row(label_text: String, amount: int) -> Control:
	var row := HBoxContainer.new()
	var l := UITheme.label(label_text, 22, UITheme.TEXT)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	row.add_child(UITheme.label("+%d" % amount, 22, UITheme.GOLD, HORIZONTAL_ALIGNMENT_RIGHT))
	return row


## Círculo de medalla con el número de puesto (oro, plata, bronce).
class PositionBadge extends Control:
	var position_number: int = 1

	func _draw() -> void:
		var col := UITheme.TEXT_DIM
		match position_number:
			1: col = UITheme.GOLD
			2: col = UITheme.SILVER
			3: col = UITheme.BRONZE
		var c := size * 0.5
		draw_circle(c, minf(size.x, size.y) * 0.5, col)
		draw_circle(c, minf(size.x, size.y) * 0.5 - 5.0, col.darkened(0.25))
		var font := ThemeDB.fallback_font
		var text := str(position_number)
		var fs := 28
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, -1, fs).x
		draw_string(font, Vector2(c.x - w * 0.5, c.y + fs * 0.35), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
