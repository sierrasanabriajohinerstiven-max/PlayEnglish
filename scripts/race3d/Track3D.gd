class_name Track3D
extends Node3D
## Pista en 3D construida a partir del MISMO perfil de la pista 2D (TrackGeometry):
## la distancia recorrida en 2D (x) pasa a ser la distancia a lo largo de un camino
## con curvas, y la altura del 2D (y) es la altura del camino. Así cada mapa conserva
## sus saltos, rampas y cañones, pero ahora se recorre en un mundo 3D con curvas.
##
## Las posiciones se describen con (s, d): s = metros a lo largo del camino,
## d = metros a la derecha del centro del camino.

const SC := 0.02            ## metros por píxel del juego 2D.
const STEP := 1.0           ## metros entre muestras del camino.
const ROAD_HALF := 4.5      ## media anchura del camino (m).
const SIDE_WIDTH := 70.0    ## ancho del terreno a cada lado (m).
const SIDE_STEPS := 6

const GROUND_COLORS := {
	&"valle": Color(0.72, 0.42, 0.28), &"sabana": Color(0.74, 0.62, 0.32), &"volcan": Color(0.24, 0.17, 0.15), &"sakura": Color(0.5, 0.68, 0.4), &"otono": Color(0.66, 0.48, 0.24), &"desierto": Color(0.86, 0.72, 0.45),
	&"nieve": Color(0.86, 0.9, 0.97), &"noche": Color(0.16, 0.3, 0.2),
	&"halloween": Color(0.3, 0.25, 0.2), &"navidad": Color(0.86, 0.9, 0.97),
	&"playa": Color(0.93, 0.83, 0.58), &"selva": Color(0.18, 0.48, 0.2),
	&"cavernas": Color(0.3, 0.28, 0.36), &"cielo": Color(0.6, 0.82, 0.5),
	&"piramide": Color(0.84, 0.68, 0.4), &"ciudad": Color(0.3, 0.32, 0.36),
}

var track: TrackData
var geometry: TrackGeometry
var terrains: Dictionary = {}
var length: float = 0.0
var finish_s: float = 0.0
var checkpoint_s: PackedFloat32Array = PackedFloat32Array()

var _pos: PackedVector3Array = PackedVector3Array()   ## Centro del camino a la altura 0, cada STEP.
var _head: PackedFloat32Array = PackedFloat32Array()   ## Rumbo (rad) en cada muestra.
var _side_h: PackedFloat32Array = PackedFloat32Array() ## Altura del terreno de alrededor.
var _y0: float = 0.0
var _bridges: Array[Vector2] = []    ## x inicial y final (px) de cada puente de este nivel.
var _abysses: Array[Vector3] = []    ## x0, x1 (px) y altura (m) bajo la que se cae en un hueco mortal.


func build(p_track: TrackData, p_terrains: Dictionary) -> void:
	track = p_track
	terrains = p_terrains
	geometry = TrackGeometry.build(track, terrains)
	var pts := geometry.points
	_y0 = pts[0].y
	length = pts[pts.size() - 1].x * SC
	finish_s = geometry.finish_x * SC
	for x in geometry.checkpoint_xs:
		checkpoint_s.append(x * SC)
	_find_bridges_and_abysses()
	_build_path()
	_build_side_heights()
	_build_ground_mesh()
	_build_road_mesh()
	_build_posts()
	_build_trees()
	_build_clouds()
	_build_flags()
	_build_mountains()
	_build_gates()


# --- Consultas -------------------------------------------------------------

## Altura (m) del camino en s. Sobre un puente, la altura del tablero.
func height(s: float) -> float:
	var x := s / SC
	for b in _bridges:
		if x > b.x and x < b.y:
			var y1 := TrackProfile.height_at(geometry.points, b.x)
			var y2 := TrackProfile.height_at(geometry.points, b.y)
			return -(lerpf(y1, y2, (x - b.x) / (b.y - b.x)) - _y0) * SC
	return _h2d(x)


func _h2d(x: float) -> float:
	return -(TrackProfile.height_at(geometry.points, x) - _y0) * SC


## Mismas reglas que TrackManager: valles profundos = huecos mortales (salvo con puente).
func _find_bridges_and_abysses() -> void:
	var i := 0
	while i + 2 < track.bridges.size():
		if int(track.bridges[i + 2]) <= TrackData.active_level:
			_bridges.append(Vector2(track.bridges[i], track.bridges[i] + track.bridges[i + 1]))
		i += 3
	var x := track.start_length
	for seg in track.segments:
		if seg.kind == TrackSegment.Kind.VALLEY and seg.amount >= 500.0 and seg.min_level <= TrackData.active_level:
			var rim := TrackProfile.height_at(geometry.points, x - 5.0)
			_abysses.append(Vector3(x, x + seg.length, -(rim + seg.amount * 0.55 - _y0) * SC))
		x += seg.length


## ¿La moto (a la altura y) ha caído en un hueco mortal?
func in_abyss(s: float, y: float) -> bool:
	var x := s / SC
	for a in _abysses:
		if x > a.x and x < a.y and y < a.z:
			var bridged := false
			for b in _bridges:
				if x > b.x and x < b.y:
					bridged = true
			return not bridged
	return false


## Pendiente (dh/ds) del camino en s.
func slope(s: float) -> float:
	return (height(s + 0.3) - height(s - 0.3)) / 0.6


func heading(s: float) -> float:
	var f := clampf(s / STEP, 0.0, float(_head.size() - 1))
	var i := mini(int(f), _head.size() - 2)
	return lerpf(_head[i], _head[i + 1], f - float(i))


func center(s: float) -> Vector3:
	var f := clampf(s / STEP, 0.0, float(_pos.size() - 1))
	var i := mini(int(f), _pos.size() - 2)
	return _pos[i].lerp(_pos[i + 1], f - float(i))


static func dir_of(h: float) -> Vector3:
	return Vector3(sin(h), 0.0, -cos(h))


static func right_of(h: float) -> Vector3:
	return Vector3(cos(h), 0.0, sin(h))


## Punto del mundo para (s, d) a la altura y (m).
func world(s: float, d: float, y: float) -> Vector3:
	return center(s) + right_of(heading(s)) * d + Vector3.UP * y


func side_height(s: float) -> float:
	var f := clampf(s / STEP, 0.0, float(_side_h.size() - 1))
	var i := mini(int(f), _side_h.size() - 2)
	return lerpf(_side_h[i], _side_h[i + 1], f - float(i))


func is_pit(s: float) -> bool:
	return in_abyss(s, height(s) + 0.01)


func terrain_at(s: float) -> TerrainData:
	var x := s / SC
	var id: StringName = &"dirt"
	for z in track.zones:
		if z.start_x <= x:
			id = z.terrain_id
	return terrains.get(id, terrains.get(&"dirt")) as TerrainData


func ground_color() -> Color:
	return GROUND_COLORS.get(track.biome, GROUND_COLORS[&"valle"])


# --- Construcción ----------------------------------------------------------

func _build_path() -> void:
	var seed_v := float(hash(String(track.id)) % 1000)
	var a := seed_v * 0.013
	var b := seed_v * 0.071
	var amp := 0.55 + 0.1 * float(track.difficulty)
	var h := 0.0
	var p := Vector3.ZERO
	var n := int(ceil(length / STEP)) + 2
	for i in n:
		var s := float(i) * STEP
		# Rumbo suave: curvas amplias; recto en la salida y en la meta.
		var env := smoothstep(track.start_length * SC, track.start_length * SC + 60.0, s) \
				* (1.0 - smoothstep(finish_s - 60.0, finish_s - 10.0, s))
		h = amp * env * (sin(s / 85.0 + a) + 0.45 * sin(s / 37.0 + b))
		_head.append(h)
		_pos.append(p)
		p += dir_of(h) * STEP


func _build_side_heights() -> void:
	var raw := PackedFloat32Array()
	for i in _pos.size():
		raw.append(height(float(i) * STEP))
	var win := 25
	for i in raw.size():
		var acc := 0.0
		var c := 0
		for k in range(maxi(0, i - win), mini(raw.size(), i + win + 1), 3):
			acc += raw[k]
			c += 1
		_side_h.append(minf(acc / float(c), raw[i]) - 0.4)


func _mat(vertex_colors: bool, rough: float = 0.9) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = vertex_colors
	m.vertex_color_is_srgb = true
	m.roughness = rough
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


## Textura de detalle (grano de tierra, hierba...) hecha con ruido: no hacen falta imágenes.
static func _noise_tex(freq: float, lo: float, hi: float, normal: bool = false, seed_v: int = 1) -> NoiseTexture2D:
	var n := FastNoiseLite.new()
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = freq
	n.fractal_octaves = 4
	n.seed = seed_v
	var tex := NoiseTexture2D.new()
	tex.width = 512
	tex.height = 512
	tex.seamless = true
	tex.noise = n
	if normal:
		tex.as_normal_map = true
		tex.bump_strength = 6.0
	else:
		var g := Gradient.new()
		g.set_color(0, Color(lo, lo, lo))
		g.set_color(1, Color(hi, hi, hi))
		tex.color_ramp = g
	return tex


## Material con color por vértice × textura de detalle en coordenadas del mundo (no se estira en curvas).
func _detail_mat(freq: float, lo: float, scale_uv: float, bump: bool, seed_v: int) -> StandardMaterial3D:
	var m := _mat(true, 0.95)
	m.albedo_texture = _noise_tex(freq, lo, 1.0, false, seed_v)
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE * scale_uv
	if bump:
		m.normal_enabled = true
		m.normal_texture = _noise_tex(freq * 1.6, 0.0, 1.0, true, seed_v + 3)
		m.normal_scale = 0.8
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m


## Camino con 6 franjas: bordes de hierba pisada, surcos de las ruedas y centro.
const ROAD_LANES := [-1.0, -0.78, -0.3, 0.3, 0.78, 1.0]


func _build_road_mesh() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var step := 0.5
	var rows := int(length / step)
	var prev := PackedVector3Array()
	var prev_cols := PackedColorArray()
	var prev_lb := Vector3.ZERO
	var prev_rb := Vector3.ZERO
	var start_s := track.start_length * SC
	var edge := ground_color().darkened(0.15)
	for i in rows + 1:
		var s := float(i) * step
		var hd := heading(s)
		var c := center(s)
		var r := right_of(hd)
		var y := height(s)
		var sh := side_height(s) - 0.6
		var t := terrain_at(s)
		var base := t.color_top if t != null else Color(0.6, 0.4, 0.25)
		# En nieve o hielo el camino es casi blanco: se oscurece y se tiñe de azul para que se vea el trazado.
		var light := base.get_luminance() > 0.75
		if light:
			base = base.darkened(0.12).lerp(Color(0.6, 0.7, 0.85), 0.25)
		var row := PackedVector3Array()
		var cols := PackedColorArray()
		for lane in ROAD_LANES:
			var w: float = lane
			row.append(c + r * ROAD_HALF * w + Vector3.UP * y)
			var col := base
			var aw := absf(w)
			if aw > 0.9:
				col = base.lerp(edge, 0.45)          # borde con hierba
			elif aw > 0.5:
				col = base.darkened(0.38 if light else 0.22)   # surcos de las ruedas
			else:
				col = base.lightened(0.04)
			col = col.darkened(0.05 * (0.5 + 0.5 * sin(s * 0.9 + w * 3.0)))
			if absf(s - finish_s) < 2.0 or absf(s - start_s) < 1.0:
				var checker := (int(s * 2.0) + int((w + 1.0) * 3.0)) % 2 == 0
				col = Color.WHITE if checker else Color(0.08, 0.08, 0.08)
			cols.append(col)
		var lb := c - r * (ROAD_HALF + 0.3) + Vector3.UP * minf(sh, y - 0.3)
		var rb := c + r * (ROAD_HALF + 0.3) + Vector3.UP * minf(sh, y - 0.3)
		if i > 0:
			for k in ROAD_LANES.size() - 1:
				_quad_c(st, prev[k], prev[k + 1], row[k + 1], row[k], prev_cols[k], prev_cols[k + 1], cols[k + 1], cols[k])
			var skirt := base.darkened(0.4)
			_quad(st, prev_lb, prev[0], row[0], lb, skirt)
			_quad(st, prev[prev.size() - 1], prev_rb, rb, row[row.size() - 1], skirt)
		prev = row
		prev_cols = cols
		prev_lb = lb
		prev_rb = rb
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "Road"
	mi.mesh = st.commit()
	mi.material_override = _detail_mat(0.04, 0.72, 0.35, true, 11)
	add_child(mi)


func _quad_c(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, ca: Color, cb: Color, cc: Color, cd: Color) -> void:
	st.set_color(ca)
	st.add_vertex(a)
	st.set_color(cd)
	st.add_vertex(d)
	st.set_color(cb)
	st.add_vertex(b)
	st.set_color(cb)
	st.add_vertex(b)
	st.set_color(cd)
	st.add_vertex(d)
	st.set_color(cc)
	st.add_vertex(c)


func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	# a-b fila anterior (izq→der), c-d fila nueva (der→izq). Caras hacia arriba/afuera.
	st.set_color(col)
	st.add_vertex(a)
	st.add_vertex(d)
	st.add_vertex(b)
	st.add_vertex(b)
	st.add_vertex(d)
	st.add_vertex(c)


func _build_ground_mesh() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var base := ground_color()
	var step := 3.0
	var rows := int(length / step) + 30
	var cols := SIDE_STEPS * 2 + 2
	var grid: Array[PackedVector3Array] = []
	var colors: Array[PackedColorArray] = []
	for i in rows + 1:
		var s := float(i) * step - 45.0
		var sc := clampf(s, 0.0, length)
		var hd := heading(sc)
		var c := center(sc) + dir_of(hd) * (s - sc)
		var r := right_of(hd)
		var sh := side_height(sc) - 0.6
		var row := PackedVector3Array()
		var crow := PackedColorArray()
		for j in cols:
			var side := -1.0 if j <= SIDE_STEPS else 1.0
			var k := (SIDE_STEPS - j) if j <= SIDE_STEPS else (j - SIDE_STEPS - 1)
			var dist := ROAD_HALF + 0.2 + pow(float(k) / float(SIDE_STEPS), 1.6) * SIDE_WIDTH
			var p := c + r * dist * side
			var bump := 0.0
			if k > 1:
				# Relieve suave lejos del camino; junto al camino, llano (no tapa la cámara).
				bump = (sin(p.x * 0.05) * cos(p.z * 0.043) + 0.5 * sin(p.x * 0.13 + p.z * 0.11)) * float(k - 1) * 0.9
			p.y = sh + bump
			row.append(p)
			# Manchas grandes de color (prados más claros y más oscuros) + más oscuro al pie del camino.
			var v := 0.10 * sin(p.x * 0.031 + p.z * 0.017) + 0.07 * sin(p.x * 0.11 - p.z * 0.07)
			var gc := base.lightened(maxf(v, 0.0)).darkened(maxf(-v, 0.0))
			if k == 0:
				gc = gc.darkened(0.12)
			crow.append(gc)
		grid.append(row)
		colors.append(crow)
	for i in rows:
		for j in cols - 1:
			if j == SIDE_STEPS:
				continue   # Bajo el camino no hace falta suelo.
			var a := grid[i][j]
			var b := grid[i][j + 1]
			var c2 := grid[i + 1][j + 1]
			var d := grid[i + 1][j]
			_quad_c(st, a, b, c2, d, colors[i][j], colors[i][j + 1], colors[i + 1][j + 1], colors[i + 1][j])
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "Ground"
	mi.mesh = st.commit()
	mi.material_override = _detail_mat(0.09, 0.62, 0.22, true, 5)
	add_child(mi)


func _multimesh(mesh: Mesh, xforms: Array[Transform3D], mat: Material, colors: PackedColorArray = PackedColorArray()) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = not colors.is_empty()
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
		if mm.use_colors:
			mm.set_instance_color(i, colors[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat
	add_child(mmi)
	return mmi


func _build_posts() -> void:
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.18, 0.9, 0.18)
	var xs: Array[Transform3D] = []
	var cols := PackedColorArray()
	var s := 2.0
	var n := 0
	while s < length:
		var y := height(s)
		if not is_pit(s):
			for side in [-1.0, 1.0]:
				var p := world(s, (ROAD_HALF + 0.15) * side, y + 0.45)
				xs.append(Transform3D(Basis.IDENTITY, p))
				cols.append(Color(0.9, 0.15, 0.12) if n % 2 == 0 else Color.WHITE)
		n += 1
		s += 5.0
	var m := _mat(false, 0.6)
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	_multimesh(mesh, xs, m, cols).name = "Posts"


func _leaf_color() -> Color:
	match track.biome:
		&"desierto", &"piramide", &"playa":
			return Color(0.32, 0.5, 0.2)
		&"nieve", &"navidad":
			return Color(0.1, 0.3, 0.2)
		&"halloween", &"noche":
			return Color(0.08, 0.16, 0.1)
		&"selva":
			return Color(0.1, 0.4, 0.12)
	return Color(0.14, 0.4, 0.16)


func _cone(r: float, h: float, seg: int = 8) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = 0.0
	c.bottom_radius = r
	c.height = h
	c.radial_segments = seg
	c.rings = 1
	return c


func _ball(r: float, seg: int = 8) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = seg
	s.rings = maxi(seg / 2, 3)
	return s


func _colored_mat(rough: float = 0.85) -> StandardMaterial3D:
	var m := _mat(false, rough)
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	return m


## Árboles (pinos de tres pisos y árboles redondos), arbustos, rocas y flores a los lados del camino.
func _build_trees() -> void:
	if track.biome in [&"cavernas", &"cielo"]:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(String(track.id))
	var leaf := _leaf_color()
	var snow := track.biome in [&"nieve", &"navidad"]
	var dry := track.biome in [&"desierto", &"piramide", &"playa", &"valle"]
	var trunk_x: Array[Transform3D] = []
	var pine_x: Array = [[], [], []]
	var pine_c := PackedColorArray()
	var round_x: Array[Transform3D] = []
	var round_c := PackedColorArray()
	var bush_x: Array[Transform3D] = []
	var bush_c := PackedColorArray()
	var rock_x: Array[Transform3D] = []
	var rock_c := PackedColorArray()
	var flower_x: Array[Transform3D] = []
	var cactus_x: Array[Transform3D] = []
	var cactus_arm_x: Array[Transform3D] = []
	var cactus_link_x: Array[Transform3D] = []
	var flower_c := PackedColorArray()
	var flower_cols := [Color(1, 0.85, 0.2), Color(1, 0.4, 0.5), Color(0.95, 0.95, 1), Color(0.6, 0.5, 1)]
	var s := 0.0
	while s < length:
		s += rng.randf_range(1.5, 5.0)
		var sc := minf(s, length)
		var side := -1.0 if rng.randf() < 0.5 else 1.0
		var d := (ROAD_HALF + rng.randf_range(3.5, 60.0)) * side
		var p := world(sc, d, side_height(sc) - 0.6)
		var size := rng.randf_range(0.7, 1.6)
		var yaw := rng.randf() * TAU
		var tint := rng.randf_range(-0.08, 0.16)
		var lc := leaf.lightened(maxf(tint, 0.0)).darkened(maxf(-tint, 0.0))
		if dry and track.biome != &"playa":
			# Cactus (como en el fondo 2D): tronco y dos brazos.
			if rng.randf() < 0.5:
				var cb := Basis(Vector3.UP, yaw).scaled(Vector3.ONE * size)
				cactus_x.append(Transform3D(cb, p + Vector3.UP * 1.3 * size))
				cactus_arm_x.append(Transform3D(cb, p + Vector3.UP * 1.25 * size + cb.x * 0.42 + Vector3.UP * 0.35 * size))
				cactus_arm_x.append(Transform3D(cb.scaled(Vector3(1, 0.7, 1)), p + Vector3.UP * 1.0 * size - cb.x * 0.42 + Vector3.UP * 0.2 * size))
				cactus_link_x.append(Transform3D(cb.rotated(cb.z.normalized(), PI / 2.0), p + Vector3.UP * 0.95 * size + cb.x * 0.2))
				cactus_link_x.append(Transform3D(cb.rotated(cb.z.normalized(), PI / 2.0), p + Vector3.UP * 0.8 * size - cb.x * 0.2))
		elif rng.randf() < (0.75 if snow or dry else 0.55):
			# Pino: tronco y tres conos que se estrechan hacia arriba.
			var b := Basis(Vector3.UP, yaw).scaled(Vector3(size, size * rng.randf_range(0.9, 1.3), size))
			trunk_x.append(Transform3D(b, p + Vector3.UP * 0.8 * size))
			for k in 3:
				(pine_x[k] as Array).append(Transform3D(b, p + Vector3.UP * (1.8 + 1.25 * k) * size))
			pine_c.append(lc)
		else:
			# Árbol redondo: tronco y copa.
			var b := Basis(Vector3.UP, yaw).scaled(Vector3.ONE * size)
			trunk_x.append(Transform3D(b, p + Vector3.UP * 0.8 * size))
			round_x.append(Transform3D(b.scaled(Vector3(1.0, 0.85, 1.0)), p + Vector3.UP * 2.6 * size))
			round_c.append(lc.lightened(0.08))
		# Arbustos, rocas y flores cerca del camino.
		if rng.randf() < 0.6:
			var bp := world(sc, (ROAD_HALF + rng.randf_range(1.0, 9.0)) * side, side_height(sc) - 0.55)
			var bs := rng.randf_range(0.4, 0.9)
			bush_x.append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(bs * 1.3, bs * 0.8, bs)), bp))
			bush_c.append(lc.lightened(0.05))
		if rng.randf() < 0.35:
			var rp := world(sc, (ROAD_HALF + rng.randf_range(1.2, 25.0)) * -side, side_height(sc) - 0.6)
			var rs := rng.randf_range(0.3, 1.4)
			var rb := Basis(Vector3(rng.randf(), 1.0, rng.randf()).normalized(), yaw).scaled(Vector3(rs * 1.4, rs * 0.7, rs))
			rock_x.append(Transform3D(rb, rp))
			var gray := rng.randf_range(0.38, 0.6)
			rock_c.append(Color(gray * 1.25, gray, gray * 0.7) if dry else Color(gray, gray * 0.97, gray * 0.93))
		if not snow and not dry and rng.randf() < 0.7:
			for _f in 3:
				var fp := world(clampf(sc + rng.randf_range(-1.5, 1.5), 0.0, length), (ROAD_HALF + rng.randf_range(0.8, 6.0)) * side, side_height(sc) - 0.6)
				flower_x.append(Transform3D(Basis.IDENTITY, fp + Vector3.UP * 0.12))
				flower_c.append(flower_cols[rng.randi() % flower_cols.size()])
	var bark := _mat(false)
	bark.albedo_color = Color(0.36, 0.23, 0.13)
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.18
	trunk.bottom_radius = 0.28
	trunk.height = 1.6
	trunk.radial_segments = 6
	_multimesh(trunk, trunk_x, bark).name = "Trunks"
	var leaves := _colored_mat()
	for k in 3:
		var arr: Array[Transform3D] = []
		arr.assign(pine_x[k])
		_multimesh(_cone(1.9 - 0.45 * k, 2.4 - 0.3 * k, 8), arr, leaves, pine_c).name = "Pine%d" % k
	if snow:
		# Nieve en la punta de los pinos.
		var caps: Array[Transform3D] = []
		for x in pine_x[2]:
			caps.append((x as Transform3D).translated_local(Vector3.UP * 0.55))
		var snow_m := _mat(false, 0.6)
		snow_m.albedo_color = Color(0.96, 0.98, 1.0)
		_multimesh(_cone(0.6, 0.9, 8), caps, snow_m).name = "PineSnow"
	_multimesh(_ball(1.6, 10), round_x, leaves, round_c).name = "RoundTrees"
	if not cactus_x.is_empty():
		var cm := _mat(false, 0.7)
		cm.albedo_color = Color(0.3, 0.55, 0.25)
		var body := CapsuleMesh.new()
		body.radius = 0.28
		body.height = 2.6
		body.radial_segments = 10
		var arm := CapsuleMesh.new()
		arm.radius = 0.17
		arm.height = 1.0
		arm.radial_segments = 8
		var link := CapsuleMesh.new()
		link.radius = 0.15
		link.height = 0.6
		link.radial_segments = 8
		_multimesh(body, cactus_x, cm).name = "Cactus"
		_multimesh(arm, cactus_arm_x, cm).name = "CactusArms"
		_multimesh(link, cactus_link_x, cm).name = "CactusLinks"
	_multimesh(_ball(1.0, 8), bush_x, leaves, bush_c).name = "Bushes"
	_multimesh(_ball(1.0, 5), rock_x, _colored_mat(0.95), rock_c).name = "Rocks"
	if not flower_x.is_empty():
		var fm := _colored_mat(0.6)
		_multimesh(_ball(0.12, 6), flower_x, fm, flower_c).name = "Flowers"


## Nubes: grupos de bolas blancas aplastadas en el cielo.
func _build_clouds() -> void:
	if track.biome == &"cavernas":
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(String(track.id)) + 99
	var xs: Array[Transform3D] = []
	var s := 0.0
	while s < length:
		s += rng.randf_range(40.0, 90.0)
		var sc := minf(s, length)
		var base := world(sc, rng.randf_range(-260.0, 260.0), side_height(sc) + rng.randf_range(55.0, 95.0))
		var n := rng.randi_range(3, 6)
		for k in n:
			var r := rng.randf_range(7.0, 14.0)
			xs.append(Transform3D(Basis.IDENTITY.scaled(Vector3(r * 1.6, r * 0.55, r)), base + Vector3(k * 9.0 - n * 4.5, rng.randf_range(-2.0, 3.0), rng.randf_range(-6.0, 6.0))))
	var m := StandardMaterial3D.new()
	var night := track.biome in [&"noche", &"halloween"]
	m.albedo_color = Color(0.55, 0.55, 0.7, 0.85) if night else Color(1, 1, 1, 0.92)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.disable_fog = true
	var mmi := _multimesh(_ball(1.0, 10), xs, m)
	mmi.name = "Clouds"
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Banderas de colores a los lados de la salida, los checkpoints y la meta.
func _build_flags() -> void:
	var pole_x: Array[Transform3D] = []
	var flag_x: Array[Transform3D] = []
	var flag_c := PackedColorArray()
	var palette := [Color(0.95, 0.2, 0.2), Color(0.2, 0.6, 1), Color(1, 0.8, 0.1), Color(0.3, 0.85, 0.35)]
	var marks: Array[float] = [track.start_length * SC, finish_s]
	for c in checkpoint_s:
		marks.append(c)
	var n := 0
	for m in marks:
		for k in 4:
			var sp := clampf(m - 12.0 + k * 6.0, 0.0, length)
			for side in [-1.0, 1.0]:
				var p := world(sp, (ROAD_HALF + 1.4) * side, height(sp))
				pole_x.append(Transform3D(Basis.IDENTITY, p + Vector3.UP * 1.5))
				var b := Basis(Vector3.UP, -heading(sp) + PI / 2.0)
				flag_x.append(Transform3D(b, p + Vector3.UP * 2.65 + dir_of(heading(sp)) * -0.45))
				flag_c.append(palette[n % palette.size()])
				n += 1
	var pole := CylinderMesh.new()
	pole.top_radius = 0.04
	pole.bottom_radius = 0.05
	pole.height = 3.0
	pole.radial_segments = 5
	var pm := _mat(false, 0.4)
	pm.albedo_color = Color(0.85, 0.85, 0.9)
	pm.metallic = 0.6
	_multimesh(pole, pole_x, pm).name = "FlagPoles"
	var flag := BoxMesh.new()
	flag.size = Vector3(0.9, 0.6, 0.03)
	_multimesh(flag, flag_x, _colored_mat(0.7), flag_c).name = "Flags"


func _build_mountains() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(String(track.id)) + 7
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.0
	mesh.bottom_radius = 1.0
	mesh.height = 1.0
	mesh.radial_segments = 9
	var xs: Array[Transform3D] = []
	var cols := PackedColorArray()
	var base := ground_color().darkened(0.25)
	var snow := track.biome in [&"nieve", &"navidad"]
	var s := 0.0
	while s < length:
		s += rng.randf_range(25.0, 60.0)
		var side := -1.0 if rng.randf() < 0.5 else 1.0
		var p := world(minf(s, length), (130.0 + rng.randf_range(0.0, 160.0)) * side, side_height(minf(s, length)) - 4.0)
		var r := rng.randf_range(40.0, 90.0)
		var hgt := rng.randf_range(35.0, 95.0)
		xs.append(Transform3D(Basis.IDENTITY.scaled(Vector3(r, hgt, r)), p + Vector3.UP * hgt * 0.5))
		var desert := track.biome in [&"valle", &"desierto", &"piramide", &"playa", &"sabana"]
		if snow:
			cols.append(Color(0.95, 0.97, 1.0))
		elif desert:
			cols.append(Color(0.7, 0.36, 0.24).lerp(Color(0.85, 0.55, 0.38), rng.randf()))   # mesetas rojas como el arte 2D
		else:
			cols.append(base.lerp(Color(0.45, 0.5, 0.6), rng.randf_range(0.2, 0.6)))
	var m := _mat(false)
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	_multimesh(mesh, xs, m, cols).name = "Mountains"


## Arcos de salida, checkpoints y meta.
func _build_gates() -> void:
	_gate(track.start_length * SC, Color(0.2, 0.7, 1.0), "START")
	for i in checkpoint_s.size():
		_gate(checkpoint_s[i], Color(1.0, 0.75, 0.15), "CHECKPOINT %d" % (i + 1))
	_gate(finish_s, Color(0.2, 0.95, 0.4), "FINISH")


func _gate(s: float, col: Color, text: String) -> void:
	var g := Node3D.new()
	g.name = "Gate_" + text.replace(" ", "_")
	add_child(g)
	var hd := heading(s)
	g.global_transform = Transform3D(Basis(Vector3.UP, -hd), world(s, 0.0, height(s)))
	var m := _mat(false, 0.4)
	m.albedo_color = col
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = 0.4
	for side in [-1.0, 1.0]:
		var post := MeshInstance3D.new()
		var pm := BoxMesh.new()
		pm.size = Vector3(0.35, 5.0, 0.35)
		post.mesh = pm
		post.material_override = m
		post.position = Vector3((ROAD_HALF + 0.5) * side, 2.5, 0.0)
		g.add_child(post)
	var top := MeshInstance3D.new()
	var tm := BoxMesh.new()
	tm.size = Vector3(ROAD_HALF * 2.0 + 1.4, 0.9, 0.3)
	top.mesh = tm
	top.material_override = m
	top.position = Vector3(0.0, 5.0, 0.0)
	g.add_child(top)
	var label := Label3D.new()
	label.text = text
	label.font_size = 96
	label.pixel_size = 0.008
	label.outline_size = 18
	label.position = Vector3(0.0, 5.0, 0.2)
	label.modulate = Color.WHITE
	g.add_child(label)
