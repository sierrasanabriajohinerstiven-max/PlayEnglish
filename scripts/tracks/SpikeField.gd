class_name SpikeField
extends Node2D
## Cuchillas y pinchos en el fondo de un hueco profundo: si la moto no llega al otro lado, cae sobre ellos.
## Es solo dibujo; el momento en que matan lo decide TrackManager.is_on_spikes().

const STEP := 30.0
const MIN_DEPTH_FRACTION := 0.45   ## Desde esta fracción de la profundidad hacia abajo hay pinchos.

var _blades: Array[Dictionary] = []
var _rail: PackedVector2Array = PackedVector2Array()


static func _h(i: int, salt: float) -> float:
	return fposmod(sin(float(i) * 12.9898 + salt * 78.233) * 43758.5453, 1.0)


## `points`: perfil de la pista; `x0`..`x1` el hueco; `rim_y` el borde y `depth` la profundidad del hueco.
func build(points: PackedVector2Array, x0: float, x1: float, rim_y: float, depth: float) -> void:
	z_index = 5
	var limit := rim_y + depth * MIN_DEPTH_FRACTION
	var i := 0
	var x := x0
	while x <= x1:
		var y := TrackProfile.height_at(points, x)
		if y >= limit:
			var ahead := TrackProfile.height_at(points, x + 6.0)
			var behind := TrackProfile.height_at(points, x - 6.0)
			var normal := Vector2(behind - ahead, 12.0).normalized()   # perpendicular al suelo, hacia arriba
			var base := Vector2(x, y + 3.0)
			_rail.append(base)
			_blades.append({
				"base": base,
				"normal": normal,
				"h": 46.0 + _h(i, 1.0) * 26.0,
				"w": 13.0 + _h(i, 2.0) * 4.0,
				"lean": (_h(i, 3.0) - 0.5) * 0.35,
				"blood": _h(i, 4.0) > 0.62,
			})
		x += STEP
		i += 1
	queue_redraw()


func _draw() -> void:
	if _blades.is_empty():
		return
	var steel_l := Color(0.86, 0.89, 0.94)
	var steel_d := Color(0.46, 0.5, 0.58)
	var outline := Color(0.06, 0.06, 0.09)
	# Riel oscuro sobre el que van clavadas las cuchillas.
	draw_polyline(_rail, outline, 11.0, true)
	draw_polyline(_rail, Color(0.28, 0.3, 0.36), 6.0, true)
	for b: Dictionary in _blades:
		var base: Vector2 = b.base
		var n: Vector2 = b.normal
		var t := n.orthogonal()
		var hh: float = b.h
		var w: float = b.w
		var tip := base + n.rotated(float(b.lean)) * hh
		var left := base - t * w
		var right := base + t * w
		# Contorno, cara iluminada (izquierda) y cara en sombra (derecha) con un filo claro.
		draw_colored_polygon(PackedVector2Array([left - t * 1.6 - n * 1.5, tip + n * 2.2, right + t * 1.6 - n * 1.5]), outline)
		draw_colored_polygon(PackedVector2Array([left, tip, base + n * 1.0]), steel_l)
		draw_colored_polygon(PackedVector2Array([base + n * 1.0, tip, right]), steel_d)
		draw_line(base + n * 4.0 - t * 1.0, tip - n * 3.0, Color(1, 1, 1, 0.75), 1.4, true)
		if b.blood:
			var mid := base.lerp(tip, 0.55)
			draw_colored_polygon(PackedVector2Array([mid - t * w * 0.42, tip, mid + t * w * 0.42]), Color(0.55, 0.04, 0.06, 0.92))
