class_name VehicleScreen
extends MenuScreen
## GARAGE: la moto en grande sobre una plataforma, estadísticas, nivel de mejoras
## y las acciones SELECCIONAR / MEJORAR / PERSONALIZAR.

signal upgrade_requested

var _viewed: StringName = &""
var _stage: GarageStage
var _name_label: Label
var _tag_label: Label
var _level_label: Label
var _desc_label: Label
var _bars: StatBars
var _dots: HBoxContainer
var _action: Button
var _upgrade_btn: Button
var _custom_btn: Button
var _stats_panel: Control
var _custom_panel: Control
var _paint_row: HFlowContainer
var _suit_row: HFlowContainer
var _custom_hint: Label
var _customizing: bool = false


func _ready() -> void:
	setup_screen("GARAGE")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(row)

	# Escenario central con flechas a los lados, nombre y puntos de página.
	var center := VBoxContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.add_theme_constant_override("separation", 6)
	row.add_child(center)
	_name_label = UITheme.title("", 54, UITheme.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	center.add_child(_name_label)
	_tag_label = UITheme.label("", 22, UITheme.TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER)
	center.add_child(_tag_label)
	var stage_row := HBoxContainer.new()
	stage_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center.add_child(stage_row)
	var prev := UITheme.button("<", func() -> void: _cycle(-1), false, 34)
	prev.custom_minimum_size = Vector2(70, 70)
	prev.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	stage_row.add_child(prev)
	_stage = GarageStage.new()
	_stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage_row.add_child(_stage)
	var next := UITheme.button(">", func() -> void: _cycle(1), false, 34)
	next.custom_minimum_size = Vector2(70, 70)
	next.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	stage_row.add_child(next)
	_dots = HBoxContainer.new()
	_dots.alignment = BoxContainer.ALIGNMENT_CENTER
	_dots.add_theme_constant_override("separation", 10)
	center.add_child(_dots)

	# Panel derecho: nivel, descripción y barras.
	var panel := UITheme.panel(UITheme.PANEL)
	panel.custom_minimum_size = Vector2(410, 0)
	row.add_child(panel)
	_stats_panel = panel
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 8)
	panel.add_child(right)
	_level_label = UITheme.title("", 30, UITheme.ACCENT)
	right.add_child(_level_label)
	_desc_label = UITheme.label("", 19, UITheme.TEXT_DIM)
	_desc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_desc_label.custom_minimum_size.y = 56
	right.add_child(_desc_label)
	_bars = StatBars.new()
	right.add_child(_bars)

	# Panel de personalización (sustituye al de estadísticas mientras se edita).
	_custom_panel = UITheme.panel(UITheme.PANEL)
	_custom_panel.custom_minimum_size = Vector2(410, 0)
	_custom_panel.visible = false
	row.add_child(_custom_panel)
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 10)
	_custom_panel.add_child(cv)
	cv.add_child(UITheme.title("CUSTOMIZE", 30, UITheme.ACCENT))
	cv.add_child(UITheme.label("PAINT", 18, UITheme.TEXT_DIM))
	_paint_row = HFlowContainer.new()
	_paint_row.add_theme_constant_override("h_separation", 10)
	_paint_row.add_theme_constant_override("v_separation", 10)
	cv.add_child(_paint_row)
	cv.add_child(UITheme.spacer(8))
	cv.add_child(UITheme.label("RIDER SUIT", 18, UITheme.TEXT_DIM))
	_suit_row = HFlowContainer.new()
	_suit_row.add_theme_constant_override("h_separation", 10)
	_suit_row.add_theme_constant_override("v_separation", 10)
	cv.add_child(_suit_row)
	_custom_hint = UITheme.label("", 18, UITheme.TEXT_DIM)
	_custom_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cv.add_child(_custom_hint)

	# Acciones.
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 14)
	content.add_child(actions)
	_action = UITheme.button("", _on_action, true, 28)
	_upgrade_btn = UITheme.button("UPGRADE", _on_upgrade, false, 28)
	_custom_btn = UITheme.button("CUSTOMIZE", _on_customize, false, 28)
	for b: Button in [_action, _upgrade_btn, _custom_btn]:
		b.custom_minimum_size = Vector2(0, 72)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		actions.add_child(b)


func on_shown() -> void:
	_viewed = StringName(SaveManager.data.selected_vehicle)
	_customizing = false
	super.on_shown()
	_show_stage(1)


## Cambia de moto con las flechas (o ←/→) y anima la entrada.
func _cycle(dir: int) -> void:
	var list := GameData.vehicle_list()
	var i := 0
	for k in list.size():
		if list[k].id == _viewed:
			i = k
	_viewed = list[(i + dir + list.size()) % list.size()].id
	refresh()
	_show_stage(dir)
	AudioManager.play_ui(&"click")


## Muestra en el escenario la moto vista con los colores elegidos por el jugador.
func _show_stage(dir: int) -> void:
	var p := SaveManager.data
	_stage.show_vehicle(Customization.apply(p, GameData.vehicle(_viewed)), not ProgressionManager.owns_vehicle(p, _viewed), dir)


func _on_customize() -> void:
	if not ProgressionManager.owns_vehicle(SaveManager.data, _viewed):
		toast("Buy the bike to customize it", UITheme.BAD)
		return
	_customizing = not _customizing
	_update_detail()


func _pick(is_paint: bool, idx: int) -> void:
	var p := SaveManager.data
	var c := Customization.choice(p, _viewed)
	Customization.set_choice(p, _viewed, idx if is_paint else c.paint, c.suit if is_paint else idx)
	SaveManager.commit()
	AudioManager.play_ui(&"click")
	_show_stage(0)


func _fill_swatches(row: Control, palette: Array[Dictionary], selected: int, is_paint: bool) -> void:
	clear(row)
	for i in palette.size():
		var sw := Swatch.new()
		sw.color = palette[i].color
		sw.selected = i == selected
		sw.tooltip_text = palette[i].name
		sw.pressed.connect(_pick.bind(is_paint, i))
		row.add_child(sw)


func _unhandled_key_input(event: InputEvent) -> void:
	super._unhandled_key_input(event)
	if visible and event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_LEFT:
			_cycle(-1)
		elif event.keycode == KEY_RIGHT:
			_cycle(1)


func refresh() -> void:
	if _name_label == null:
		return
	_update_detail()


func _update_detail() -> void:
	var v := GameData.vehicle(_viewed)
	if v == null:
		return
	var p := SaveManager.data
	var owned := ProgressionManager.owns_vehicle(p, v.id)
	var selected := String(v.id) == p.selected_vehicle
	_name_label.text = v.display_name.to_upper()
	_desc_label.text = v.description
	var stats := ProgressionManager.build_stats(p, v) if owned else VehicleStats.from_data(v)
	_bars.set_ratings(stats.ratings(), VehicleStats.from_data(v).ratings())
	_stage.locked = not owned
	if not owned:
		_customizing = false
	_stats_panel.visible = not _customizing
	_custom_panel.visible = _customizing
	_custom_btn.text = "DONE" if _customizing else "CUSTOMIZE"
	UITheme.style_button(_custom_btn, _customizing, 28)
	if _customizing:
		var ch := Customization.choice(p, v.id)
		_fill_swatches(_paint_row, Customization.PAINTS, ch.paint, true)
		_fill_swatches(_suit_row, Customization.SUITS, ch.suit, false)
		_custom_hint.text = "Pintura: %s   ·   Traje: %s
Solo cambia tu aspecto; no afecta a la física." % [Customization.PAINTS[ch.paint].name, Customization.SUITS[ch.suit].name]

	var lvl := 0
	var max_lvl := 0
	var levels := ProgressionManager.upgrade_levels(p, v.id)
	for u in GameData.upgrade_list():
		max_lvl += u.max_level
		lvl += int(levels.get(String(u.id), 0))
	_level_label.text = "LEVEL %d / %d" % [lvl, max_lvl] if owned else "LOCKED"
	var podiums := int(p.stats.get("podiums", 0))
	_tag_label.text = "IN USE" if selected else ("IN YOUR GARAGE" if owned else "%d CC  ·  %d COINS  ·  PODIUMS %d/%d" % [v.displacement_cc, v.price, podiums, v.podiums_needed])

	_upgrade_btn.disabled = not owned
	if not owned:
		_action.text = "BUY  %d" % v.price if podiums >= v.podiums_needed else "NEED %d PODIUMS" % v.podiums_needed
		_action.disabled = p.coins < v.price or podiums < v.podiums_needed
	elif selected:
		_action.text = "SELECTED"
		_action.disabled = true
	else:
		_action.text = "SELECT"
		_action.disabled = false

	clear(_dots)
	for k in GameData.vehicle_list():
		var d := ColorRect.new()
		d.custom_minimum_size = Vector2(26 if k.id == _viewed else 10, 6)
		d.color = UITheme.ACCENT if k.id == _viewed else Color(1, 1, 1, 0.25)
		_dots.add_child(d)


func _on_upgrade() -> void:
	var p := SaveManager.data
	if not ProgressionManager.owns_vehicle(p, _viewed):
		toast("Buy the bike to upgrade it", UITheme.BAD)
		return
	if String(_viewed) != p.selected_vehicle:
		ProgressionManager.select_vehicle(p, _viewed)
		SaveManager.commit()
	upgrade_requested.emit()


func _on_action() -> void:
	var v := GameData.vehicle(_viewed)
	if v == null:
		return
	var p := SaveManager.data
	var res: Dictionary
	if ProgressionManager.owns_vehicle(p, v.id):
		res = ProgressionManager.select_vehicle(p, v.id)
		if res.ok:
			toast("%s is ready to race" % v.display_name, UITheme.GOOD)
	else:
		res = ProgressionManager.buy_vehicle(p, v)
		if res.ok:
			ProgressionManager.select_vehicle(p, v.id)
			toast("%s bought!" % v.display_name, UITheme.GOLD)
	if res.ok:
		SaveManager.commit()
	else:
		toast(res.error, UITheme.BAD)


## Muestra de color redonda; la de índice 0 ("original") se dibuja tachada.
class Swatch extends Button:
	var color: Color = Color.WHITE
	var selected: bool = false

	func _init() -> void:
		custom_minimum_size = Vector2(52, 52)
		focus_mode = Control.FOCUS_ALL
		for st in ["normal", "hover", "pressed", "disabled", "focus"]:
			add_theme_stylebox_override(st, StyleBoxEmpty.new())

	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.36
		if color.a < 0.5:
			draw_circle(c, r, Color(0.2, 0.2, 0.24))
			draw_line(c + Vector2(-r, r) * 0.7, c + Vector2(r, -r) * 0.7, Color(1, 1, 1, 0.6), 3.0, true)
		else:
			draw_circle(c, r, color)
			draw_arc(c, r, 0.0, TAU, 32, Color(1, 1, 1, 0.25), 1.5, true)
		if selected:
			draw_arc(c, r + 6.0, 0.0, TAU, 40, UITheme.ACCENT, 3.5, true)
		elif is_hovered() or has_focus():
			draw_arc(c, r + 6.0, 0.0, TAU, 40, Color(1, 1, 1, 0.55), 2.0, true)
