class_name Foreground
extends CanvasLayer
## Siluetas oscuras al borde de abajo de la pantalla (pasto, algas o rocas) que pasan más rápido que la pista
## y dan profundidad, como en los juegos de motos de tierra.

const STEP := 46.0
const PARALLAX := 1.35

var camera: Camera2D
var track: TrackData
var x_offset: float = 0.0

var _canvas: Control


func _ready() -> void:
	layer = 3
	_canvas = Control.new()
	UITheme.full_rect(_canvas)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.draw.connect(_on_draw)
	add_child(_canvas)


func _process(_delta: float) -> void:
	_canvas.queue_redraw()


func _h(i: int, salt: float) -> float:
	return fposmod(sin(float(i) * 12.9898 + salt * 78.233) * 43758.5453, 1.0)


func _on_draw() -> void:
	var size := _canvas.size
	var cam_x := (camera.global_position.x if camera != null else 0.0) + x_offset
	var col := track.sky_bottom.lerp(track.far_color, 0.5).darkened(0.88)
	col.a = 0.96
	var base := size.y + 6.0
	var shift := cam_x * PARALLAX
	var first := int(floorf(shift / STEP)) - 1
	var count := int(size.x / STEP) + 3
	var time := Time.get_ticks_msec() / 1000.0
	canvas_band(size, col)
	for k in count:
		var i := first + k
		var x := float(i) * STEP - shift + (_h(i, 1.0) - 0.5) * 24.0
		match track.biome:
			&"oceano":
				_kelp(x, base, i, time, col)
			&"cavernas", &"fabrica", &"volcan":
				_stalagmite(x, base, i, col)
			_:
				_grass(x, base, i, time, col)


func canvas_band(size: Vector2, col: Color) -> void:
	_canvas.draw_rect(Rect2(0.0, size.y - 9.0, size.x, 16.0), col)


func _grass(x: float, base: float, i: int, time: float, col: Color) -> void:
	var h := 26.0 + _h(i, 2.0) * 46.0
	var sway := sin(time * 1.6 + float(i) * 0.7) * 5.0
	for b in 3:
		var bx := x + float(b) * 9.0 - 9.0
		var lean := (float(b) - 1.0) * 7.0 + sway * (0.6 + 0.4 * float(b))
		_canvas.draw_colored_polygon(PackedVector2Array([Vector2(bx - 5.0, base), Vector2(bx + 5.0, base), Vector2(bx + lean, base - h * (0.7 + 0.15 * float(b)))]), col)


func _kelp(x: float, base: float, i: int, time: float, col: Color) -> void:
	if i % 3 != 0:
		return
	var h := 70.0 + _h(i, 3.0) * 90.0
	var pts := PackedVector2Array()
	for j in 8:
		var u := float(j) / 7.0
		pts.append(Vector2(x + sin(time * 1.2 + u * 3.0 + float(i)) * 12.0 * u, base - h * u))
	_canvas.draw_polyline(pts, col, 9.0)


func _stalagmite(x: float, base: float, i: int, col: Color) -> void:
	if i % 2 != 0:
		return
	var h := 24.0 + _h(i, 4.0) * 60.0
	_canvas.draw_colored_polygon(PackedVector2Array([Vector2(x - 16.0, base), Vector2(x + 16.0, base), Vector2(x + (_h(i, 5.0) - 0.5) * 8.0, base - h)]), col)
