class_name PlayScreen
extends MenuScreen
## JUGAR OFFLINE: resumen de moto y pista elegidas y arranque de la carrera.

signal start_requested(mode: StringName)
signal change_vehicle_requested
signal change_track_requested

var _preview: GarageStage
var _vehicle_label: Label
var _track_label: Label
var _record_label: Label
var _bars: StatBars


func _ready() -> void:
	setup_screen("JUGAR")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 30)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(row)

	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 10)
	row.add_child(left)
	_vehicle_label = UITheme.title("", 46, UITheme.TEXT)
	left.add_child(_vehicle_label)
	_preview = GarageStage.new()
	_preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_preview.custom_minimum_size = Vector2(0, 250)
	left.add_child(_preview)
	var stats_panel := UITheme.panel(UITheme.PANEL)
	left.add_child(stats_panel)
	_bars = StatBars.new()
	_bars.gap = 2
	stats_panel.add_child(_bars)

	var right := VBoxContainer.new()
	right.custom_minimum_size = Vector2(470, 0)
	right.add_theme_constant_override("separation", 12)
	row.add_child(right)
	right.add_child(UITheme.label("PISTA", 18, UITheme.TEXT_DIM))
	var track_card := UITheme.panel(UITheme.PANEL)
	right.add_child(track_card)
	var tc := VBoxContainer.new()
	track_card.add_child(tc)
	_track_label = UITheme.title("", 38, UITheme.TEXT)
	tc.add_child(_track_label)
	_record_label = UITheme.label("", 22, UITheme.TEXT_DIM)
	tc.add_child(_record_label)
	right.add_child(UITheme.spacer(8))
	right.add_child(UITheme.button("CARRERA", func() -> void: start_requested.emit(&"race"), true, 36))
	right.add_child(UITheme.button("ENTRENAR  (sin récord ni recompensa)", func() -> void: start_requested.emit(&"training"), false, 24))
	right.add_child(UITheme.button("CAMBIAR MOTO", func() -> void: change_vehicle_requested.emit(), false, 26))
	right.add_child(UITheme.button("CAMBIAR PISTA", func() -> void: change_track_requested.emit(), false, 26))


func refresh() -> void:
	if _preview == null:
		return
	var p := SaveManager.data
	var v := GameData.vehicle(StringName(p.selected_vehicle))
	var t := GameData.track(StringName(p.selected_track))
	if v == null or t == null:
		return
	_preview.show_vehicle(Customization.apply(p, v), false)
	_vehicle_label.text = v.display_name.to_upper()
	_bars.set_ratings(ProgressionManager.build_stats(p, v).ratings(), VehicleStats.from_data(v).ratings())
	_track_label.text = t.display_name
	var rec: Dictionary = p.records.get(String(t.id), {})
	_record_label.text = "Sin récord todavía" if rec.is_empty() else "Tu récord: %s (%s)" % [
		RaceResult.format_time(float(rec["time"])), str(rec.get("vehicle", "")).capitalize()]
