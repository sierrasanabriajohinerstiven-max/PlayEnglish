class_name VerletRig
extends RefCounted
## Física de la moto por partículas: integración de Verlet y restricciones de posición.
## Chasis (marco rígido de 6 puntos), dos ruedas con suspensión de muelle sobre un eje, y un piloto
## de dos partículas (cadera y hombro) que se mueve con inercia. El terreno es una función
## (x, y) → altura, normal e id de superficie, evaluada con curvas de Hermite.

enum P { REAR, FRONT, A, B, O, HB, SEAT, PEG, ASS, SHO }
const COUNT := 10
const FRAME: Array[int] = [P.A, P.B, P.O, P.HB, P.SEAT, P.PEG]
const BODY: Array[int] = [P.A, P.B, P.O, P.HB, P.SEAT, P.PEG, P.ASS, P.SHO]
const GROUP: Array[int] = [P.A, P.B, P.O, P.HB, P.SEAT, P.PEG, P.ASS, P.SHO, P.REAR, P.FRONT]   ## Todo lo que empuja o gira como un solo cuerpo.
const ITERATIONS := 8
const TORQUE_RESPONSE := 0.55   ## Ajuste fino: cuánto de cada torque llega al giro del cuerpo.
const LEAN_RATE := 3.0       ## 1/s a la que el piloto cambia de postura.
const TRACTION_PITCH := 1.0   ## Cuánto del torque de la fuerza de tracción levanta el morro.
const FRAME_RADIUS := 11.0
const RIDER_RADIUS := 13.0
const TORSO := 40.0
const ARM := 46.0

var stats: VehicleStats
var chassis: Chassis
var rear: Wheel
var front: Wheel
var gravity_scale: float = 1.0

## (x, y_previa) → [y_suelo, normal, id]. La pone quien conoce la pista.
var surface_query: Callable = Callable()

var pos: Array[Vector2] = []
var old: Array[Vector2] = []
var mass: Array[float] = []
var local: Array[Vector2] = []     ## Posición de cada partícula en el sistema del chasis.
var accel: Array[Vector2] = []     ## Fuerzas acumuladas del tick (px/s² × masa).

var rear_axis: Vector2
var front_axis: Vector2
var travel: float = 0.0
var rear_compression: float = 0.0
var front_compression: float = 0.0
var rear_omega: float = 0.0
var front_omega: float = 0.0
var rear_angle: float = 0.0
var front_angle: float = 0.0
var rider_lean: float = 0.0            ## -1 (atrás) .. 1 (adelante): lo que se ve del piloto.
var rider_crouch: float = 0.0
var intent: VehicleIntent

var _pairs: Array[Array] = []
var _ab_angle: float = 0.0
var _rear_torque: float = 0.0
var _front_torque: float = 0.0
var _body_mass: float = 1.0
var _group_mass: float = 1.0
var _inertia_scale: float = 1.0
var _rear_load: float = 0.0
var _front_load: float = 0.0
var _rear_n: Vector2 = Vector2.UP
var _front_n: Vector2 = Vector2.UP
var _spring_rear: float = 0.0
var _spring_front: float = 0.0
var _dt: float = 1.0 / 120.0
var lean_gain: float = 0.55
var _lean_cmd: float = 0.0   ## Inclinación del piloto suavizada: el cuerpo no se mueve de golpe.
var dbg_rear: Array = []
var dbg_tq: Dictionary = {}
var last_tq: Dictionary = {}


func setup(p_stats: VehicleStats, p_chassis: Chassis, p_rear: Wheel, p_front: Wheel, p_intent: VehicleIntent) -> void:
	stats = p_stats
	chassis = p_chassis
	rear = p_rear
	front = p_front
	intent = p_intent
	rear_axis = Motorcycle.REAR_AXIS.normalized()
	front_axis = Motorcycle.FRONT_AXIS.normalized()
	travel = stats.susp_travel
	var a_loc := Motorcycle.rear_anchor_local(stats)
	var b_loc := Motorcycle.front_anchor_local(stats)
	local.resize(COUNT)
	local[P.A] = a_loc
	local[P.B] = b_loc
	local[P.O] = Vector2.ZERO
	local[P.HB] = Vector2(stats.wheelbase * 0.3, -50.0)
	local[P.SEAT] = Vector2(-stats.wheelbase * 0.12, -24.0)
	local[P.PEG] = Vector2(-4.0, 12.0)
	local[P.ASS] = Vector2(-stats.wheelbase * 0.14, -34.0)
	local[P.SHO] = local[P.ASS] + Vector2(6.0, -TORSO)
	local[P.REAR] = Motorcycle.rear_wheel_local(stats, 1.0 - Motorcycle.START_TRAVEL_FRACTION)
	local[P.FRONT] = Motorcycle.front_wheel_local(stats, 1.0 - Motorcycle.START_TRAVEL_FRACTION)
	_ab_angle = (b_loc - a_loc).angle()
	mass.resize(COUNT)
	var m := stats.chassis_mass
	mass[P.A] = m * 0.16
	mass[P.B] = m * 0.16
	mass[P.O] = m * 0.26
	mass[P.HB] = m * 0.06
	mass[P.SEAT] = m * 0.06
	mass[P.PEG] = m * 0.06
	mass[P.ASS] = m * 0.14
	mass[P.SHO] = m * 0.10
	mass[P.REAR] = stats.wheel_mass
	mass[P.FRONT] = stats.wheel_mass
	_body_mass = 0.0
	for i in BODY:
		_body_mass += mass[i]
	_group_mass = _body_mass + mass[P.REAR] + mass[P.FRONT]
	pos.resize(COUNT)
	old.resize(COUNT)
	accel.resize(COUNT)
	for i in COUNT:
		pos[i] = Vector2.ZERO
		old[i] = Vector2.ZERO
		accel[i] = Vector2.ZERO
	_pairs.clear()
	for i in range(FRAME.size()):
		for j in range(i + 1, FRAME.size()):
			_pairs.append([FRAME[i], FRAME[j], local[FRAME[i]].distance_to(local[FRAME[j]])])
	_inertia_scale = _group_inertia() / maxf(stats.chassis_inertia, 1.0)


## Coloca la moto con el chasis en `xf`, sin velocidad.
func place(xf: Transform2D) -> void:
	for i in COUNT:
		pos[i] = xf * local[i]
		old[i] = pos[i]
		accel[i] = Vector2.ZERO
	rear_omega = 0.0
	front_omega = 0.0
	_rear_torque = 0.0
	_front_torque = 0.0
	rear_compression = 1.0 - Motorcycle.START_TRAVEL_FRACTION
	front_compression = 1.0 - Motorcycle.START_TRAVEL_FRACTION
	rider_lean = 0.0
	rider_crouch = 0.0
	_mirror(1.0 / 120.0)


# --- Fuerzas que aplica VehiclePhysics ---

func push_body(force: Vector2) -> void:
	for i in GROUP:
		accel[i] += force * (mass[i] / _group_mass)


func push_wheel(is_rear: bool, force: Vector2) -> void:
	accel[P.REAR if is_rear else P.FRONT] += force


func impulse_body(imp: Vector2) -> void:
	var dv := imp / _group_mass
	for i in GROUP:
		old[i] -= dv * _dt


## Torque sobre el marco y el piloto en torno a su centro de masa (positivo = giro horario en pantalla).
func torque_body(tau: float) -> void:
	var st := get_stack()
	var who := String(st[1]["function"]) if st.size() > 1 else "?"
	dbg_tq[who] = float(dbg_tq.get(who, 0.0)) + tau / maxf(stats.chassis_inertia, 1.0)
	var com := Vector2.ZERO
	for i in GROUP:
		com += pos[i] * mass[i]
	com /= _group_mass
	var alpha := tau / maxf(stats.chassis_inertia, 1.0) * TORQUE_RESPONSE
	for i in GROUP:
		var r := pos[i] - com
		accel[i] += Vector2(-r.y, r.x) * alpha * mass[i]


func spin_wheel(is_rear: bool, tau: float) -> void:
	if is_rear:
		_rear_torque += tau
	else:
		_front_torque += tau


# --- Estado ---

func body_com() -> Vector2:
	var c := Vector2.ZERO
	for i in BODY:
		c += pos[i] * mass[i]
	return c / _body_mass


func body_velocity(dt: float) -> Vector2:
	var v := Vector2.ZERO
	for i in BODY:
		v += (pos[i] - old[i]) * mass[i]
	return v / _body_mass / dt


func body_omega(dt: float) -> float:
	var com := body_com()
	var vcm := body_velocity(dt)
	var l := 0.0
	var inertia := 0.0
	for i in BODY:
		var r := pos[i] - com
		var v := (pos[i] - old[i]) / dt - vcm
		l += mass[i] * (r.x * v.y - r.y * v.x)
		inertia += mass[i] * r.length_squared()
	return l / maxf(inertia, 0.0001)


func frame_rotation() -> float:
	return (pos[P.B] - pos[P.A]).angle() - _ab_angle


func _group_inertia() -> float:
	var com := Vector2.ZERO
	for i in BODY:
		com += local[i] * mass[i]
	com /= _body_mass
	var inertia := 0.0
	for i in BODY:
		inertia += mass[i] * (local[i] - com).length_squared()
	return inertia


# --- Paso ---

func step(dt: float) -> void:
	_dt = dt
	last_tq = dbg_tq.duplicate()
	dbg_tq.clear()
	_lean_cmd = move_toward(_lean_cmd, clampf(intent.lean, -1.0, 1.0), LEAN_RATE * dt)
	_apply_springs()
	var grav := Vector2(0.0, 980.0 * gravity_scale)
	for i in COUNT:
		var a: Vector2 = accel[i] / mass[i] + grav
		var v: Vector2 = pos[i] - old[i]
		old[i] = pos[i]
		pos[i] += v + a * dt * dt
		accel[i] = Vector2.ZERO
	_angular_damping(dt)
	for _k in ITERATIONS:
		_solve_frame()
		_solve_wheel_axes()
		_solve_rider()
		_solve_contacts()
	_wheel_dynamics(dt)
	_rider_pose()
	_mirror(dt)


func _basis() -> Transform2D:
	return Transform2D(frame_rotation(), Vector2.ZERO)


func _apply_springs() -> void:
	var rot := frame_rotation()
	var ra := rear_axis.rotated(rot)
	var fa := front_axis.rotated(rot)
	_spring_rear = _spring(P.REAR, P.A, ra)
	_spring_front = _spring(P.FRONT, P.B, fa)


## Muelle y amortiguador asimétrico entre la rueda y su anclaje; devuelve la fuerza (>0 = empuja la rueda).
func _spring(w: int, anchor: int, axis: Vector2) -> float:
	var d := (pos[w] - pos[anchor]).dot(axis)
	var v_ext := ((pos[w] - old[w]) - (pos[anchor] - old[anchor])).dot(axis) / _dt
	var damping := stats.susp_rebound if v_ext > 0.0 else stats.susp_compression
	var f := stats.susp_stiffness * (travel - d) - damping * v_ext
	var stop_zone := travel * 0.12
	if d < stop_zone:
		f += stats.susp_stiffness * 6.0 * (stop_zone - d)
	var f_max := stats.susp_stiffness * travel * 6.0
	f = clampf(f, -f_max, f_max)
	accel[w] += axis * f
	accel[anchor] -= axis * f
	return f


func _angular_damping(dt: float) -> void:
	var damp := chassis.angular_damp
	if damp <= 0.0:
		return
	var w := body_omega(dt)
	var dw := w * minf(damp * dt, 0.9)
	var com := body_com()
	for i in BODY:
		var r := pos[i] - com
		old[i] += Vector2(-r.y, r.x) * dw * dt


func _solve_frame() -> void:
	for pr in _pairs:
		var i: int = pr[0]
		var j: int = pr[1]
		var rest: float = pr[2]
		var d := pos[j] - pos[i]
		var len := d.length()
		if len < 0.0001:
			continue
		var diff := (len - rest) / len
		var wi := 1.0 / mass[i]
		var wj := 1.0 / mass[j]
		var s := diff / (wi + wj)
		pos[i] += d * (s * wi)
		pos[j] -= d * (s * wj)


func _solve_wheel_axes() -> void:
	var rot := frame_rotation()
	_axis_constraint(P.REAR, P.A, rear_axis.rotated(rot))
	_axis_constraint(P.FRONT, P.B, front_axis.rotated(rot))


func _axis_constraint(w: int, anchor: int, axis: Vector2) -> void:
	var rel := pos[w] - pos[anchor]
	var d := rel.dot(axis)
	var target_d := clampf(d, 0.0, travel)
	var target := pos[anchor] + axis * target_d
	var corr := target - pos[w]
	if corr.length_squared() < 0.000001:
		return
	var ww := 1.0 / mass[w]
	var wa := 1.0 / mass[anchor]
	pos[w] += corr * (ww / (ww + wa))
	pos[anchor] -= corr * (wa / (ww + wa))


func _solve_rider() -> void:
	var rot := frame_rotation()
	var seat_target := pos[P.SEAT] + (local[P.ASS] - local[P.SEAT]).rotated(rot)
	_pull(P.ASS, seat_target, 0.12, P.SEAT)
	# Torso: largo fijo; la inclinación objetivo la fija el piloto con el peso.
	var torso_dir := Vector2(sin(_torso_angle()), -cos(_torso_angle())).rotated(rot)
	_pull(P.SHO, pos[P.ASS] + torso_dir * _torso_len(), 0.1, P.ASS)
	_keep_distance(P.ASS, P.SHO, _torso_len())
	# Brazos: los hombros no pueden alejarse más de un brazo del manubrio.
	var d := pos[P.SHO] - pos[P.HB]
	var len := d.length()
	if len > ARM + 14.0:
		var corr := d * ((len - ARM - 14.0) / len)
		var w_s := 1.0 / mass[P.SHO]
		var w_h := 1.0 / mass[P.HB]
		pos[P.SHO] -= corr * (w_s / (w_s + w_h))
		pos[P.HB] += corr * (w_h / (w_s + w_h))


func _torso_angle() -> float:
	# Neutro un poco hacia delante; inclinarse mueve el torso 0.55 rad atrás o adelante.
	return 0.14 + _lean_cmd * lean_gain


func _torso_len() -> float:
	return TORSO * (1.0 - 0.28 * rider_crouch)


func _pull(i: int, target: Vector2, k: float, partner: int) -> void:
	var corr := (target - pos[i]) * k
	var wi := 1.0 / mass[i]
	var wp := 1.0 / mass[partner]
	pos[i] += corr * (wi / (wi + wp))
	pos[partner] -= corr * (wp / (wi + wp))


func _keep_distance(i: int, j: int, rest: float) -> void:
	var d := pos[j] - pos[i]
	var len := d.length()
	if len < 0.0001:
		return
	var diff := (len - rest) / len
	var wi := 1.0 / mass[i]
	var wj := 1.0 / mass[j]
	var s := diff / (wi + wj)
	pos[i] += d * (s * wi)
	pos[j] -= d * (s * wj)


## Superficie bajo (x, y): [y, normal, id].
func ground(x: float, y: float) -> Array:
	if surface_query.is_valid():
		return surface_query.call(x, y)
	return [0.0, Vector2.UP, &"dirt"]


func _solve_contacts() -> void:
	# Ruedas: el centro no puede entrar a menos de un radio del suelo.
	_rear_n = _wheel_contact(P.REAR, rear)
	_front_n = _wheel_contact(P.FRONT, front)
	# Marco y piloto: puntos con radio; tocar el suelo es contacto de carrocería o del piloto.
	chassis.body_contact = false
	chassis.rider_hit = false
	for i in FRAME:
		if _point_contact(i, FRAME_RADIUS):
			chassis.body_contact = true
	for i in [P.ASS, P.SHO]:
		if _point_contact(i, RIDER_RADIUS):
			chassis.rider_hit = true


func _wheel_contact(idx: int, wheel: Wheel) -> Vector2:
	var s := ground(pos[idx].x, old[idx].y + wheel.radius)
	var n: Vector2 = s[1]
	var surf := Vector2(pos[idx].x, float(s[0]))
	var dist := (pos[idx] - surf).dot(n)
	wheel.contact_gap = dist - wheel.radius
	if dist < wheel.radius:
		var push := n * (wheel.radius - dist)
		var vb := pos[idx] - old[idx]
		pos[idx] += push
		var vn := vb.dot(n)
		if vn < 0.0:
			old[idx] = pos[idx] - (vb - n * vn)
		wheel.contact_n = n
		wheel.contact_id = s[2]
		return n
	wheel.contact_n = n
	wheel.contact_id = s[2]
	return n


func _point_contact(i: int, radius: float) -> bool:
	var s := ground(pos[i].x, old[i].y + radius)
	var n: Vector2 = s[1]
	var surf := Vector2(pos[i].x, float(s[0]))
	var dist := (pos[i] - surf).dot(n)
	if dist < radius:
		var vb := pos[i] - old[i]
		pos[i] += n * (radius - dist)
		var vn := vb.dot(n)
		if vn < 0.0:
			old[i] = pos[i] - (vb - n * vn)
		return true
	return false


## Rueda: fricción de Coulomb con el suelo y giro. La fuerza de agarre se limita por la carga del muelle.
func _wheel_dynamics(dt: float) -> void:
	_one_wheel(P.REAR, rear, true, dt)
	_one_wheel(P.FRONT, front, false, dt)
	rear_compression = _compression(P.REAR, P.A, rear_axis)
	front_compression = _compression(P.FRONT, P.B, front_axis)


func _compression(w: int, anchor: int, axis: Vector2) -> float:
	var d := (pos[w] - pos[anchor]).dot(axis.rotated(frame_rotation()))
	return clampf(1.0 - d / maxf(travel, 1.0), 0.0, 1.0)


func _one_wheel(idx: int, wheel: Wheel, is_rear: bool, dt: float) -> void:
	var omega := rear_omega if is_rear else front_omega
	var torque := _rear_torque if is_rear else _front_torque
	var inertia := stats.wheel_inertia()
	omega += torque / inertia * dt
	if is_rear:
		_rear_torque = 0.0
	else:
		_front_torque = 0.0
	omega *= 1.0 - minf(wheel.angular_damp * dt, 0.5)
	var touching := wheel.contact_gap < 1.5
	wheel.set_touch(touching, dt)
	if touching:
		var n := wheel.contact_n
		var t := Vector2(n.y, -n.x)        # tangente hacia +x
		if t.x < 0.0:
			t = -t
		var v := (pos[idx] - old[idx]) / dt
		var u := v.dot(t) - omega * wheel.radius
		var spring_f := _spring_rear if is_rear else _spring_front
		var load := maxf(spring_f * -(rear_axis if is_rear else front_axis).rotated(frame_rotation()).dot(n), 0.0) + mass[idx] * 980.0 * gravity_scale
		var mu := wheel.friction
		var m_eff := _body_mass * 0.5 + mass[idx]
		var j := -u / (1.0 / m_eff + wheel.radius * wheel.radius / inertia)
		var j_max := mu * load * dt
		j = clampf(j, -j_max, j_max)
		omega -= j * wheel.radius / inertia
		_group_impulse(t * j, dt, idx)
		if is_rear:
			dbg_rear = [j / dt, load, u, j_max / dt]
		# La fuerza de tracción actúa por debajo del centro de masa: levanta el morro al acelerar y lo baja al frenar.
		var h := (pos[idx].y + wheel.radius) - body_com().y
		torque_body(-(j / dt) * h * TRACTION_PITCH * (0.2 if intent.lean < -0.5 else (0.3 if intent.lean > 0.3 else 1.0)))
	if is_rear:
		rear_omega = omega
		rear_angle = wrapf(rear_angle + omega * dt, -PI, PI)
	else:
		front_omega = omega
		front_angle = wrapf(front_angle + omega * dt, -PI, PI)


## La fuerza de la rueda con el suelo empuja a toda la moto (marco, piloto y rueda).
func _group_impulse(imp: Vector2, dt: float, wheel_idx: int) -> void:
	var total := _body_mass + mass[wheel_idx]
	var dv := imp / total
	for i in BODY:
		old[i] -= dv * dt
	old[wheel_idx] -= dv * dt


func _rider_pose() -> void:
	var rot := frame_rotation()
	var rel := (pos[P.SHO] - pos[P.ASS]).rotated(-rot)
	rider_lean = clampf(rel.x / TORSO, -1.0, 1.0)
	var spring := (rear_compression + front_compression) * 0.5
	rider_crouch = lerpf(rider_crouch, clampf((spring - 0.3) * 2.6, 0.0, 1.0), 0.2)


## Copia el estado a los nodos que ven el resto del juego y los efectos.
func _mirror(dt: float) -> void:
	var rot := frame_rotation()
	var o_pos := pos[P.O]
	chassis.set_state_from_rig(Transform2D(rot, o_pos), body_velocity(dt), body_omega(dt))
	rear.set_state_from_rig(Transform2D(rear_angle, pos[P.REAR]), (pos[P.REAR] - old[P.REAR]) / dt, rear_omega)
	front.set_state_from_rig(Transform2D(front_angle, pos[P.FRONT]), (pos[P.FRONT] - old[P.FRONT]) / dt, front_omega)


## Recorta la velocidad angular del cuerpo (tras una caída, para que no gire sin control).
func limit_spin(max_w: float) -> void:
	var w := body_omega(_dt)
	if absf(w) <= max_w:
		return
	var dw := w - clampf(w, -max_w, max_w)
	var com := body_com()
	for i in BODY:
		var r := pos[i] - com
		old[i] += Vector2(-r.y, r.x) * dw * _dt


## Servo de giro: cambia la velocidad angular de todo el cuerpo en torno a su centro de masa, sin empujarlo (dw > 0 = morro arriba).
func spin_about_rear(dw: float) -> void:
	var pivot := Vector2.ZERO
	for i in GROUP:
		pivot += pos[i] * mass[i]
	pivot /= _group_mass
	for i in GROUP:
		var r := pos[i] - pivot
		old[i] += Vector2(-r.y, r.x) * dw * _dt


func nose_up_rate() -> float:
	return -body_omega(_dt)


## Mueve toda la moto sin cambiar su velocidad (cuando la pista da la vuelta).
func shift(offset: Vector2) -> void:
	for i in COUNT:
		pos[i] += offset
		old[i] += offset
	_mirror(_dt)
