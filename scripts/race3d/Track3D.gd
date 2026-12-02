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
	&"valle": Color(0.36, 0.62, 0.28), &"desierto": Color(0.86, 0.72, 0.45),
	&"nieve": Color(0.92, 0.95, 1.0), &"noche": Color(0.16, 0.3, 0.2),
	&"halloween": Color(0.3, 0.25, 0.2), &"navidad": Color(0.9, 0.94, 1.0),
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


func _build_road_mesh() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var step := 0.5
	var rows := int(length / step)
	var prev_l := Vector3.ZERO
	var prev_r := Vector3.ZERO
	var prev_lb := Vector3.ZERO
	var prev_rb := Vector3.ZERO
	var prev_c := Color.WHITE
	for i in rows + 1:
		var s := float(i) * step
		var hd := heading(s)
		var c := center(s)
		var r := right_of(hd)
		var y := height(s)
		var sh := side_height(s) - 0.6
		var l := c - r * ROAD_HALF + Vector3.UP * y
		var rr := c + r * ROAD_HALF + Vector3.UP * y
		var lb := c - r * (ROAD_HALF + 0.3) + Vector3.UP * minf(sh, y - 0.3)
		var rb := c + r * (ROAD_HALF + 0.3) + Vector3.UP * minf(sh, y - 0.3)
		var t := terrain_at(s)
		var col := t.color_top if t != null else Color(0.6, 0.4, 0.25)
		# Bandas claras y oscuras para sentir la velocidad.
		col = col.darkened(0.08 if int(s / 4.0) % 2 == 0 else 0.0)
		if absf(s - finish_s) < 2.0 or absf(s - track.start_length * SC) < 1.0:
			col = Color.WHITE if int((s) * 2.0) % 2 == 0 else Color(0.1, 0.1, 0.1)
		if i > 0:
			_quad(st, prev_l, prev_r, rr, l, prev_c)
			var skirt := col.darkened(0.35)
			_quad(st, prev_lb, prev_l, l, lb, skirt)
			_quad(st, prev_r, prev_rb, rb, rr, skirt)
		prev_l = l
		prev_r = rr
		prev_lb = lb
		prev_rb = rb
		prev_c = col
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "Road"
	mi.mesh = st.commit()
	mi.material_override = _mat(true, 0.95)
	add_child(mi)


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
			var v := 0.06 * sin(p.x * 0.3 + p.z * 0.21)
			crow.append(base.lightened(maxf(v, 0.0)).darkened(maxf(-v, 0.0)))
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
			st.set_color(colors[i][j])
			st.add_vertex(a)
			st.add_vertex(d)
			st.add_vertex(b)
			st.add_vertex(b)
			st.add_vertex(d)
			st.add_vertex(c2)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "Ground"
	mi.mesh = st.commit()
	mi.material_override = _mat(true)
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


func _build_trees() -> void:
	if track.biome in [&"cavernas", &"cielo"]:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(String(track.id))
	var crown := CylinderMesh.new()
	crown.top_radius = 0.0
	crown.bottom_radius = 1.6
	crown.height = 4.5
	crown.radial_segments = 7
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.22
	trunk.bottom_radius = 0.3
	trunk.height = 1.6
	trunk.radial_segments = 5
	var cx: Array[Transform3D] = []
	var tx: Array[Transform3D] = []
	var ccol := PackedColorArray()
	var leaf := Color(0.16, 0.42, 0.18)
	match track.biome:
		&"desierto", &"piramide", &"playa":
			leaf = Color(0.35, 0.55, 0.22)
		&"nieve", &"navidad":
			leaf = Color(0.12, 0.32, 0.22)
		&"halloween", &"noche":
			leaf = Color(0.1, 0.18, 0.12)
	var s := 0.0
	while s < length:
		s += rng.randf_range(2.0, 7.0)
		var side := -1.0 if rng.randf() < 0.5 else 1.0
		var d := (ROAD_HALF + rng.randf_range(4.0, 55.0)) * side
		var p := world(minf(s, length), d, side_height(minf(s, length)) - 0.6)
		var sc := rng.randf_range(0.7, 1.5)
		var b := Basis.IDENTITY.scaled(Vector3(sc, sc * rng.randf_range(0.85, 1.3), sc))
		tx.append(Transform3D(b, p + Vector3.UP * 0.8 * sc))
		cx.append(Transform3D(b, p + Vector3.UP * (1.6 + 2.2) * sc))
		ccol.append(leaf.lightened(rng.randf_range(0.0, 0.18)))
	var mt := _mat(false)
	mt.albedo_color = Color(0.38, 0.24, 0.14)
	_multimesh(trunk, tx, mt).name = "Trunks"
	var mc := _mat(false)
	mc.vertex_color_use_as_albedo = true
	mc.vertex_color_is_srgb = true
	_multimesh(crown, cx, mc, ccol).name = "Crowns"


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
		cols.append(Color(0.95, 0.97, 1.0) if snow else base.lerp(Color(0.45, 0.5, 0.6), rng.randf_range(0.2, 0.6)))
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
