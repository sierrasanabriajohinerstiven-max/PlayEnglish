class_name TerrainChunk
extends StaticBody2D
## Trozo de terreno con una sola superficie: colisión (segmentos) y dibujo.
## El tipo de superficie queda en el metadato `terrain_id`, que las ruedas leen
## al tocar el suelo para adaptar el agarre.
##
## Aspecto: relleno con degradado de profundidad, estratos, costra superior con
## brillo y detalles deterministas (terrones, piedras, ondulaciones, charcos de
## barro) en un solo CanvasItem por trozo.

const FILL_DEPTH := 900.0
const CELL_WIDTH := 400.0
const LIGHT_DIR := Vector2(0.55, -0.83)   ## Dirección hacia el sol (arriba a la derecha).

static var _grain: NoiseTexture2D = null


## Textura de grano de tierra, sin costuras y compartida por todos los trozos.
static func grain_texture() -> NoiseTexture2D:
	if _grain == null:
		var n := FastNoiseLite.new()
		n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		n.frequency = 0.035
		n.fractal_octaves = 3
		var ramp := Gradient.new()
		ramp.set_color(0, Color(0.72, 0.72, 0.72))
		ramp.set_color(1, Color(1.0, 1.0, 1.0))
		_grain = NoiseTexture2D.new()
		_grain.noise = n
		_grain.color_ramp = ramp
		_grain.seamless = true
		_grain.width = 256
		_grain.height = 256
	return _grain


## `bottom_y`: base común del relleno para que el degradado no tenga costuras entre trozos.
func build(points: PackedVector2Array, terrain: TerrainData, with_visual: bool = true, bottom_y: float = INF) -> void:
	set_meta(&"terrain_id", terrain.id)
	collision_layer = PhysLayers.TERRAIN
	collision_mask = 0
	var mat := PhysicsMaterial.new()
	mat.friction = 1.0
	mat.bounce = terrain.bounce
	physics_material_override = mat

	var segs := PackedVector2Array()
	for i in range(points.size() - 1):
		segs.append(points[i])
		segs.append(points[i + 1])
	var shape := ConcavePolygonShape2D.new()
	shape.segments = segs
	var cs := CollisionShape2D.new()
	cs.shape = shape
	add_child(cs)

	if with_visual:
		_build_visual(points, terrain, bottom_y)


func _build_visual(points: PackedVector2Array, terrain: TerrainData, bottom_y: float) -> void:
	var low := points[0].y
	for p in points:
		low = maxf(low, p.y)
	var bottom := bottom_y if is_finite(bottom_y) else low + FILL_DEPTH
	var poly := PackedVector2Array(points)
	var cols := PackedColorArray()
	var top_col := terrain.color_fill.lightened(0.10)
	var deep_col := terrain.color_fill.darkened(0.55)
	for p in points:
		cols.append(top_col)
	poly.append(Vector2(points[points.size() - 1].x, bottom))
	poly.append(Vector2(points[0].x, bottom))
	cols.append(deep_col)
	cols.append(deep_col)
	var fill := Polygon2D.new()
	fill.polygon = poly
	fill.vertex_colors = cols
	fill.color = terrain.color_fill
	fill.texture = grain_texture()
	fill.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	fill.uv = poly   # el UV en píxeles de mundo: el grano se repite cada 256 px
	add_child(fill)

	# Sombreado de profundidad (oclusión ambiental): oscuro bajo la superficie, se difumina hacia abajo.
	var ao_poly := PackedVector2Array(points)
	var ao_cols := PackedColorArray()
	for p in points:
		ao_cols.append(Color(0.1, 0.02, 0.0, 0.34))
	for i in range(points.size() - 1, -1, -1):
		ao_poly.append(points[i] + Vector2(0.0, 90.0))
		ao_cols.append(Color(0.1, 0.02, 0.0, 0.0))
	var ao := Polygon2D.new()
	ao.polygon = ao_poly
	ao.vertex_colors = ao_cols
	add_child(ao)

	# Estratos de distinta tonalidad bajo la superficie.
	for layer in [[44.0, 0.10, 20.0], [105.0, 0.22, 26.0], [190.0, 0.34, 34.0]]:
		var strata := Line2D.new()
		strata.points = _offset_points(points, layer[0])
		strata.width = layer[2]
		strata.default_color = terrain.color_fill.darkened(layer[1])
		strata.default_color.a = 0.75
		strata.begin_cap_mode = Line2D.LINE_CAP_BOX
		strata.end_cap_mode = Line2D.LINE_CAP_BOX
		add_child(strata)

	# Sombra bajo la costra, costra y brillo superior.
	var shade := Line2D.new()
	shade.points = _offset_points(points, 16.0)
	shade.width = 14.0
	shade.default_color = Color(0, 0, 0, 0.22)
	add_child(shade)
	var top := Line2D.new()
	top.points = points
	top.width = 15.0
	top.gradient = _lit_gradient(points, terrain.color_top, 0.42, 0.18)
	top.joint_mode = Line2D.LINE_JOINT_ROUND
	top.antialiased = true
	top.z_index = 1
	add_child(top)
	var hi := Line2D.new()
	hi.points = _offset_points(points, -4.0)
	hi.width = 4.0
	hi.gradient = _lit_gradient(points, terrain.color_top.lightened(0.35), 0.3, 0.1, 0.55)
	hi.z_index = 1
	add_child(hi)

	# Detalles en celdas de ~400 px: Godot descarta las que quedan fuera de pantalla.
	var cell_start := 0
	var cell_x := points[0].x
	for i in range(1, points.size()):
		if points[i].x - cell_x >= CELL_WIDTH or i == points.size() - 1:
			var decor := Decor.new()
			decor.z_index = 2
			add_child(decor)
			decor.generate(points.slice(cell_start, i + 1), terrain)
			cell_start = i
			cell_x = points[i].x


## Degradado a lo largo de la superficie: más claro donde mira al sol, más oscuro donde no.
func _lit_gradient(points: PackedVector2Array, base: Color, dark: float, light: float, alpha: float = 1.0) -> Gradient:
	var g := Gradient.new()
	var offsets := PackedFloat32Array()
	var colors := PackedColorArray()
	var n := points.size()
	for i in n:
		var a := points[maxi(i - 1, 0)]
		var b := points[mini(i + 1, n - 1)]
		var d := b - a
		var normal := Vector2(d.y, -d.x).normalized()
		var f := clampf(0.5 + 0.5 * normal.dot(LIGHT_DIR), 0.0, 1.0)
		var c := base.darkened(dark * (1.0 - f)).lightened(light * f)
		c.a = alpha
		offsets.append(float(i) / float(maxi(n - 1, 1)))
		colors.append(c)
	g.offsets = offsets
	g.colors = colors
	return g


## Estrato ondulado: el desplazamiento depende de la x del mundo, así encaja entre trozos vecinos.
func _wavy_points(points: PackedVector2Array, dy: float, amp: float, salt: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in points:
		var w := sin(p.x * 0.0085 + salt) * amp + sin(p.x * 0.023 + salt * 2.1) * amp * 0.45
		out.append(p + Vector2(0.0, dy + w))
	return out


func _offset_points(points: PackedVector2Array, dy: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in points:
		out.append(p + Vector2(0.0, dy))
	return out


## Detalles del suelo, generados de forma determinista a partir de la posición.
class Decor extends Node2D:
	var _ops: Array[Dictionary] = []

	static func _h(x: float, salt: float) -> float:
		return fposmod(sin(x * 12.9898 + salt * 78.233) * 43758.5453, 1.0)

	func generate(points: PackedVector2Array, t: TerrainData) -> void:
		var id := String(t.id)
		for i in range(points.size() - 1):
			var a := points[i]
			var b := points[i + 1]
			var seed_x := a.x
			var r1 := _h(seed_x, 1.0)
			var r2 := _h(seed_x, 2.0)
			var r3 := _h(seed_x, 3.0)
			var px := lerpf(a.x, b.x, r1)
			var py := lerpf(a.y, b.y, r1)
			match id:
				"dirt":
					if r2 < 0.55:   # terrones
						_ops.append({"k": "clod", "p": Vector2(px, py + 9.0 + r3 * 16.0), "s": 3.0 + r3 * 6.0, "c": t.color_fill.darkened(0.25 + r1 * 0.2)})
					if r3 < 0.22:   # guijarros claros
						_ops.append({"k": "pebble", "p": Vector2(px, py + 1.0 + r1 * 9.0), "s": 2.0 + r2 * 3.0, "c": t.color_top.lightened(0.3)})
					if r1 < 0.14:   # matas secas
						_ops.append({"k": "tuft", "p": Vector2(px, py + 2.0), "s": 8.0 + r2 * 10.0, "c": Color(0.78, 0.7, 0.35)})
				"mud":
					if r2 < 0.5:    # grumos húmedos oscuros
						_ops.append({"k": "clod", "p": Vector2(px, py + 3.0 + r3 * 14.0), "s": 4.0 + r3 * 8.0, "c": t.color_fill.darkened(0.3)})
					if r3 < 0.4:    # brillo de humedad
						_ops.append({"k": "gloss", "p": Vector2(px, py + 3.0 + r1 * 4.0), "s": 8.0 + r2 * 14.0, "c": Color(1, 1, 1, 0.35)})
				"sand":
					if r2 < 0.6:    # ondulaciones del viento
						_ops.append({"k": "ripple", "p": Vector2(px, py + 12.0 + r3 * 40.0), "s": 20.0 + r1 * 40.0, "c": t.color_top.lightened(0.18)})
					if r3 < 0.1:
						_ops.append({"k": "pebble", "p": Vector2(px, py + 2.0 + r1 * 6.0), "s": 2.0 + r2 * 2.0, "c": t.color_fill.darkened(0.2)})
				"rock":
					if r2 < 0.45:   # piedras
						_ops.append({"k": "stone", "p": Vector2(px, py + 1.0 + r3 * 6.0), "s": 6.0 + r3 * 16.0, "c": Color(0.5 + r1 * 0.2, 0.48 + r1 * 0.15, 0.5 + r1 * 0.15)})
				"ice":
					if r2 < 0.5:
						_ops.append({"k": "gloss", "p": Vector2(px, py + 4.0 + r3 * 20.0), "s": 14.0 + r1 * 30.0, "c": Color(1, 1, 1, 0.4)})
				_:
					pass
		if _ops.is_empty():
			set_process(false)
		queue_redraw()

	func _draw() -> void:
		# Solo líneas y rectángulos: Godot los agrupa en muy pocas llamadas de dibujo.
		for op in _ops:
			var p: Vector2 = op.p
			var s: float = op.s
			var c: Color = op.c
			match op.k:
				"clod":
					draw_line(p - Vector2(s, 0.0), p + Vector2(s, 0.0), c, s * 0.9)
				"pebble":
					draw_line(p - Vector2(s * 0.6, 0.0), p + Vector2(s * 0.6, 0.0), c.lightened(0.1), s * 1.4)
				"stone":
					draw_line(p - Vector2(s, 0.0), p + Vector2(s, 0.0), c, s * 1.1)
					draw_line(p + Vector2(-s * 0.8, -s * 0.5), p + Vector2(s * 0.5, -s * 0.5), c.lightened(0.3), 2.0)
				"tuft":
					for k in 3:
						var dx := (k - 1) * s * 0.25
						draw_line(p + Vector2(dx, 0), p + Vector2(dx * 1.8, -s * (0.6 + 0.15 * k)), c, 1.8)
				"blade":
					var lean: float = op.lean
					draw_line(p, p + Vector2(lean * s * 0.6, -s), c, 2.0)
					draw_line(p + Vector2(2.0, 0.0), p + Vector2(2.0 + lean * s * 0.9, -s * 0.7), c.darkened(0.15), 1.6)
				"gloss":
					draw_line(p, p + Vector2(s, -1.5), c, 3.0)
				"ripple":
					draw_line(p, p + Vector2(s, -3.0), c, 2.0)
