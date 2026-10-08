class_name UpgradeScreen
extends MenuScreen
## MEJORAS: compra niveles de mejora para la moto elegida y muestra el efecto en sus estadísticas.

var _vehicle_id: StringName = &""
var _rows: VBoxContainer
var _preview: GarageStage
var _name_label: Label
var _bars: StatBars


func _ready() -> void:
	setup_screen("MEJORAS")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 28)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(row)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	row.add_child(scroll)
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 10)
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_rows)

	var right := VBoxContainer.new()
	right.custom_minimum_size = Vector2(520, 0)
	right.add_theme_constant_override("separation", 10)
	row.add_child(right)

	var switcher := HBoxContainer.new()
	var prev := UITheme.button("<", func() -> void: _cycle(-1), false, 30)
	prev.custom_minimum_size = Vector2(76, 76)
	var next := UITheme.button(">", func() -> void: _cycle(1), false, 30)
	next.custom_minimum_size = Vector2(76, 76)
	_name_label = UITheme.title("", 40, UITheme.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	_name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	switcher.add_child(prev)
	switcher.add_child(_name_label)
	switcher.add_child(next)
	right.add_child(switcher)
	_preview = GarageStage.new()
	_preview.custom_minimum_size = Vector2(0, 190)
	right.add_child(_preview)
	_bars = StatBars.new()
	_bars.gap = 3
	right.add_child(_bars)
	right.add_child(UITheme.label("Verde = mejora sobre la moto base", 17, UITheme.TEXT_DIM))


func on_shown() -> void:
	_vehicle_id = StringName(SaveManager.data.selected_vehicle)
	super.on_shown()


func _cycle(dir: int) -> void:
	var owned: Array[StringName] = []
	for v in GameData.vehicle_list():
		if ProgressionManager.owns_vehicle(SaveManager.data, v.id):
			owned.append(v.id)
	if owned.is_empty():
		return
	var i := maxi(0, owned.find(_vehicle_id))
	_vehicle_id = owned[(i + dir + owned.size()) % owned.size()]
	refresh()


func refresh() -> void:
	if _rows == null:
		return
	var p := SaveManager.data
	var v := GameData.vehicle(_vehicle_id)
	if v == null or not ProgressionManager.owns_vehicle(p, _vehicle_id):
		_vehicle_id = StringName(p.selected_vehicle)
		v = GameData.vehicle(_vehicle_id)
	if v == null:
		return
	_name_label.text = v.display_name.to_upper()
	_preview.show_vehicle(Customization.apply(p, v), false)
	_bars.set_ratings(ProgressionManager.build_stats(p, v).ratings(), VehicleStats.from_data(v).ratings())
	clear(_rows)
	for u in GameData.upgrade_list():
		_rows.add_child(_make_row(u, v))


func _make_row(u: UpgradeData, v: VehicleData) -> Control:
	var p := SaveManager.data
	var lvl := ProgressionManager.upgrade_level(p, v.id, u.id)
	var panel := UITheme.panel(UITheme.PANEL, 16)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 14)
	panel.add_child(hb)

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_child(UITheme.label(u.display_name.to_upper(), 26, UITheme.TEXT))
	var desc := UITheme.label(u.description, 17, UITheme.TEXT_DIM)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_child(desc)
	var delta := _delta_text(u, v, lvl)
	if delta != "":
		info.add_child(UITheme.label(delta, 19, UITheme.GOOD))
	var pips := LevelPips.new()
	pips.max_level = u.max_level
	pips.level = lvl
	pips.custom_minimum_size = Vector2(0, 18)
	info.add_child(pips)
	hb.add_child(info)

	var cost := u.cost_for(lvl)
	var lvl_label := UITheme.title("NV %d/%d" % [lvl, u.max_level], 22, UITheme.TEXT_DIM, HORIZONTAL_ALIGNMENT_RIGHT)
	lvl_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(lvl_label)
	var btn := UITheme.button("MÁXIMO" if cost < 0 else "MEJORAR  %d" % cost, func() -> void: _buy(u), cost >= 0, 24)
	btn.custom_minimum_size = Vector2(210, 70)
	btn.disabled = cost < 0 or p.coins < cost
	hb.add_child(btn)
	return panel


## "VELOCIDAD  72 → 78": la estadística que más cambia al subir un nivel (vacío en nivel máximo).
func _delta_text(u: UpgradeData, v: VehicleData, lvl: int) -> String:
	if lvl >= u.max_level:
		return ""
	var levels: Dictionary = ProgressionManager.upgrade_levels(SaveManager.data, v.id).duplicate()
	var now := UpgradeManager.build_stats(v, levels).ratings()
	levels[String(u.id)] = lvl + 1
	var nxt := UpgradeManager.build_stats(v, levels).ratings()
	var best: StringName = &""
	var best_d := 0.0
	for k: StringName in now:
		var d := absf(float(nxt[k]) - float(now[k]))
		if d > best_d:
			best_d = d
			best = k
	if best == &"":
		return ""
	var label := String(best).to_upper()
	for e: Array in StatBars.LABELS:
		if e[0] == best:
			label = e[1]
	return "%s  %d → %d" % [label, roundi(float(now[best]) * 100.0), roundi(float(nxt[best]) * 100.0)]


func _buy(u: UpgradeData) -> void:
	var res := ProgressionManager.buy_upgrade(SaveManager.data, _vehicle_id, u)
	if res.ok:
		SaveManager.commit()
		toast("%s mejorado" % u.display_name, UITheme.GOOD)
	else:
		toast(res.error, UITheme.BAD)


class LevelPips extends Control:
	var max_level: int = 5
	var level: int = 0

	func _draw() -> void:
		var gap := 8.0
		var w := minf(46.0, (size.x - gap * (max_level - 1)) / maxf(max_level, 1))
		for i in max_level:
			var col := UITheme.ACCENT if i < level else Color(1, 1, 1, 0.12)
			draw_rect(Rect2(i * (w + gap), 2.0, w, size.y - 4.0), col)
