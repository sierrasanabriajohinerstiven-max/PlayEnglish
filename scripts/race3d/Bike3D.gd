class_name Bike3D
extends Node3D
## Moto en 3D con física arcade propia, pensada para ser estable y predecible:
## en el suelo acelera, frena y gira; en el aire se inclina para dar piruetas
## (backflip / frontflip). Aterrizar muy torcido = caída.
##
## Controles (los mismos del juego 2D):
##   acelerar / frenar · en el suelo A/D giran · en el aire A = inclinar atrás, D = adelante.

signal crashed
signal landed

enum State { ACTIVE, CRASHED }

const CRASH_ANGLE := 1.1        ## rad de diferencia con el suelo al aterrizar para caerse.
const REVERSE_MAX := 4.0
const MAX_LAUNCH := 13.0        ## m/s: tope de velocidad vertical al despegar de una rampa.
const WALL_SLOW := 0.985

var track: Track3D
var vehicle: VehicleData
var state: State = State.ACTIVE
var drive_enabled: bool = false

# Estado físico.
var s: float = 0.0              ## Metros a lo largo del camino.
var d: float = 0.0              ## Metros a la derecha del centro.
var y: float = 0.0              ## Altura (m).
var vy: float = 0.0
var speed: float = 0.0          ## m/s hacia delante de la moto.
var yaw: float = 0.0            ## Ángulo de la moto respecto al camino (rad, + = derecha).
var pitch: float = 0.0          ## rad, + = morro arriba.
var pitch_rate: float = 0.0
var airborne: bool = false
var nitro_active: bool = false
var steer_visual: float = 0.0

var max_speed: float = 20.0
var accel: float = 10.0
var brake: float = 18.0
var turn_rate: float = 1.6
var lean_accel: float = 9.0
var max_spin: float = 9.0
var gravity: float = 19.6

var model: Node3D
var _tilt: Node3D
var _wheels: Array[Node3D] = []
var _rider: Node3D
var _crash_t: float = 0.0


func setup(p_track: Track3D, p_vehicle: VehicleData, stats: VehicleStats) -> void:
	track = p_track
	vehicle = p_vehicle
	max_speed = stats.max_speed * Track3D.SC
	accel = lerpf(7.0, 14.0, vehicle.acceleration) * clampf(max_speed / 20.0, 0.8, 1.6)
	brake = lerpf(14.0, 24.0, clampf(vehicle.brake_power / 120000.0, 0.0, 1.0))
	turn_rate = lerpf(1.2, 1.9, clampf(vehicle.grip, 0.3, 1.5) / 1.5)
	lean_accel = clampf(stats.air_lean_accel, 4.0, 30.0)
	max_spin = clampf(stats.max_spin_speed, 5.0, 14.0)
	gravity = 980.0 * Track3D.SC * track.track.gravity_scale
	_build_model()


func place(p_s: float) -> void:
	s = p_s
	d = 0.0
	y = track.height(s)
	vy = 0.0
	speed = 0.0
	yaw = 0.0
	pitch = atan(track.slope(s))
	pitch_rate = 0.0
	airborne = false
	state = State.ACTIVE
	_crash_t = 0.0
	_tilt.rotation = Vector3.ZERO
	_rider.position = Vector3(0.0, 1.05, 0.15)
	_rider.rotation = Vector3.ZERO
	_sync_transform(0.0)


## Rotación "2D" equivalente (para el detector de piruetas del juego 2D: backflip = negativo).
func rotation_2d() -> float:
	return -pitch


func forward() -> Vector3:
	return Track3D.dir_of(track.heading(s) + yaw)


func _physics_process(delta: float) -> void:
	if track == null:
		return
	if state == State.CRASHED:
		_crash_t += delta
		_tilt.rotation.z = lerpf(_tilt.rotation.z, 1.45, minf(delta * 6.0, 1.0))
		_rider.position = _rider.position.lerp(Vector3(1.6, 0.3, -1.5), minf(delta * 4.0, 1.0))
		_rider.rotation.x = lerpf(_rider.rotation.x, -1.4, minf(delta * 5.0, 1.0))
		speed = move_toward(speed, 0.0, 25.0 * delta)
		_advance(delta)
		_sync_transform(delta)
		return

	var thr := Input.get_action_strength(InputConfig.ACCELERATE) if drive_enabled else 0.0
	var brk := Input.get_action_strength(InputConfig.BRAKE) if drive_enabled else 0.0
	var lean := (Input.get_action_strength(InputConfig.LEAN_BACK) - Input.get_action_strength(InputConfig.LEAN_FORWARD)) if drive_enabled else 0.0
	var steer := -lean   # En el suelo: A (atrás) = izquierda, D (adelante) = derecha.

	if not airborne:
		var top := max_speed * (1.25 if nitro_active else 1.0)
		if thr > 0.0 and speed < top:
			speed += thr * accel * (1.0 - clampf(speed / top, 0.0, 1.0) * 0.85) * delta
		if nitro_active and speed < top:
			speed += 8.0 * delta
		if brk > 0.0:
			if speed > 0.3:
				speed = maxf(speed - brake * brk * delta, 0.0)
			else:
				speed = maxf(speed - 5.0 * brk * delta, -REVERSE_MAX)
		# Cuesta arriba frena, cuesta abajo acelera.
		speed -= gravity * 0.55 * sin(atan(track.slope(s))) * cos(yaw) * delta
		speed -= (0.6 + 0.0025 * speed * absf(speed)) * signf(speed) * delta * (1.0 if thr == 0.0 else 0.4)
		var grip := clampf(1.0 - absf(speed) / (max_speed * 2.2), 0.45, 1.0)
		yaw += steer * turn_rate * grip * delta * clampf(absf(speed) / 3.0, 0.0, 1.0) * signf(speed + 0.01)
		yaw = lerpf(yaw, 0.0, minf(delta * 0.25, 1.0)) if steer == 0.0 else yaw
		yaw = clampf(yaw, -1.25, 1.25)
		pitch = lerp_angle(pitch, atan(track.slope(s) * cos(yaw)), minf(delta * 25.0, 1.0))
		pitch_rate = 0.0
	else:
		pitch_rate += lean * lean_accel * delta
		pitch_rate = clampf(pitch_rate, -max_spin, max_spin)
		if lean == 0.0:
			# Sin tocar nada, la moto sigue su trayectoria (morro hacia donde vuela), como al saltar de verdad.
			pitch_rate = move_toward(pitch_rate, 0.0, 5.0 * delta)
			pitch = lerp_angle(pitch, atan2(vy, maxf(absf(speed), 1.0)), minf(delta * 1.4 * clampf(absf(speed) / 8.0, 0.0, 1.0), 1.0))
		pitch += pitch_rate * delta
	steer_visual = lerpf(steer_visual, steer if not airborne else 0.0, minf(delta * 6.0, 1.0))
	_advance(delta)
	_sync_transform(delta)


func _advance(delta: float) -> void:
	# En el suelo la velocidad va a lo largo de la cuesta: en subidas empinadas avanza menos en horizontal.
	var ang := 0.0 if airborne else atan(track.slope(s))
	var ds := speed * cos(yaw) * cos(ang) * delta
	var dd := speed * sin(yaw) * delta
	s = clampf(s + ds, 0.5, track.length - 0.5)
	d += dd
	var lim := Track3D.ROAD_HALF - 0.55
	if absf(d) > lim:
		d = clampf(d, -lim, lim)
		yaw *= 0.6
		speed *= WALL_SLOW
	var was_air := airborne
	vy -= gravity * delta
	y += vy * delta
	var g := track.height(s)
	# Velocidad vertical del suelo: nunca mayor que la propia velocidad (antes un escalón casi vertical la disparaba al cielo).
	var g_ang := atan(track.slope(s))
	var ground_vy := clampf(speed * cos(yaw) * sin(g_ang), -MAX_LAUNCH, MAX_LAUNCH)
	if y <= g + 0.03:
		if was_air and state == State.ACTIVE:
			var ground_pitch := atan(track.slope(s) * cos(yaw))
			var diff := absf(angle_difference(pitch, ground_pitch))
			if ground_pitch > 0.6 and diff > CRASH_ANGLE:
				# Choca contra una subida muy empinada (el otro lado de un cañón): la rueda engancha el borde y pierde velocidad.
				speed *= 0.55
				pitch = ground_pitch
				landed.emit()
			elif diff > CRASH_ANGLE:
				crash()
			else:
				speed *= lerpf(1.0, 0.8, diff / CRASH_ANGLE)
				pitch = wrapf(pitch, -PI, PI)
				landed.emit()
		y = g
		vy = ground_vy
		airborne = false
		if state == State.ACTIVE and track.in_abyss(s, y):
			crash()
	else:
		# Si el suelo cae más rápido que la gravedad (borde de una rampa o de un cañón), la moto vuela.
		airborne = true
		if state == State.ACTIVE and track.in_abyss(s, y):
			crash()


func crash() -> void:
	if state == State.CRASHED:
		return
	state = State.CRASHED
	airborne = false
	crashed.emit()


func _sync_transform(_delta: float) -> void:
	var hd := track.heading(s) + yaw
	var b := Basis(Vector3.UP, -hd)
	global_transform = Transform3D(b, track.world(s, d, y))
	var roll := -steer_visual * 0.4 * clampf(absf(speed) / maxf(max_speed, 1.0), 0.0, 1.0)
	if state != State.CRASHED:
		_tilt.rotation = Vector3(pitch, 0.0, roll)
	var spin := speed * _delta / 0.36
	for w in _wheels:
		w.rotate_object_local(Vector3.RIGHT, -spin)


# --- Modelo ----------------------------------------------------------------

func _mat(c: Color, metal: float = 0.1, rough: float = 0.5) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.metallic = metal
	m.roughness = rough
	return m


func _part(mesh: Mesh, mat: Material, pos: Vector3, rot: Vector3 = Vector3.ZERO, parent: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	(parent if parent != null else _tilt).add_child(mi)
	return mi


func _box(x: float, yy: float, z: float) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = Vector3(x, yy, z)
	return b


func _build_model() -> void:
	model = Node3D.new()
	model.name = "Model"
	add_child(model)
	_tilt = Node3D.new()
	_tilt.name = "Tilt"
	model.add_child(_tilt)
	var body := _mat(vehicle.color_primary, 0.3, 0.35)
	var dark := _mat(vehicle.color_secondary, 0.4, 0.5)
	var tire := _mat(Color(0.08, 0.08, 0.09), 0.0, 0.9)
	var chrome := _mat(Color(0.8, 0.8, 0.85), 0.9, 0.2)
	# Ruedas (radio 0.36 m) delante (-Z) y detrás (+Z).
	for z in [-0.72, 0.72]:
		var w := Node3D.new()
		w.position = Vector3(0.0, 0.36, z)
		_tilt.add_child(w)
		var t := TorusMesh.new()
		t.inner_radius = 0.24
		t.outer_radius = 0.37
		t.rings = 20
		t.ring_segments = 8
		_part(t, tire, Vector3.ZERO, Vector3(0.0, 0.0, PI / 2.0), w)
		var hub := CylinderMesh.new()
		hub.top_radius = 0.24
		hub.bottom_radius = 0.24
		hub.height = 0.06
		_part(hub, chrome, Vector3.ZERO, Vector3(0.0, 0.0, PI / 2.0), w)
		var spoke := _box(0.04, 0.46, 0.04)
		_part(spoke, dark, Vector3.ZERO, Vector3.ZERO, w)
		_part(spoke, dark, Vector3.ZERO, Vector3(PI / 2.0, 0.0, 0.0), w)
		_wheels.append(w)
	# Chasis.
	_part(_box(0.32, 0.3, 0.9), body, Vector3(0.0, 0.72, -0.05), Vector3(0.18, 0.0, 0.0))     # depósito
	_part(_box(0.28, 0.12, 0.7), dark, Vector3(0.0, 0.86, 0.38), Vector3(-0.08, 0.0, 0.0))    # asiento
	_part(_box(0.26, 0.28, 0.42), dark, Vector3(0.0, 0.5, 0.05))                              # motor
	_part(_box(0.3, 0.08, 0.55), body, Vector3(0.0, 0.62, 0.78), Vector3(-0.35, 0.0, 0.0))    # guardabarros trasero
	_part(_box(0.3, 0.06, 0.45), body, Vector3(0.0, 0.78, -0.82), Vector3(0.2, 0.0, 0.0))     # guardabarros delantero
	_part(_box(0.06, 0.8, 0.06), chrome, Vector3(0.14, 0.72, -0.62), Vector3(-0.38, 0.0, 0.0)) # horquilla
	_part(_box(0.06, 0.8, 0.06), chrome, Vector3(-0.14, 0.72, -0.62), Vector3(-0.38, 0.0, 0.0))
	_part(_box(0.75, 0.05, 0.05), dark, Vector3(0.0, 1.08, -0.5))                             # manillar
	_part(_box(0.08, 0.08, 0.5), chrome, Vector3(0.16, 0.45, 0.45), Vector3(-0.2, 0.0, 0.0))  # escape
	# Piloto.
	_rider = Node3D.new()
	_rider.name = "Rider"
	_rider.position = Vector3(0.0, 1.05, 0.15)
	_tilt.add_child(_rider)
	var suit := _mat(vehicle.color_rider, 0.0, 0.6)
	var torso := CapsuleMesh.new()
	torso.radius = 0.2
	torso.height = 0.75
	_part(torso, suit, Vector3(0.0, 0.3, 0.0), Vector3(-0.45, 0.0, 0.0), _rider)
	var helmet := SphereMesh.new()
	helmet.radius = 0.2
	helmet.height = 0.4
	_part(helmet, body, Vector3(0.0, 0.72, -0.22), Vector3.ZERO, _rider)
	_part(_box(0.3, 0.1, 0.12), _mat(Color(0.1, 0.1, 0.12), 0.6, 0.1), Vector3(0.0, 0.72, -0.4), Vector3.ZERO, _rider)  # visera
	for side in [-1.0, 1.0]:
		var arm := CapsuleMesh.new()
		arm.radius = 0.07
		arm.height = 0.6
		_part(arm, suit, Vector3(0.22 * side, 0.3, -0.38), Vector3(-1.1, 0.0, 0.0), _rider)
		var leg := CapsuleMesh.new()
		leg.radius = 0.09
		leg.height = 0.7
		_part(leg, dark, Vector3(0.22 * side, -0.25, -0.1), Vector3(0.6, 0.0, 0.0), _rider)
