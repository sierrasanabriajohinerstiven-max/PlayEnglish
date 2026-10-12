class_name RaceHUD
extends CanvasLayer
## HUD de carrera futurista: cronómetro, monedas, progreso, velocímetro de arco,
## cuenta atrás y avisos. Solo LEE el estado (RaceManager, Motorcycle,
## TrackManager), así sirve igual para offline y online. En online se alimentan
## las posiciones con set_standings().

signal pause_pressed

const KMH_PER_PX := 0.12   ## Conversión puramente estética px/s → km/h.

var moto: Motorcycle
var race: RaceManager
var track: TrackManager

var _time_label: Label
var _cp_label: Label
var _pos_label: Label
var _coin_label: Label
var _mode_label: Label
var _count_label: Label
var _banner_label: Label
var _standings_box: VBoxContainer
var _standings_panel: Control
var _progress: ProgressStrip
var _gauge: SpeedGauge
var _pause_btn: Button
var _banner_tween: Tween
var _count_tween: Tween
var _standings: Array = []


func setup(p_moto: Motorcycle, p_race: RaceManager, p_track: TrackManager, mobile: bool, mode_text: String) -> void:
	moto = p_moto
	race = p_race
	track = p_track
	layer = 30
	var root := Control.new()
	UITheme.full_rect(root)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# Cronómetro, checkpoint y monedas.
	var left := UITheme.panel(Color(0.05, 0.05, 0.06, 0.72))
	left.position = Vector2(18, 14)
	left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(left)
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 0)
	left.add_child(lv)
	_time_label = UITheme.title("00:00.00", 52, UITheme.TEXT)
	lv.add_child(_time_label)
	_cp_label = UITheme.label("", 18, UITheme.TEXT_DIM)
	lv.add_child(_cp_label)
	_pos_label = UITheme.title("", 34, UITheme.ACCENT)   # puesto (solo carreras online)
	_pos_label.visible = false
	lv.add_child(_pos_label)
	var coin_row := HBoxContainer.new()
	coin_row.add_theme_constant_override("separation", 8)
	var icon := CoinIcon.new()
	icon.custom_minimum_size = Vector2(26, 26)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	coin_row.add_child(icon)
	_coin_label = UITheme.title("0", 28, UITheme.GOLD)
	coin_row.add_child(_coin_label)
	lv.add_child(coin_row)

	_progress = ProgressStrip.new()
	_progress.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_progress.custom_minimum_size = Vector2(440, 34)
	_progress.size = Vector2(440, 34)
	_progress.position = Vector2(-220, 20)
	_progress.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_progress.set_checkpoints(track.checkpoints.size(), _checkpoint_fractions())
	root.add_child(_progress)

	# Velocímetro de arco (arriba a la derecha).
	_gauge = SpeedGauge.new()
	_gauge.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_gauge.size = Vector2(250, 138)
	_gauge.position = Vector2(-270, 8)
	_gauge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_gauge)
	_mode_label = UITheme.title(mode_text, 20, UITheme.ACCENT, HORIZONTAL_ALIGNMENT_RIGHT)
	_mode_label.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_mode_label.size = Vector2(250, 26)
	_mode_label.position = Vector2(-270, 140)
	_mode_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_mode_label)

	_standings_panel = UITheme.panel(Color(0.05, 0.05, 0.06, 0.66))
	_standings_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_standings_panel.position = Vector2(-270, 172)
	_standings_panel.custom_minimum_size = Vector2(250, 0)
	_standings_panel.visible = false
	_standings_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_standings_panel)
	_standings_box = VBoxContainer.new()
	_standings_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_standings_panel.add_child(_standings_box)

	_count_label = UITheme.hud_label("", 200, UITheme.ACCENT)
	UITheme.full_rect(_count_label)
	_count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_count_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_count_label.add_theme_constant_override("outline_size", 18)
	_count_label.pivot_offset = Vector2(640, 360)
	root.add_child(_count_label)

	_banner_label = UITheme.hud_label("", 42)
	_banner_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_label.size = Vector2(900, 60)
	_banner_label.position = Vector2(-450, 90)
	_banner_label.modulate.a = 0.0
	root.add_child(_banner_label)

	# Botón de pausa táctil (en PC se usa ESC).
	_pause_btn = UITheme.button("II", func() -> void: pause_pressed.emit(), false, 30)
	_pause_btn.custom_minimum_size = Vector2(76, 76)
	_pause_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_pause_btn.position = Vector2(-100, 206)
	_pause_btn.size = Vector2(76, 76)
	_pause_btn.visible = mobile
	root.add_child(_pause_btn)

	race.countdown_tick.connect(_on_countdown_tick)
	race.checkpoint_passed.connect(_on_checkpoint)
	race.lap_completed.connect(func(_l: int, _t: float) -> void: _refresh_static())
	race.race_finished.connect(func(_r: RaceResult) -> void: show_banner("FINISH!", UITheme.GOOD, 2.5))
	race.state_changed.connect(func(_s: RaceManager.State) -> void: _refresh_static())
	moto.crashed.connect(func(_r: StringName) -> void: show_banner("CRASH!", UITheme.BAD, 1.4))
	_refresh_static()


func _checkpoint_fractions() -> Array[float]:
	var out: Array[float] = []
	for cp in track.checkpoints:
		out.append(track.progress_at(cp.position.x))
	return out


func _refresh_static() -> void:
	var prefix := "LAP %d/%d  ·  " % [race.lap, race.laps_total] if race.laps_total > 1 else ""
	if race.last_checkpoint < 0:
		_cp_label.text = prefix + "START"
	else:
		_cp_label.text = prefix + "CHECKPOINT %d/%d" % [race.last_checkpoint + 1, race.checkpoint_total]


func _process(_delta: float) -> void:
	if moto == null or race == null:
		return
	_time_label.text = RaceResult.format_time(race.elapsed)
	_coin_label.text = "%d" % race.coins_collected
	_gauge.kmh = absf(moto.chassis.linear_velocity.x) * KMH_PER_PX   # horizontal: caer no sube la velocidad
	_gauge.queue_redraw()
	_progress.local_progress = track.progress_at(moto.chassis.global_position.x)
	_progress.queue_redraw()


## Lista de { name, position, is_local } ordenada por puesto (online). Vacía = oculto.
func set_standings(entries: Array) -> void:
	_standings = entries
	for c in _standings_box.get_children():
		c.queue_free()
	_standings_panel.visible = not entries.is_empty()
	_pos_label.visible = not entries.is_empty()
	for e: Dictionary in entries:
		if e.get("is_local", false):
			_pos_label.text = "POSITION %d/%d" % [e.position, entries.size()]
	for e: Dictionary in entries.slice(0, 4):
		var col := UITheme.ACCENT if e.get("is_local", false) else UITheme.TEXT
		var l := UITheme.title("%d°  %s" % [e.position, e.name], 22, col)
		_standings_box.add_child(l)


func set_remote_markers(fractions: Array) -> void:
	_progress.remote_progress = fractions


func show_banner(text: String, color: Color = UITheme.TEXT, duration: float = 1.8) -> void:
	_banner_label.text = text
	_banner_label.add_theme_color_override("font_color", color)
	if _banner_tween != null and _banner_tween.is_valid():
		_banner_tween.kill()
	_banner_label.modulate.a = 1.0
	_banner_tween = create_tween()
	_banner_tween.tween_interval(duration)
	_banner_tween.tween_property(_banner_label, "modulate:a", 0.0, 0.4)


func _on_checkpoint(index: int, time: float) -> void:
	_refresh_static()
	show_banner("CHECKPOINT %d/%d   %s" % [index + 1, race.checkpoint_total, RaceResult.format_time(time)], UITheme.CYAN)


func _on_countdown_tick(value: int) -> void:
	if _count_tween != null and _count_tween.is_valid():
		_count_tween.kill()
	_count_label.visible = true
	_count_label.modulate.a = 1.0
	_count_label.scale = Vector2.ONE * 1.6
	if value > 0:
		_count_label.text = str(value)
		_count_label.add_theme_color_override("font_color", UITheme.ACCENT)
	else:
		_count_label.text = "GO!"
		_count_label.add_theme_color_override("font_color", UITheme.GOOD)
	_count_tween = create_tween().set_parallel(true)
	_count_tween.tween_property(_count_label, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if value == 0:
		_count_tween.tween_property(_count_label, "modulate:a", 0.0, 0.6).set_delay(0.5)


## Velocímetro semicircular: arco que se llena de cian a naranja y cifra central.
class SpeedGauge extends Control:
	var kmh: float = 0.0
	const MAX_KMH := 170.0

	func _draw() -> void:
		var c := Vector2(size.x * 0.5, size.y - 12.0)
		var r := minf(size.x * 0.44, size.y - 22.0)
		var a0 := deg_to_rad(190.0)
		var a1 := deg_to_rad(350.0)
		draw_arc(c, r, a0, a1, 40, Color(0.05, 0.05, 0.06, 0.7), 20.0, false)
		draw_arc(c, r, a0, a1, 40, Color(UITheme.CYAN.r, UITheme.CYAN.g, UITheme.CYAN.b, 0.25), 2.0, false)
		var ratio := clampf(kmh / MAX_KMH, 0.0, 1.0)
		var steps := maxi(2, int(ratio * 36.0))
		if ratio > 0.01:
			var pts := PackedVector2Array()
			var cols := PackedColorArray()
			for i in steps + 1:
				var f := ratio * float(i) / steps
				pts.append(c + Vector2.from_angle(a0 + (a1 - a0) * f) * r)
				cols.append(Color.WHITE.lerp(UITheme.ACCENT, clampf((f - 0.3) / 0.5, 0.0, 1.0)))
			draw_polyline_colors(pts, cols, 14.0, false)
		var ticks := PackedVector2Array()
		for i in 9:
			var a := a0 + (a1 - a0) * i / 8.0
			ticks.append(c + Vector2.from_angle(a) * (r + 12.0))
			ticks.append(c + Vector2.from_angle(a) * (r + 19.0))
		draw_multiline(ticks, Color(1, 1, 1, 0.5), 2.0)
		var font := UITheme.heading_font()
		draw_string_outline(font, Vector2(0, c.y - 12.0), str(int(kmh)), HORIZONTAL_ALIGNMENT_CENTER, size.x, 52, 8, Color(0.03, 0.03, 0.04, 0.9))
		draw_string(font, Vector2(0, c.y - 12.0), str(int(kmh)), HORIZONTAL_ALIGNMENT_CENTER, size.x, 52, UITheme.TEXT)
		draw_string(font, Vector2(0, c.y + 8.0), "KM/H", HORIZONTAL_ALIGNMENT_CENTER, size.x, 16, UITheme.TEXT_DIM)


## Barra de progreso con marcas de checkpoint y el marcador del jugador.
class ProgressStrip extends Control:
	var local_progress: float = 0.0
	var remote_progress: Array = []
	var _cp_fractions: Array[float] = []

	func set_checkpoints(_count: int, fractions: Array[float]) -> void:
		_cp_fractions = fractions

	func _draw() -> void:
		var r := Rect2(0, size.y * 0.5 - 6.0, size.x, 12.0)
		draw_rect(r.grow(2.0), Color(0.05, 0.05, 0.06, 0.75))
		draw_rect(Rect2(r.position, Vector2(r.size.x * local_progress, r.size.y)), UITheme.ACCENT)
		draw_rect(Rect2(r.position, Vector2(r.size.x * local_progress, r.size.y * 0.4)), Color(1, 1, 1, 0.3))
		for f in _cp_fractions:
			draw_rect(Rect2(r.size.x * f - 2.0, r.position.y - 6.0, 4.0, r.size.y + 12.0), Color(1, 1, 1, 0.75))
		draw_rect(Rect2(r.size.x - 4.0, r.position.y - 9.0, 6.0, r.size.y + 18.0), UITheme.ACCENT)
		for f: float in remote_progress:
			draw_circle(Vector2(r.size.x * f, size.y * 0.5), 8.0, Color(0.75, 0.78, 0.85))
		draw_circle(Vector2(r.size.x * local_progress, size.y * 0.5), 12.0, Color.WHITE)
		draw_circle(Vector2(r.size.x * local_progress, size.y * 0.5), 8.0, UITheme.ACCENT_DARK)
