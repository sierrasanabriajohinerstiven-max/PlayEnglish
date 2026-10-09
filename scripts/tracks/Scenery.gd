class_name Scenery
extends Node2D
## Escenario decorativo a lo largo de la pista: cactus, arbustos, rocas, pilas
## de neumáticos, balas de paja, señales y juncos de barro, según la superficie.
## Colocación determinista (misma pista = mismo paisaje), agrupada en celdas de
## 800 px que Godot descarta fuera de pantalla. Va detrás del suelo y la moto.

const CELL := 800.0
const STEP := 130.0

var _cells: Dictionary = {}


func build(geo: TrackGeometry, track: TrackData) -> void:
	z_index = -1
	var pts := geo.points
	var x := pts[0].x + 400.0
	var end_x := geo.finish_x + 500.0
	while x < end_x:
		var r1 := _h(x, 1.0)
		var r2 := _h(x, 2.0)
		var r3 := _h(x, 3.0)
		var slope := absf(TrackProfile.slope_angle_at(pts, x, 30.0))
		if r1 < 0.5 and slope < 0.3 and not _in_pool(geo, x) and absf(x - TrackGeometry.SPAWN_X) > 220.0 and absf(x - geo.finish_x) > 260.0:
			var terrain := _terrain_id(track, x)
			var kind := _pick(terrain, r2)
			var cell_i := int(floorf(x / CELL))
			var cell: SceneryCell = _cells.get(cell_i)
			if cell == null:
				cell = SceneryCell.new()
				add_child(cell)
				_cells[cell_i] = cell
			cell.props.append({"k": kind, "p": Vector2(x, TrackProfile.height_at(pts, x) + 3.0), "s": 0.8 + r3 * 0.7, "v": r3})
		x += STEP * (0.9 + _h(x, 4.0) * 1.1)
	for c: SceneryCell in _cells.values():
		c.queue_redraw()


static func _h(x: float, salt: float) -> float:
	return fposmod(sin(x * 12.9898 + salt * 78.233) * 43758.5453, 1.0)


static func _in_pool(geo: TrackGeometry, x: float) -> bool:
	for pool in geo.pools:
		if x > pool.x0 - 60.0 and x < pool.x1 + 60.0:
			return true
	return false


static func _terrain_id(track: TrackData, x: float) -> StringName:
	var id: StringName = &"dirt"
	for z in track.zones:
		if x >= z.start_x:
			id = z.terrain_id
	return id


static func _pick(terrain: StringName, r: float) -> String:
	match terrain:
		&"sand":
			return "cactus" if r < 0.55 else ("rock" if r < 0.8 else "shrub")
		&"mud":
			return "reeds" if r < 0.6 else ("rock" if r < 0.8 else "tires")
		&"rock":
			return "boulder" if r < 0.65 else ("shrub" if r < 0.85 else "sign")
		_:
			if r < 0.2:
				return "cactus"
			elif r < 0.4:
				return "shrub"
			elif r < 0.55:
				return "rock"
			elif r < 0.72:
				return "tires"
			elif r < 0.86:
				return "hay"
			return "sign"


## Una celda de escenario: dibuja todos sus objetos en un único CanvasItem.
class SceneryCell extends Node2D:
	var props: Array[Dictionary] = []

	func _draw() -> void:
		for pr in props:
			var cx := Transform2D(0.0, Vector2(pr.s, pr.s), 0.0, pr.p)
			_shadow(cx)
			match pr.k:
				"cactus": _cactus(cx, pr.v)
				"shrub": _shrub(cx, pr.v)
				"rock": _rock(cx, pr.v, 1.0)
				"boulder": _rock(cx, pr.v, 1.8)
				"tires": _tires(cx)
				"hay": _hay(cx)
				"sign": _sign(cx, pr.v)
				"reeds": _reeds(cx, pr.v)

	func _shadow(cx: Transform2D) -> void:
		var pts := PackedVector2Array()
		for j in 16:
			var a := TAU * j / 16.0
			pts.append(cx * Vector2(cos(a) * 26.0 - 10.0, sin(a) * 5.0))
		draw_colored_polygon(pts, Color(0.1, 0.03, 0.0, 0.2))

	func _cactus(cx: Transform2D, v: float) -> void:
		var green := Color(0.28, 0.62, 0.34)
		BikeArt._capsule(self, cx, Vector2(0, 0), Vector2(0, -62), 20.0, green)
		BikeArt._capsule(self, cx, Vector2(0, -22), Vector2(-20, -26), 13.0, green)
		BikeArt._capsule(self, cx, Vector2(-20, -26), Vector2(-20, -46), 13.0, green)
		BikeArt._capsule(self, cx, Vector2(0, -34), Vector2(19, -38), 13.0, green)
		BikeArt._capsule(self, cx, Vector2(19, -38), Vector2(19, -54 - v * 8.0), 13.0, green)
		draw_line(cx * Vector2(-3, -6), cx * Vector2(-3, -56), green.lightened(0.35), 2.0 * cx.get_scale().x)

	func _shrub(cx: Transform2D, v: float) -> void:
		var col := Color(0.55, 0.6, 0.3).lerp(Color(0.72, 0.62, 0.3), v)
		BikeArt._blob(self, cx, [Vector2(-28, 0), Vector2(-22, -20), Vector2(-6, -30), Vector2(12, -26), Vector2(26, -14), Vector2(28, 0)], col.darkened(0.15), 0.25, 0.25, false)
		BikeArt._blob(self, cx, [Vector2(-16, 0), Vector2(-10, -22), Vector2(6, -30), Vector2(20, -18), Vector2(18, 0)], col, 0.35, 0.2, true)

	func _rock(cx: Transform2D, v: float, size: float) -> void:
		# Rocas de textura redondeada con luz y fisuras (sin polígonos angulosos).
		var col := Color(0.58, 0.54, 0.52).lerp(Color(0.72, 0.6, 0.5), v)
		col = Color(snappedf(col.r, 0.06), snappedf(col.g, 0.06), snappedf(col.b, 0.06))
		var k := cx.get_scale().x
		var w := 62.0 * size * k
		var h := w * 0.78
		draw_texture_rect(FXTextures.rock(int(v * 5.99), col), Rect2(cx.origin.x - w * 0.5, cx.origin.y - h * 0.88, w, h), false)
		if size > 1.4:   # peñasco: una segunda roca más pequeña a su lado
			var w2 := w * 0.55
			draw_texture_rect(FXTextures.rock((int(v * 5.99) + 3) % 6, col.darkened(0.08)), Rect2(cx.origin.x + w * 0.38, cx.origin.y - w2 * 0.78 * 0.88, w2, w2 * 0.78), false)

	func _tires(cx: Transform2D) -> void:
		for i in 3:
			var y := -9.0 - i * 18.0
			BikeArt._capsule(self, cx, Vector2(-15, y), Vector2(15, y), 24.0, Color(0.14, 0.14, 0.17))
			draw_line(cx * Vector2(-14, y - 3), cx * Vector2(10, y - 3), Color(1, 1, 1, 0.16), 2.0 * cx.get_scale().x)
		BikeArt._capsule(self, cx, Vector2(-12, -27), Vector2(12, -27), 5.0, Color(0.95, 0.95, 0.95))

	func _hay(cx: Transform2D) -> void:
		BikeArt._blob(self, cx, [Vector2(-34, 0), Vector2(-36, -22), Vector2(-14, -34), Vector2(16, -34), Vector2(36, -22), Vector2(34, 0)], Color(0.92, 0.78, 0.35), 0.3, 0.25, true)
		for i in 4:
			draw_line(cx * Vector2(-24 + i * 16, -4), cx * Vector2(-24 + i * 16, -28), Color(0.55, 0.38, 0.12, 0.7), 2.0 * cx.get_scale().x)

	func _sign(cx: Transform2D, v: float) -> void:
		BikeArt._capsule(self, cx, Vector2(0, 0), Vector2(0, -52), 7.0, Color(0.5, 0.33, 0.18))
		BikeArt._blob(self, cx, [Vector2(-26, -64), Vector2(0, -68), Vector2(28, -64), Vector2(28, -42), Vector2(0, -38), Vector2(-26, -42)], Color(1.0, 0.82, 0.2), 0.2, 0.25, false)
		var dir := 1.0 if v < 0.5 else -1.0
		draw_polyline(PackedVector2Array([cx * Vector2(-9 * dir, -62), cx * Vector2(9 * dir, -53), cx * Vector2(-9 * dir, -45)]), Color(0.15, 0.1, 0.05), 4.0 * cx.get_scale().x)

	func _reeds(cx: Transform2D, v: float) -> void:
		var green := Color(0.4, 0.5, 0.25)
		for i in 5:
			var bx := -14.0 + i * 7.0
			var top := Vector2(bx + (i - 2) * 4.0, -46.0 - fposmod(v * 9.0 + i * 5.0, 14.0))
			draw_polyline(PackedVector2Array([cx * Vector2(bx, 0), cx * Vector2(bx + (i - 2) * 1.5, -24), cx * top]), green.darkened(0.2), 2.6 * cx.get_scale().x)
			if i % 2 == 0:
				BikeArt._capsule(self, cx, top, top + Vector2(0, -12), 6.0, Color(0.42, 0.26, 0.14))
