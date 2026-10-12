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
		if r1 < 0.7 and slope < 0.55 and not _in_pool(geo, x) and absf(x - TrackGeometry.SPAWN_X) > 220.0 and absf(x - geo.finish_x) > 260.0:
			var terrain := _terrain_id(track, x)
			var kind := _pick_biome(track.biome, terrain, r2)
			var cell_i := int(floorf(x / CELL))
			var cell: SceneryCell = _cells.get(cell_i)
			if cell == null:
				cell = SceneryCell.new()
				add_child(cell)
				_cells[cell_i] = cell
			cell.props.append({"k": kind, "p": Vector2(x, TrackProfile.height_at(pts, x) + 3.0), "s": 0.8 + r3 * 0.7, "v": r3})
		x += STEP * (0.75 + _h(x, 4.0) * 0.9)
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


## Qué objeto sale en cada bioma (con la superficie como respaldo).
static func _pick_biome(biome: StringName, terrain: StringName, r: float) -> String:
	match biome:
		&"valle":
			return "tree" if r < 0.2 else ("flowers" if r < 0.38 else ("fence" if r < 0.58 else ("shrub" if r < 0.78 else ("hay" if r < 0.9 else "rock"))))
		&"desierto":
			return "palm" if r < 0.2 else ("cactus" if r < 0.5 else ("shrub" if r < 0.7 else ("rock" if r < 0.88 else "sign")))
		&"nieve", &"navidad":
			return "pine" if r < 0.4 else ("snowman" if r < 0.5 else ("rock" if r < 0.7 else ("fence" if r < 0.85 else "sign")))
		&"noche", &"halloween":
			return "deadtree" if r < 0.35 else ("pumpkin" if r < 0.55 else ("rock" if r < 0.75 else ("fence" if r < 0.9 else "sign")))
		&"selva":
			return "palm" if r < 0.3 else ("tree" if r < 0.55 else ("flowers" if r < 0.72 else ("shrub" if r < 0.88 else "rock")))
		&"cavernas":
			return "crystalp" if r < 0.5 else ("rock" if r < 0.8 else "lamp")
		&"cielo":
			return "tree" if r < 0.3 else ("flowers" if r < 0.55 else ("fence" if r < 0.75 else ("shrub" if r < 0.9 else "rock")))
		&"piramide":
			return "palm" if r < 0.2 else ("obelisk" if r < 0.4 else ("cactus" if r < 0.6 else ("rock" if r < 0.85 else "sign")))
		&"fabrica":
			return "barrel" if r < 0.35 else ("lamp" if r < 0.6 else ("tires" if r < 0.8 else "cone"))
		&"oceano":
			return "coral" if r < 0.4 else ("kelp" if r < 0.75 else "rock")
		&"volcan":
			return "lavarock" if r < 0.4 else ("deadtree" if r < 0.62 else ("rock" if r < 0.85 else "sign"))
		&"otono":
			return "autumntree" if r < 0.34 else ("log" if r < 0.5 else ("pumpkin" if r < 0.58 else ("fence" if r < 0.74 else ("shrub" if r < 0.9 else "hay"))))
		&"sakura":
			return "cherry" if r < 0.34 else ("lantern" if r < 0.5 else ("bamboo" if r < 0.7 else ("flowers" if r < 0.86 else "rock")))
		&"sabana":
			return "acacia" if r < 0.2 else ("termite" if r < 0.4 else ("hay" if r < 0.6 else ("shrub" if r < 0.82 else "rock")))
		&"luna":
			return "rock" if r < 0.5 else ("antenna" if r < 0.7 else "flag")
		&"ciudad":
			return "lamp" if r < 0.4 else ("barrel" if r < 0.65 else ("tires" if r < 0.8 else "sign"))
		&"playa":
			return "palm" if r < 0.35 else ("umbrella" if r < 0.55 else ("shrub" if r < 0.75 else ("rock" if r < 0.9 else "sign")))
		&"estadio":
			return "cone" if r < 0.4 else ("tires" if r < 0.7 else ("hay" if r < 0.85 else "sign"))
		_:
			return _pick(terrain, r)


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

				"tree": _tree(cx, pr.v)
				"flowers": _flowers(cx, pr.v)
				"fence": _fence(cx)
				"palm": _palm(cx, pr.v)
				"pine": _pine(cx, pr.v)
				"snowman": _snowman(cx)
				"deadtree": _deadtree(cx, pr.v)
				"pumpkin": _pumpkin(cx)
				"antenna": _antenna(cx)
				"flag": _flag(cx)
				"lamp": _lamp(cx)
				"barrel": _barrel(cx, pr.v)
				"umbrella": _umbrella(cx, pr.v)
				"cone": _cone(cx)
				"crystalp": _crystalp(cx, pr.v)
				"coral": _coral(cx, pr.v)
				"kelp": _kelp(cx, pr.v)
				"obelisk": _obelisk(cx)
				"lavarock": _lavarock(cx, pr.v)
				"autumntree": _autumntree(cx, pr.v)
				"log": _log(cx)
				"cherry": _cherry(cx, pr.v)
				"lantern": _lantern(cx)
				"bamboo": _bamboo(cx, pr.v)
				"acacia": _acacia(cx, pr.v)
				"termite": _termite(cx)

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

	func _tree(cx: Transform2D, v: float) -> void:
		BikeArt._capsule(self, cx, Vector2(0, 0), Vector2(0, -52), 14.0, Color(0.42, 0.27, 0.15))
		var g := Color(0.28, 0.58, 0.25).lerp(Color(0.5, 0.65, 0.2), v)
		BikeArt._blob(self, cx, [Vector2(-44, -48), Vector2(-34, -82), Vector2(-8, -100), Vector2(22, -96), Vector2(46, -70), Vector2(40, -44), Vector2(0, -38)], g.darkened(0.15), 0.25, 0.25, false)
		BikeArt._blob(self, cx, [Vector2(-30, -52), Vector2(-20, -82), Vector2(4, -94), Vector2(28, -78), Vector2(30, -52)], g, 0.35, 0.2, true)

	func _flowers(cx: Transform2D, v: float) -> void:
		var stems := Color(0.3, 0.55, 0.25)
		for i in 6:
			var bx := -22.0 + float(i) * 9.0
			var h := 16.0 + fposmod(v * 17.0 + float(i) * 7.0, 14.0)
			draw_line(cx * Vector2(bx, 0), cx * Vector2(bx + float(i % 3 - 1) * 2.0, -h), stems, 2.4 * cx.get_scale().x)
			var col := Color.from_hsv(fposmod(v + float(i) * 0.17, 1.0), 0.55, 1.0)
			draw_circle(cx * Vector2(bx, -h), 4.5 * cx.get_scale().x, col)
			draw_circle(cx * Vector2(bx, -h), 1.8 * cx.get_scale().x, Color(1.0, 0.9, 0.3))

	func _fence(cx: Transform2D) -> void:
		var wood := Color(0.58, 0.4, 0.22)
		for i in 4:
			BikeArt._capsule(self, cx, Vector2(-45.0 + float(i) * 30.0, 0), Vector2(-45.0 + float(i) * 30.0, -38), 8.0, wood)
		BikeArt._capsule(self, cx, Vector2(-48, -14), Vector2(48, -14), 6.0, wood.lightened(0.1))
		BikeArt._capsule(self, cx, Vector2(-48, -28), Vector2(48, -28), 6.0, wood.lightened(0.1))

	func _palm(cx: Transform2D, v: float) -> void:
		var trunk := PackedVector2Array([cx * Vector2(-6, 0), cx * Vector2(6, 0), cx * Vector2(10 + v * 8.0, -86), cx * Vector2(-2 + v * 8.0, -88)])
		draw_colored_polygon(trunk, Color(0.55, 0.4, 0.22))
		draw_polyline(trunk + PackedVector2Array([trunk[0]]), Color(0.1, 0.06, 0.03), 2.0)
		var top := cx * Vector2(4 + v * 8.0, -88)
		for i in 6:
			var a := -PI + float(i) * PI / 5.0
			var tip := top + Vector2(cos(a), sin(a) * 0.45 - 0.2) * 62.0 * cx.get_scale().x
			draw_line(top, tip, Color(0.08, 0.22, 0.08), 7.0 * cx.get_scale().x)
			draw_line(top, tip, Color(0.22, 0.55, 0.22), 4.0 * cx.get_scale().x)

	func _pine(cx: Transform2D, v: float) -> void:
		BikeArt._capsule(self, cx, Vector2(0, 0), Vector2(0, -26), 12.0, Color(0.38, 0.25, 0.15))
		for i in 4:
			var y := -24.0 - float(i) * 30.0
			var w := 46.0 - float(i) * 9.0
			var tri := PackedVector2Array([cx * Vector2(-w, y), cx * Vector2(w, y), cx * Vector2(0, y - 46.0)])
			draw_colored_polygon(tri, Color(0.14, 0.38, 0.28))
			draw_polyline(tri + PackedVector2Array([tri[0]]), Color(0.04, 0.12, 0.1), 2.0)
			var cap := PackedVector2Array([cx * Vector2(-w * 0.62, y - 16.0), cx * Vector2(w * 0.62, y - 16.0), cx * Vector2(0, y - 46.0)])
			draw_colored_polygon(cap, Color(0.95, 0.98, 1.0))

	func _snowman(cx: Transform2D) -> void:
		for part in [[Vector2(0, -20), 22.0], [Vector2(0, -52), 16.0], [Vector2(0, -76), 11.0]]:
			draw_circle(cx * part[0], part[1] * cx.get_scale().x + 2.0, Color(0.15, 0.2, 0.3))
			draw_circle(cx * part[0], part[1] * cx.get_scale().x, Color(0.97, 0.99, 1.0))
		draw_circle(cx * Vector2(-4, -79), 1.8, Color(0.1, 0.1, 0.1))
		draw_circle(cx * Vector2(4, -79), 1.8, Color(0.1, 0.1, 0.1))
		draw_colored_polygon(PackedVector2Array([cx * Vector2(0, -76), cx * Vector2(16, -74), cx * Vector2(0, -72)]), Color(1.0, 0.5, 0.1))

	func _deadtree(cx: Transform2D, v: float) -> void:
		var wood := Color(0.16, 0.12, 0.16)
		BikeArt._capsule(self, cx, Vector2(0, 0), Vector2(2, -70), 13.0, wood)
		BikeArt._capsule(self, cx, Vector2(1, -38), Vector2(-30, -66), 8.0, wood)
		BikeArt._capsule(self, cx, Vector2(-30, -66), Vector2(-38, -88), 5.0, wood)
		BikeArt._capsule(self, cx, Vector2(2, -52), Vector2(30, -78 - v * 10.0), 8.0, wood)
		BikeArt._capsule(self, cx, Vector2(30, -78), Vector2(42, -96), 5.0, wood)

	func _pumpkin(cx: Transform2D) -> void:
		for dx in [-14.0, 0.0, 14.0]:
			draw_circle(cx * Vector2(dx, -18), 20.0 * cx.get_scale().x, Color(0.92, 0.42, 0.08))
		draw_circle(cx * Vector2(0, -18), 12.0, Color(1.0, 1.0, 1.0, 0.0))
		draw_rect(Rect2(cx * Vector2(-3, -42), Vector2(6, 10) * cx.get_scale().x), Color(0.2, 0.35, 0.1))
		var eye := Color(1.0, 0.85, 0.3)
		draw_colored_polygon(PackedVector2Array([cx * Vector2(-12, -26), cx * Vector2(-4, -26), cx * Vector2(-8, -18)]), eye)
		draw_colored_polygon(PackedVector2Array([cx * Vector2(4, -26), cx * Vector2(12, -26), cx * Vector2(8, -18)]), eye)

	func _antenna(cx: Transform2D) -> void:
		BikeArt._capsule(self, cx, Vector2(0, 0), Vector2(0, -78), 6.0, Color(0.7, 0.72, 0.8))
		draw_arc(cx * Vector2(0, -80), 22.0 * cx.get_scale().x, PI * 1.1, PI * 1.9, 14, Color(0.85, 0.87, 0.95), 4.0)
		draw_circle(cx * Vector2(0, -82), 4.0, Color(1.0, 0.3, 0.3))

	func _flag(cx: Transform2D) -> void:
		BikeArt._capsule(self, cx, Vector2(0, 0), Vector2(0, -80), 5.0, Color(0.85, 0.85, 0.9))
		draw_colored_polygon(PackedVector2Array([cx * Vector2(2, -78), cx * Vector2(40, -68), cx * Vector2(2, -56)]), Color(0.3, 0.5, 1.0))

	func _lamp(cx: Transform2D) -> void:
		BikeArt._capsule(self, cx, Vector2(0, 0), Vector2(0, -96), 7.0, Color(0.25, 0.27, 0.35))
		BikeArt._capsule(self, cx, Vector2(0, -96), Vector2(22, -100), 5.0, Color(0.25, 0.27, 0.35))
		for i in 3:
			draw_circle(cx * Vector2(24, -96), (34.0 - float(i) * 10.0) * cx.get_scale().x, Color(1.0, 0.85, 0.5, 0.06 + float(i) * 0.05))
		draw_circle(cx * Vector2(24, -96), 5.0, Color(1.0, 0.95, 0.75))

	func _barrel(cx: Transform2D, v: float) -> void:
		var col := Color(0.8, 0.25, 0.2) if v < 0.5 else Color(0.2, 0.45, 0.8)
		BikeArt._capsule(self, cx, Vector2(0, -2), Vector2(0, -34), 30.0, col)
		draw_line(cx * Vector2(-14, -12), cx * Vector2(14, -12), col.darkened(0.4), 3.0)
		draw_line(cx * Vector2(-14, -26), cx * Vector2(14, -26), col.darkened(0.4), 3.0)

	func _umbrella(cx: Transform2D, v: float) -> void:
		BikeArt._capsule(self, cx, Vector2(0, 0), Vector2(0, -74), 5.0, Color(0.9, 0.9, 0.9))
		var col := Color(1.0, 0.35, 0.3) if v < 0.5 else Color(0.2, 0.75, 0.85)
		draw_colored_polygon(PackedVector2Array([cx * Vector2(-48, -70), cx * Vector2(0, -102), cx * Vector2(48, -70)]), col)
		draw_colored_polygon(PackedVector2Array([cx * Vector2(-16, -70), cx * Vector2(0, -102), cx * Vector2(16, -70)]), Color(1, 1, 1, 0.85))

	func _cone(cx: Transform2D) -> void:
		draw_colored_polygon(PackedVector2Array([cx * Vector2(-16, 0), cx * Vector2(16, 0), cx * Vector2(5, -46), cx * Vector2(-5, -46)]), Color(1.0, 0.45, 0.1))
		draw_colored_polygon(PackedVector2Array([cx * Vector2(-10, -22), cx * Vector2(10, -22), cx * Vector2(7, -32), cx * Vector2(-7, -32)]), Color(1, 1, 1))

	func _crystalp(cx: Transform2D, v: float) -> void:
		var col := Color(0.75, 0.5, 1.0) if v < 0.5 else Color(0.45, 0.85, 1.0)
		draw_circle(cx * Vector2(0, -26), 46.0 * cx.get_scale().x, Color(col.r, col.g, col.b, 0.12))
		for k in 3:
			var x := (float(k) - 1.0) * 14.0
			var h := 46.0 + float(k % 2) * 20.0 + v * 14.0
			var tip := cx * Vector2(x + (float(k) - 1.0) * 4.0, -h)
			var l := cx * Vector2(x - 8.0, 0.0)
			var r := cx * Vector2(x + 8.0, 0.0)
			var m := cx * Vector2(x, -h * 0.72)
			draw_colored_polygon(PackedVector2Array([l, cx * Vector2(x - 8.0, -h * 0.72), tip, m]), col.lightened(0.3))
			draw_colored_polygon(PackedVector2Array([r, cx * Vector2(x + 8.0, -h * 0.72), tip, m]), col.darkened(0.2))
			draw_polyline(PackedVector2Array([l, cx * Vector2(x - 8.0, -h * 0.72), tip, cx * Vector2(x + 8.0, -h * 0.72), r]), Color(0.05, 0.03, 0.1), 2.0)

	func _coral(cx: Transform2D, v: float) -> void:
		var col := Color(1.0, 0.45, 0.4).lerp(Color(0.85, 0.4, 0.9), v)
		for k in 4:
			var x := (float(k) - 1.5) * 12.0
			var h := 30.0 + float((k * 7) % 5) * 7.0
			BikeArt._capsule(self, cx, Vector2(x, 0), Vector2(x + float(k % 2) * 6.0 - 3.0, -h), 9.0, col)
			BikeArt._capsule(self, cx, Vector2(x + float(k % 2) * 6.0 - 3.0, -h * 0.6), Vector2(x + 12.0, -h * 0.9), 6.0, col.lightened(0.15))

	func _kelp(cx: Transform2D, v: float) -> void:
		var green := Color(0.2, 0.55, 0.3)
		for k in 3:
			var pts := PackedVector2Array()
			for j in 9:
				var y := -float(j) * 14.0
				pts.append(cx * Vector2((float(k) - 1.0) * 12.0 + sin(float(j) * 0.9 + v * 6.0 + float(k)) * 7.0, y))
			draw_polyline(pts, green.darkened(0.3), 7.0 * cx.get_scale().x)
			draw_polyline(pts, green.lightened(0.1), 4.0 * cx.get_scale().x)

	func _obelisk(cx: Transform2D) -> void:
		var stone := Color(0.78, 0.62, 0.38)
		draw_colored_polygon(PackedVector2Array([cx * Vector2(-14, 0), cx * Vector2(14, 0), cx * Vector2(9, -96), cx * Vector2(0, -112), cx * Vector2(-9, -96)]), stone)
		draw_polyline(PackedVector2Array([cx * Vector2(-14, 0), cx * Vector2(-9, -96), cx * Vector2(0, -112), cx * Vector2(9, -96), cx * Vector2(14, 0)]), Color(0.15, 0.1, 0.05), 3.0)
		for k in 4:
			draw_line(cx * Vector2(-4, -24 - float(k) * 18.0), cx * Vector2(4, -24 - float(k) * 18.0), Color(0.3, 0.2, 0.1), 2.0)

	func _lavarock(cx: Transform2D, v: float) -> void:
		var col := Color(0.16, 0.13, 0.14)
		BikeArt._blob(self, cx, [Vector2(-34, 0), Vector2(-26, -34), Vector2(-6, -52), Vector2(16, -40), Vector2(34, -20), Vector2(30, 0)], col, 0.3, 0.2, false)
		var glow := 0.6 + 0.4 * sin(Time.get_ticks_msec() / 400.0 + v * 9.0)
		draw_polyline(PackedVector2Array([cx * Vector2(-14, -4), cx * Vector2(-6, -24), cx * Vector2(8, -30), cx * Vector2(14, -14)]), Color(1.0, 0.45, 0.1, glow), 3.0 * cx.get_scale().x)
		draw_circle(cx * Vector2(0, -26), 20.0 * cx.get_scale().x, Color(1.0, 0.4, 0.05, 0.1 * glow))

	func _autumntree(cx: Transform2D, v: float) -> void:
		BikeArt._capsule(self, cx, Vector2(0, 0), Vector2(0, -50), 14.0, Color(0.32, 0.2, 0.12))
		var c := Color(0.85, 0.35, 0.1).lerp(Color(0.95, 0.65, 0.15), v)
		BikeArt._blob(self, cx, [Vector2(-48, -44), Vector2(-38, -84), Vector2(-8, -104), Vector2(24, -98), Vector2(50, -70), Vector2(42, -42), Vector2(0, -36)], c.darkened(0.2), 0.25, 0.25, false)
		BikeArt._blob(self, cx, [Vector2(-32, -50), Vector2(-22, -84), Vector2(4, -96), Vector2(30, -80), Vector2(32, -52)], c, 0.35, 0.2, true)

	func _log(cx: Transform2D) -> void:
		BikeArt._capsule(self, cx, Vector2(-30, -10), Vector2(30, -10), 22.0, Color(0.4, 0.26, 0.15))
		draw_circle(cx * Vector2(30, -10), 10.0 * cx.get_scale().x, Color(0.72, 0.55, 0.32))
		draw_arc(cx * Vector2(30, -10), 6.0 * cx.get_scale().x, 0.0, TAU, 12, Color(0.4, 0.26, 0.15), 1.5)

	func _cherry(cx: Transform2D, v: float) -> void:
		BikeArt._capsule(self, cx, Vector2(0, 0), Vector2(-6, -46), 12.0, Color(0.34, 0.22, 0.2))
		BikeArt._capsule(self, cx, Vector2(-6, -40), Vector2(24, -64), 8.0, Color(0.34, 0.22, 0.2))
		var c := Color(1.0, 0.72, 0.82).lerp(Color(1.0, 0.85, 0.9), v)
		BikeArt._blob(self, cx, [Vector2(-52, -50), Vector2(-42, -88), Vector2(-10, -106), Vector2(26, -100), Vector2(54, -72), Vector2(46, -44), Vector2(0, -38)], c.darkened(0.12), 0.25, 0.25, false)
		BikeArt._blob(self, cx, [Vector2(-34, -54), Vector2(-24, -86), Vector2(4, -98), Vector2(32, -82), Vector2(34, -54)], c, 0.35, 0.2, true)

	func _lantern(cx: Transform2D) -> void:
		var st := Color(0.55, 0.55, 0.52)
		BikeArt._capsule(self, cx, Vector2(0, 0), Vector2(0, -34), 10.0, st)
		BikeArt._blob(self, cx, [Vector2(-16, -34), Vector2(16, -34), Vector2(14, -56), Vector2(-14, -56)], st.darkened(0.1), 0.3, 0.2, false)
		draw_circle(cx * Vector2(0, -45), 5.0 * cx.get_scale().x, Color(1.0, 0.85, 0.4))
		BikeArt._blob(self, cx, [Vector2(-22, -56), Vector2(22, -56), Vector2(0, -72)], st, 0.3, 0.2, true)

	func _bamboo(cx: Transform2D, v: float) -> void:
		var g := Color(0.35, 0.65, 0.3)
		for k in 3:
			var x := (float(k) - 1.0) * 14.0
			var h := 70.0 + 26.0 * fposmod(v * 7.0 + float(k) * 0.37, 1.0)
			BikeArt._capsule(self, cx, Vector2(x, 0), Vector2(x + float(k - 1) * 4.0, -h), 8.0, g)
			for j in 3:
				var y := -h * (0.3 + 0.25 * float(j))
				draw_line(cx * Vector2(x - 5.0, y), cx * Vector2(x + 5.0, y), g.darkened(0.35), 2.0 * cx.get_scale().x)

	func _acacia(cx: Transform2D, v: float) -> void:
		BikeArt._capsule(self, cx, Vector2(0, 0), Vector2(4, -62), 10.0, Color(0.35, 0.24, 0.14))
		BikeArt._capsule(self, cx, Vector2(4, -50), Vector2(-26, -76), 7.0, Color(0.35, 0.24, 0.14))
		BikeArt._capsule(self, cx, Vector2(4, -52), Vector2(34, -78), 7.0, Color(0.35, 0.24, 0.14))
		var g := Color(0.42, 0.55, 0.2).lerp(Color(0.55, 0.6, 0.22), v)
		BikeArt._blob(self, cx, [Vector2(-64, -76), Vector2(-44, -96), Vector2(0, -102), Vector2(48, -98), Vector2(70, -78), Vector2(36, -72), Vector2(-30, -70)], g.darkened(0.15), 0.25, 0.25, false)
		BikeArt._blob(self, cx, [Vector2(-46, -80), Vector2(-20, -94), Vector2(24, -94), Vector2(50, -80)], g, 0.35, 0.2, true)

	func _termite(cx: Transform2D) -> void:
		var c := Color(0.62, 0.4, 0.24)
		BikeArt._blob(self, cx, [Vector2(-30, 0), Vector2(-24, -34), Vector2(-8, -64), Vector2(8, -66), Vector2(24, -34), Vector2(30, 0)], c, 0.3, 0.2, false)
		for k in 3:
			draw_line(cx * Vector2(-10 + k * 10, -14 - k * 10), cx * Vector2(-4 + k * 8, -40), c.darkened(0.35), 2.0 * cx.get_scale().x)
