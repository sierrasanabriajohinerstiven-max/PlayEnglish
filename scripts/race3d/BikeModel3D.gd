class_name BikeModel3D
extends RefCounted
## Modelo 3D detallado de la moto de motocross y su piloto, copiando el arte 2D del juego:
## guardabarros trasero largo que sube, placas blancas con el número 34, depósito y alerones,
## motor con aletas, escape plateado, horquilla dorada, ruedas con tacos y rayos; piloto con
## casco de motocross (visera y gafas), peto, guantes, rodilleras y botas.
##
## Ejes del modelo: delante = -Z, arriba = +Y, derecha = +X. Las piezas se describen de perfil
## con (f, u): f = metros hacia delante desde el centro de la moto, u = metros sobre el suelo.

const WHEEL_R := 0.36
const AXLE_F := 0.72      ## Distancia del centro a cada eje.
const RIDER_POS := Vector3(0.0, 0.95, 0.1)
const NUMBER := "34"

var tilt: Node3D
var rider: Node3D
var wheels: Array[Node3D] = []
var _root: Node3D
var _v: VehicleData


static func P(f: float, u: float, x: float = 0.0) -> Vector3:
	return Vector3(x, u, -f)


func build(parent: Node3D, vehicle: VehicleData) -> void:
	_v = vehicle
	tilt = Node3D.new()
	tilt.name = "Tilt"
	parent.add_child(tilt)
	_root = tilt
	_build_wheels()
	_build_frame()
	_build_plastics()
	_build_engine()
	_build_front()
	_build_rider()


# --- Materiales y piezas básicas --------------------------------------------

func mat(c: Color, metal: float = 0.0, rough: float = 0.55, emissive: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.metallic = metal
	m.roughness = rough
	if emissive > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = emissive
	return m


func part(mesh: Mesh, m: Material, pos: Vector3, rot: Vector3 = Vector3.ZERO, parent: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.position = pos
	mi.rotation = rot
	(parent if parent != null else _root).add_child(mi)
	return mi


func box(x: float, y: float, z: float) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = Vector3(x, y, z)
	return b


## Tubo (cilindro) entre dos puntos.
func tube(a: Vector3, b: Vector3, r: float, m: Material, parent: Node3D = null, seg: int = 8) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = a.distance_to(b)
	c.radial_segments = seg
	c.rings = 1
	var mi := part(c, m, (a + b) * 0.5, Vector3.ZERO, parent)
	mi.basis = _align_y(b - a)
	return mi


## Cápsula entre dos puntos (brazos y piernas).
func limb(a: Vector3, b: Vector3, r: float, m: Material, parent: Node3D = null) -> MeshInstance3D:
	var c := CapsuleMesh.new()
	c.radius = r
	c.height = a.distance_to(b) + r * 2.0
	c.radial_segments = 10
	c.rings = 3
	var mi := part(c, m, (a + b) * 0.5, Vector3.ZERO, parent)
	mi.basis = _align_y(b - a)
	return mi


static func _align_y(dir: Vector3) -> Basis:
	var y := dir.normalized()
	var ref := Vector3.RIGHT if absf(y.dot(Vector3.RIGHT)) < 0.9 else Vector3.FORWARD
	var z := ref.cross(y).normalized()
	var x := y.cross(z).normalized()
	return Basis(x, y, z)


## Pieza plana de perfil (como el arte 2D) con grosor: plásticos, asiento, placas.
func slab(profile: PackedVector2Array, thickness: float, m: Material, x_center: float = 0.0, parent: Node3D = null) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var idx := Geometry2D.triangulate_polygon(profile)
	var hx := thickness * 0.5
	for side in [-1.0, 1.0]:
		for i in range(0, idx.size(), 3):
			var tri := [idx[i], idx[i + 1], idx[i + 2]]
			if side < 0.0:
				tri.reverse()
			for k in tri:
				var p: Vector2 = profile[k]
				st.add_vertex(P(p.x, p.y, x_center + hx * side))
	var n := profile.size()
	for i in n:
		var a := profile[i]
		var b := profile[(i + 1) % n]
		var a1 := P(a.x, a.y, x_center - hx)
		var a2 := P(a.x, a.y, x_center + hx)
		var b1 := P(b.x, b.y, x_center - hx)
		var b2 := P(b.x, b.y, x_center + hx)
		st.add_vertex(a1)
		st.add_vertex(b1)
		st.add_vertex(a2)
		st.add_vertex(a2)
		st.add_vertex(b1)
		st.add_vertex(b2)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var mm := m.duplicate() as StandardMaterial3D
	mm.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = mm
	(parent if parent != null else _root).add_child(mi)
	return mi


func label(text: String, pos: Vector3, rot_y: float, size: float, col: Color = Color(0.08, 0.08, 0.1), parent: Node3D = null) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = 96
	l.pixel_size = size / 96.0
	l.modulate = col
	l.outline_size = 0
	l.position = pos
	l.rotation.y = rot_y
	l.double_sided = false
	(parent if parent != null else _root).add_child(l)
	return l


func _pv(arr: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for a in arr:
		out.append(Vector2(a[0], a[1]))
	return out


# --- Moto --------------------------------------------------------------------

func _build_wheels() -> void:
	var tire := mat(Color(0.07, 0.07, 0.08), 0.0, 0.95)
	var rim := mat(Color(0.75, 0.75, 0.8), 0.85, 0.25)
	var spoke_m := mat(Color(0.82, 0.82, 0.86), 0.9, 0.2)
	var hub_m := mat(Color(0.3, 0.3, 0.32), 0.7, 0.35)
	var disc_m := mat(Color(0.6, 0.6, 0.64), 0.9, 0.3)
	var accent := mat(_v.color_primary, 0.2, 0.4)
	for f in [-AXLE_F, AXLE_F]:
		var w := Node3D.new()
		w.position = P(f, WHEEL_R)
		_root.add_child(w)
		var t := TorusMesh.new()
		t.inner_radius = 0.255
		t.outer_radius = WHEEL_R
		t.rings = 28
		t.ring_segments = 10
		part(t, tire, Vector3.ZERO, Vector3(0, 0, PI / 2.0), w)
		# Tacos de la llanta: dos filas alternadas.
		var knob := box(0.05, 0.05, 0.07)
		for k in 26:
			var a := TAU * float(k) / 26.0
			var x := 0.045 if k % 2 == 0 else -0.045
			var kp := Vector3(x, cos(a) * (WHEEL_R - 0.005), sin(a) * (WHEEL_R - 0.005))
			part(knob, tire, kp, Vector3(-a, 0, 0), w)
		var rt := TorusMesh.new()
		rt.inner_radius = 0.225
		rt.outer_radius = 0.255
		rt.rings = 24
		rt.ring_segments = 6
		part(rt, rim, Vector3.ZERO, Vector3(0, 0, PI / 2.0), w)
		for k in 14:
			var a := TAU * float(k) / 14.0
			var side := 0.025 if k % 2 == 0 else -0.025
			tube(Vector3(side, 0, 0), Vector3(0, cos(a) * 0.23, sin(a) * 0.23), 0.006, spoke_m, w, 4)
		var hub := CylinderMesh.new()
		hub.top_radius = 0.05
		hub.bottom_radius = 0.05
		hub.height = 0.14
		part(hub, hub_m, Vector3.ZERO, Vector3(0, 0, PI / 2.0), w)
		var disc := CylinderMesh.new()
		disc.top_radius = 0.12 if f > 0.0 else 0.1
		disc.bottom_radius = disc.top_radius
		disc.height = 0.008
		part(disc, disc_m, Vector3(-0.075, 0, 0), Vector3(0, 0, PI / 2.0), w)
		var cap := CylinderMesh.new()
		cap.top_radius = 0.035
		cap.bottom_radius = 0.035
		cap.height = 0.16
		part(cap, accent, Vector3.ZERO, Vector3(0, 0, PI / 2.0), w)
		wheels.append(w)


func _build_frame() -> void:
	var frame := mat(Color(0.78, 0.78, 0.82), 0.8, 0.3)
	var gold := mat(Color(0.95, 0.62, 0.12), 0.7, 0.3)
	for x in [-0.09, 0.09]:
		tube(P(0.58, 0.98, x * 0.6), P(0.18, 0.4, x), 0.025, frame)          # tubo delantero
		tube(P(0.58, 0.95, x * 0.6), P(-0.02, 0.76, x), 0.022, frame)        # tubo superior
		tube(P(-0.02, 0.76, x), P(-0.6, 0.86, x), 0.016, frame)              # subchasis
		tube(P(-0.02, 0.76, x), P(-0.02, 0.36, x), 0.022, frame)
		# Basculante hasta el eje trasero.
		var sw := box(0.035, 0.06, 0.74)
		var a := P(0.0, 0.42, x * 1.25)
		var b := P(-AXLE_F, WHEEL_R, x * 1.25)
		var mi := part(sw, frame, (a + b) * 0.5)
		mi.look_at_from_position((a + b) * 0.5, b, Vector3.UP)
	# Amortiguador trasero: muelle dorado.
	tube(P(-0.08, 0.78), P(-0.28, 0.46), 0.045, gold)
	tube(P(-0.08, 0.78), P(-0.28, 0.46), 0.022, mat(Color(0.2, 0.2, 0.22), 0.6, 0.3))
	# Estriberas.
	for x in [-0.2, 0.2]:
		part(box(0.12, 0.03, 0.06), mat(Color(0.25, 0.25, 0.27), 0.7, 0.4), P(0.05, 0.42, x))


func _build_plastics() -> void:
	var main := mat(_v.color_primary, 0.15, 0.35)
	var second := mat(_v.color_secondary, 0.2, 0.45)
	var white := mat(Color(0.94, 0.94, 0.95), 0.0, 0.4)
	var seat := mat(Color(0.08, 0.08, 0.09), 0.0, 0.8)
	# Guardabarros trasero: largo, fino y subiendo hacia atrás (como en el arte 2D).
	slab(_pv([[0.08, 0.82], [-0.45, 0.88], [-0.95, 1.0], [-1.15, 1.03], [-1.13, 0.98], [-0.62, 0.81], [-0.1, 0.72]]), 0.2, main)
	# Asiento negro.
	slab(_pv([[0.34, 0.99], [0.05, 0.97], [-0.72, 0.95], [-0.74, 0.88], [-0.1, 0.86], [0.3, 0.9]]), 0.25, seat)
	# Depósito y alerones del radiador.
	slab(_pv([[0.62, 1.0], [0.34, 1.0], [0.18, 0.88], [0.2, 0.62], [0.42, 0.52], [0.64, 0.74]]), 0.34, main)
	slab(_pv([[0.56, 0.86], [0.3, 0.74], [0.32, 0.64], [0.58, 0.76]]), 0.36, second)
	# Placas laterales blancas con el número.
	slab(_pv([[0.0, 0.84], [-0.52, 0.9], [-0.6, 0.7], [-0.16, 0.6], [0.04, 0.64]]), 0.3, white)
	for side in [-1.0, 1.0]:
		label(NUMBER, P(-0.27, 0.75, 0.165 * side), PI / 2.0 * side, 0.2)
	# Tapa del filtro / detalle de color sobre la placa.
	slab(_pv([[0.02, 0.86], [-0.08, 0.86], [-0.1, 0.66], [0.04, 0.66]]), 0.32, second)


func _build_engine() -> void:
	var block := mat(Color(0.22, 0.22, 0.24), 0.6, 0.4)
	var alu := mat(Color(0.72, 0.72, 0.76), 0.85, 0.25)
	var fin := mat(Color(0.35, 0.35, 0.38), 0.7, 0.35)
	part(box(0.26, 0.28, 0.42), block, P(0.2, 0.47))
	# Cilindro con aletas.
	for k in 5:
		part(box(0.24 - k * 0.01, 0.022, 0.2 - k * 0.008), fin, P(0.3, 0.63 + k * 0.035))
	# Tapa del embrague (círculo brillante a la derecha) y piñón a la izquierda.
	var cl := CylinderMesh.new()
	cl.top_radius = 0.12
	cl.bottom_radius = 0.13
	cl.height = 0.05
	part(cl, alu, P(0.14, 0.44, 0.15), Vector3(0, 0, PI / 2.0))
	var sp := CylinderMesh.new()
	sp.top_radius = 0.06
	sp.bottom_radius = 0.06
	sp.height = 0.03
	part(sp, block, P(0.0, 0.42, -0.14), Vector3(0, 0, PI / 2.0))
	# Cadena hasta la corona trasera.
	tube(P(0.0, 0.47, -0.13), P(-AXLE_F, WHEEL_R + 0.08, -0.13), 0.012, block)
	tube(P(0.0, 0.37, -0.13), P(-AXLE_F, WHEEL_R - 0.08, -0.13), 0.012, block)
	# Escape: colector, tubo y silenciador plateado con punta de color.
	var pipe := mat(Color(0.55, 0.55, 0.58), 0.9, 0.2)
	tube(P(0.42, 0.68, 0.06), P(0.5, 0.5, 0.15), 0.03, pipe)
	tube(P(0.5, 0.5, 0.15), P(0.2, 0.66, 0.17), 0.03, pipe)
	tube(P(0.2, 0.66, 0.17), P(-0.25, 0.8, 0.17), 0.032, pipe)
	tube(P(-0.25, 0.81, 0.18), P(-0.78, 0.92, 0.18), 0.055, alu, null, 12)
	tube(P(-0.78, 0.92, 0.18), P(-0.83, 0.93, 0.18), 0.04, mat(_v.color_primary, 0.4, 0.3), null, 12)
	# Radiador (rejilla oscura bajo el depósito).
	for side in [-1.0, 1.0]:
		part(box(0.03, 0.22, 0.16), block, P(0.5, 0.68, 0.17 * side))


func _build_front() -> void:
	var gold := mat(Color(0.95, 0.65, 0.15), 0.8, 0.25)
	var chrome := mat(Color(0.85, 0.85, 0.9), 0.95, 0.15)
	var dark := mat(Color(0.12, 0.12, 0.13), 0.4, 0.5)
	var main := mat(_v.color_primary, 0.15, 0.35)
	var white := mat(Color(0.94, 0.94, 0.95), 0.0, 0.4)
	var head := P(0.6, 1.08)
	var axle := P(AXLE_F, WHEEL_R)
	for x in [-0.11, 0.11]:
		var top := head + Vector3(x, 0, 0)
		var bot := axle + Vector3(x, 0, 0)
		var mid := top.lerp(bot, 0.55)
		tube(top, mid, 0.04, gold)        # barras doradas
		tube(mid, bot, 0.028, chrome)     # botellas
	# Tijas.
	part(box(0.3, 0.05, 0.1), dark, head + Vector3(0, 0.0, 0))
	part(box(0.3, 0.05, 0.1), dark, head.lerp(axle, 0.18))
	# Manillar, puños y manetas.
	var bar := P(0.55, 1.2)
	tube(bar + Vector3(-0.38, 0, 0), bar + Vector3(0.38, 0, 0), 0.016, chrome)
	tube(head, bar, 0.03, dark)
	for x in [-1.0, 1.0]:
		tube(bar + Vector3(0.28 * x, 0, 0), bar + Vector3(0.4 * x, 0, 0), 0.026, dark)
		tube(bar + Vector3(0.24 * x, 0.0, -0.02), bar + Vector3(0.36 * x, -0.03, -0.12), 0.01, chrome)
	# Guardabarros delantero tipo pico.
	slab(_pv([[0.5, 0.82], [0.82, 0.86], [1.16, 0.77], [1.12, 0.73], [0.8, 0.77], [0.5, 0.76]]), 0.17, main)
	# Placa delantera blanca con número.
	var plate := part(box(0.28, 0.24, 0.03), white, P(0.7, 1.02), Vector3(-0.35, 0, 0))
	plate.name = "FrontPlate"
	label(NUMBER, P(0.7, 1.02) + Vector3(0, 0.0, -0.02).rotated(Vector3.RIGHT, -0.35), 0.0, 0.16, Color(0.08, 0.08, 0.1)).rotation = Vector3(0.35, PI, 0)


# --- Piloto ------------------------------------------------------------------

func _build_rider() -> void:
	rider = Node3D.new()
	rider.name = "Rider"
	rider.position = RIDER_POS
	_root.add_child(rider)
	var jersey := mat(_v.color_rider, 0.0, 0.65)
	var stripe := mat(_v.color_primary, 0.0, 0.6)
	var pants := mat(_v.color_secondary.lightened(0.1), 0.0, 0.7)
	var black := mat(Color(0.08, 0.08, 0.09), 0.0, 0.7)
	var white := mat(Color(0.92, 0.92, 0.93), 0.0, 0.5)
	var glove := mat(Color(0.45, 0.33, 0.22), 0.0, 0.8)
	var protector := mat(_v.color_rider.darkened(0.35), 0.1, 0.5)
	# Coordenadas relativas al asiento (delante = -Z).
	var hip := Vector3(0, 0.08, 0.05)
	var shoulder := Vector3(0, 0.58, -0.22)
	var bar_l := Vector3(-0.33, 0.25, -0.58)
	var bar_r := Vector3(0.33, 0.25, -0.58)
	# Piernas: muslo, rodillera, espinillera y bota en la estribera.
	for x in [-1.0, 1.0]:
		var h := hip + Vector3(0.14 * x, 0, 0)
		var knee := Vector3(0.3 * x, -0.02, -0.36)
		var ankle := Vector3(0.24 * x, -0.42, -0.1)
		limb(h, knee, 0.075, pants, rider)
		limb(knee, ankle, 0.06, pants, rider)
		part(box(0.12, 0.16, 0.06), white, knee + Vector3(0.0, -0.06, -0.05), Vector3(-0.4, 0, 0), rider)
		var boot := part(box(0.12, 0.28, 0.13), black, ankle + Vector3(0, -0.02, 0.0), Vector3(-0.3, 0, 0), rider)
		boot.name = "Boot"
		part(box(0.13, 0.06, 0.24), white, ankle + Vector3(0, -0.15, -0.06), Vector3.ZERO, rider)
	# Torso inclinado con franjas y peto.
	limb(hip, shoulder, 0.17, jersey, rider)
	limb(hip.lerp(shoulder, 0.3) + Vector3(0, 0, 0.0), hip.lerp(shoulder, 0.55), 0.175, stripe, rider)
	var chest := part(box(0.36, 0.34, 0.12), protector, hip.lerp(shoulder, 0.72) + Vector3(0, 0, -0.1), Vector3(-0.5, 0, 0), rider)
	chest.name = "Chest"
	var back := part(box(0.34, 0.36, 0.08), protector, hip.lerp(shoulder, 0.68) + Vector3(0, 0.0, 0.12), Vector3(-0.5, 0, 0), rider)
	back.name = "Back"
	label(NUMBER, hip.lerp(shoulder, 0.68) + Vector3(0, 0.0, 0.165), 0.0, 0.18, Color.WHITE, rider).rotation = Vector3(-0.5, 0, 0)
	# Brazos: hombro → codo → manos en los puños.
	for pair in [[-1.0, bar_l], [1.0, bar_r]]:
		var x: float = pair[0]
		var hand: Vector3 = pair[1]
		var sh := shoulder + Vector3(0.19 * x, -0.04, 0)
		var elbow := Vector3(0.3 * x, 0.36, -0.36)
		limb(sh, elbow, 0.06, jersey, rider)
		limb(elbow, hand, 0.052, jersey, rider)
		part(_ball(0.06), glove, hand, Vector3.ZERO, rider)
		part(_ball(0.075), stripe, sh, Vector3.ZERO, rider)
	# Cuello y casco de motocross: calota, mentonera, visera, gafas.
	limb(shoulder, shoulder + Vector3(0, 0.1, -0.05), 0.06, black, rider)
	var helmet := Node3D.new()
	helmet.name = "Helmet"
	helmet.position = shoulder + Vector3(0, 0.2, -0.1)
	rider.add_child(helmet)
	var shell := mat(_v.color_primary, 0.25, 0.25)
	part(_ball(0.16, 16), shell, Vector3.ZERO, Vector3.ZERO, helmet)
	part(box(0.18, 0.1, 0.16), shell, Vector3(0, -0.1, -0.1), Vector3(0.5, 0, 0), helmet)      # mentonera
	part(box(0.14, 0.035, 0.03), black, Vector3(0, -0.12, -0.19), Vector3(0.5, 0, 0), helmet) # rejilla
	var peak := part(box(0.22, 0.02, 0.2), mat(_v.color_secondary, 0.2, 0.4), Vector3(0, 0.1, -0.17), Vector3(0.35, 0, 0), helmet)
	peak.name = "Peak"
	part(box(0.2, 0.07, 0.05), mat(Color(0.95, 0.5, 0.12), 0.9, 0.05), Vector3(0, 0.02, -0.165), Vector3.ZERO, helmet)  # gafas


func _ball(r: float, seg: int = 10) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = seg
	s.rings = maxi(seg / 2, 4)
	return s
