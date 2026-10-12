class_name TrackPreview
extends Control
## Perfil en miniatura de una pista, coloreado por tipo de terreno.

var _points: PackedVector2Array = PackedVector2Array()
var _colors: Array[Color] = []
var _cp_x: Array[float] = []
var _finish_x: float = 0.0

const TAIL_SHOWN := 700.0   ## Del tramo posterior a la meta solo se dibuja un trozo.


func _ready() -> void:
	custom_minimum_size = Vector2(560, 190)


func set_track(t: TrackData) -> void:
	var terrains := GameData.terrains()
	_points = TrackProfile.build(t, terrains)
	_colors.clear()
	for p in _points:
		var id: StringName = &"dirt"
		for z in t.zones:
			if p.x >= z.start_x:
				id = z.terrain_id
		var td: TerrainData = terrains.get(id)
		_colors.append(td.color_top if td != null else Color.WHITE)
	_cp_x.clear()
	var x := t.start_length + t.checkpoint_spacing
	while x < t.finish_x() - t.checkpoint_spacing * 0.4:
		_cp_x.append(x)
		x += t.checkpoint_spacing
	_finish_x = t.finish_x()
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.25))
	if _points.size() < 2:
		return
	var min_x := _points[0].x
	var max_x := minf(_points[_points.size() - 1].x, _finish_x + TAIL_SHOWN)
	var lo := INF
	var hi := -INF
	for p in _points:
		lo = minf(lo, p.y)
		hi = maxf(hi, p.y)
	var pad := 16.0
	var w := size.x - pad * 2.0
	var h := size.y - pad * 2.0
	var span_y := maxf(hi - lo, 1.0)
	var scale_y := minf(h / span_y, w / (max_x - min_x) * 3.0)
	var base_y := pad + h * 0.5 + (hi + lo) * 0.5 * scale_y
	var sx := w / (max_x - min_x)
	var screen := PackedVector2Array()
	for p in _points:
		if p.x > max_x:
			break
		screen.append(Vector2(pad + (p.x - min_x) * sx, base_y - p.y * scale_y))
	for i in range(screen.size() - 1):
		draw_line(screen[i], screen[i + 1], _colors[i], 4.0, true)
	for cx in _cp_x:
		var px := pad + (cx - min_x) * sx
		draw_line(Vector2(px, pad), Vector2(px, size.y - pad), Color(1, 1, 1, 0.25), 2.0)
	var fx := pad + (_finish_x - min_x) * sx
	draw_line(Vector2(fx, pad), Vector2(fx, size.y - pad), Color.WHITE, 3.0)
