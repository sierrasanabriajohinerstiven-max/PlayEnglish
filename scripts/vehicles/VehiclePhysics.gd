class_name VehiclePhysics
extends Node
## Fuerzas de la moto en cada tick: terreno → suspensión → motor → freno →
## inclinación → resistencia. Nada de esto toca posiciones: todo son fuerzas
## y torques sobre cuerpos rígidos.

const REVERSE_SPEED_FRACTION := 0.3
const REVERSE_TORQUE_FRACTION := 0.5
const MOVING_FORWARD_THRESHOLD := 40.0  ## px/s: por debajo, S pasa a marcha atrás.
const WHEELIE_ACCEL := 45.0           ## rad/s² de cabeceo extra al arrancar a fondo.
const WHEELIE_MAX_ANGLE := 38.0       ## ° a los que el caballito deja de empujar.
const WHEELIE_MIN_THROTTLE := 0.6     ## Por debajo de este gas no se levanta la rueda.
const WHEELIE_SPEED_FRACTION := 0.8   ## Fracción de la velocidad máxima donde el empuje se apaga.
const FRONT_BRAKE_SHARE := 0.4
const REAR_BRAKE_SHARE := 0.6

var stats: VehicleStats
var chassis: Chassis
var rear: Wheel
var front: Wheel
var rear_susp: Suspension
var front_susp: Suspension
var intent: VehicleIntent
var terrains: Dictionary = {}   ## StringName → TerrainData

## Si es false la moto queda "en punto muerto" (cuenta atrás, caída, meta).
var drive_enabled: bool = true
## Si es false el motor no entrega torque (sin combustible).
var engine_running: bool = true

## Tras la meta: el motor se apaga y la moto frena progresivamente hasta parar (sin muro).
var coasting: bool = false
var throttle_smooth: float = 0.0
var forward_speed: float = 0.0
var airborne: bool = false

signal entered_water(speed: float)

const WATER_DRAG := 0.9          ## 1/s de frenado lineal del chasis con las ruedas del todo sumergidas.
const WATER_DRAG_QUAD := 0.0011  ## Resistencia que crece con la velocidad (hidrodinámica): ir rápido cuesta más.
const WATER_ENTRY_TIME := 0.45   ## s de "ola de proa" tras entrar: resistencia extra que se desvanece.
const WATER_ENTRY_DRAG := 1.2    ## Resistencia extra relativa justo al entrar.
const WATER_ENTRY_IMPULSE := 0.05  ## Fracción de la velocidad que se pierde de golpe al chocar con el agua.
const WATER_GRIP_LOSS := 0.4     ## Fracción de agarre que se pierde al ir sumergido.
const WATER_AQUAPLANING := 0.25  ## Pérdida de agarre extra a gran velocidad (la rueda patina sobre el agua).
const WATER_BUOYANCY := 0.22     ## Fracción del peso de la rueda que el agua sostiene al sumergirla del todo.

## Consulta del agua: (centro_rueda, radio) → px sumergidos. La pone quien conoce la pista.
var water_query: Callable = Callable()

var _default_terrain: TerrainData = TerrainData.new()
var _was_in_water: bool = false
var _entry_wave: float = 0.0   ## 1 al entrar en el agua, baja a 0.


func setup(p_stats: VehicleStats, p_chassis: Chassis, p_rear: Wheel, p_front: Wheel,
		p_rear_susp: Suspension, p_front_susp: Suspension, p_intent: VehicleIntent, p_terrains: Dictionary) -> void:
	stats = p_stats
	chassis = p_chassis
	rear = p_rear
	front = p_front
	rear_susp = p_rear_susp
	front_susp = p_front_susp
	intent = p_intent
	terrains = p_terrains


func reset_state() -> void:
	coasting = false
	throttle_smooth = 0.0
	forward_speed = 0.0
	rear_susp.compression = 0.0
	front_susp.compression = 0.0


func _physics_process(delta: float) -> void:
	if stats == null or chassis == null:
		return
	var forward := Vector2.RIGHT.rotated(chassis.rotation)
	forward_speed = chassis.linear_velocity.dot(forward)
	airborne = not (rear.grounded or front.grounded or chassis.body_contact)

	var rear_terrain := _terrain_for(rear)
	var front_terrain := _terrain_for(front)
	_apply_terrain(rear, rear_terrain)
	_apply_terrain(front, front_terrain)

	_water(rear)
	_water(front)
	_water_drag(delta)
	rear_susp.update()
	front_susp.update()
	# En el aire el giro apenas se amortigua (permite dar vueltas); al tocar suelo vuelve el valor normal.
	var flying := airborne and minf(rear.air_time, front.air_time) > AIR_DAMP_DELAY
	chassis.angular_damp = AIR_ANGULAR_DAMP if flying else stats.chassis_angular_damp

	if drive_enabled:
		_engine(delta, rear_terrain)
		_brakes(delta)
		_lean()
	elif coasting:
		_coast_brake(delta)
	_drag()


func _water(wheel: Wheel) -> void:
	var depth := 0.0
	if water_query.is_valid():
		depth = float(water_query.call(wheel.global_position, wheel.radius))
	wheel.submerge = clampf(depth / (wheel.radius * 2.0), 0.0, 1.0)
	wheel.in_water = depth > 2.0
	if wheel.in_water:
		var speed := chassis.linear_velocity.length()
		var loss := WATER_GRIP_LOSS + WATER_AQUAPLANING * clampf(speed / 700.0, 0.0, 1.0)
		wheel.scale_friction(1.0 - loss * wheel.submerge)
		wheel.angular_damp += wheel.submerge * 3.0
		# El agua sostiene parte del peso de la rueda (empuje).
		wheel.apply_central_force(Vector2(0.0, -wheel.mass * 980.0 * WATER_BUOYANCY * wheel.submerge))


func _water_drag(delta: float) -> void:
	var frac := (rear.submerge + front.submerge) * 0.5
	var now_in := rear.in_water or front.in_water
	if now_in and not _was_in_water:
		var v := chassis.linear_velocity
		entered_water.emit(v.length())
		# Choque con el agua: pérdida brusca de velocidad y una ola de proa que decae.
		chassis.apply_central_impulse(-v * stats.chassis_mass * WATER_ENTRY_IMPULSE)
		_entry_wave = 1.0
	_was_in_water = now_in
	_entry_wave = maxf(0.0, _entry_wave - delta / WATER_ENTRY_TIME)
	if frac > 0.0:
		var vel := chassis.linear_velocity
		var k := (WATER_DRAG + WATER_DRAG_QUAD * vel.length()) * (1.0 + WATER_ENTRY_DRAG * _entry_wave)
		chassis.apply_central_force(-vel * stats.chassis_mass * k * frac)


func _terrain_for(wheel: Wheel) -> TerrainData:
	return terrains.get(wheel.terrain_id, _default_terrain)


func _apply_terrain(wheel: Wheel, terrain: TerrainData) -> void:
	wheel.set_friction(stats.tire_grip * terrain.grip)
	wheel.set_bounce(terrain.bounce)
	var resistance := terrain.rolling_resistance if wheel.grounded else 0.0
	resistance *= 1.0 - 0.5 * stats.loose_traction
	wheel.angular_damp = 0.1 + resistance * 3.0


func _engine(delta: float, terrain: TerrainData) -> void:
	var w := rear.angular_velocity
	var w_max := stats.max_wheel_omega()
	var target := intent.throttle if engine_running else 0.0
	throttle_smooth = move_toward(throttle_smooth, target, stats.throttle_response * delta)

	var torque := 0.0
	if throttle_smooth > 0.001:
		var x := clampf(w / w_max, 0.0, 1.0)
		var curve := 1.0 - pow(x, stats.power_shape)
		var efficiency := lerpf(terrain.drive_efficiency, 1.0, stats.loose_traction) if rear.grounded else 1.0
		torque = stats.engine_torque * throttle_smooth * curve * efficiency
	elif intent.brake > 0.0 and forward_speed < MOVING_FORWARD_THRESHOLD and engine_running:
		# Marcha atrás: torque limitado y velocidad máxima reducida.
		var x := clampf(-w / (w_max * REVERSE_SPEED_FRACTION), 0.0, 1.0)
		torque = -stats.engine_torque * REVERSE_TORQUE_FRACTION * intent.brake * (1.0 - x * x)
	if torque != 0.0:
		rear.apply_torque(torque)
		chassis.apply_torque(-torque * stats.reaction_factor)
	_wheelie()


func _wheelie() -> void:
	if throttle_smooth < WHEELIE_MIN_THROTTLE or not rear.grounded:
		return
	var pitch_up := clampf(-chassis.rotation / deg_to_rad(WHEELIE_MAX_ANGLE), 0.0, 1.0)
	var launch := 1.0 - clampf(forward_speed / (stats.max_wheel_omega() * rear.radius * WHEELIE_SPEED_FRACTION), 0.0, 1.0)
	var power := (throttle_smooth - WHEELIE_MIN_THROTTLE) / (1.0 - WHEELIE_MIN_THROTTLE)
	chassis.apply_torque(-stats.chassis_inertia * WHEELIE_ACCEL * power * launch * (1.0 - pitch_up))


func _brakes(delta: float) -> void:
	if intent.brake <= 0.0 or forward_speed < MOVING_FORWARD_THRESHOLD:
		return
	_brake_wheel(rear, REAR_BRAKE_SHARE, delta)
	_brake_wheel(front, FRONT_BRAKE_SHARE, delta)


## Frenado suave tras la meta: ~45 % del freno, en ambas ruedas, hasta detenerse.
func _coast_brake(delta: float) -> void:
	var saved := intent.brake
	intent.brake = 0.45
	_brake_wheel(rear, REAR_BRAKE_SHARE, delta)
	_brake_wheel(front, FRONT_BRAKE_SHARE, delta)
	intent.brake = saved


func _brake_wheel(wheel: Wheel, share: float, delta: float) -> void:
	var w := wheel.angular_velocity
	if absf(w) < 0.01:
		return
	# Nunca frenar más de lo necesario para detener la rueda en este tick.
	var max_t := absf(w) * stats.wheel_inertia() / delta
	var t := minf(stats.brake_torque * share * intent.brake, max_t)
	wheel.apply_torque(-signf(w) * t)
	chassis.apply_torque(signf(w) * t * stats.reaction_factor)


## Piruetas: en el aire la moto gira con más fuerza, hasta más velocidad y casi sin frenarse sola.
const AIR_LEAN_BOOST := 1.8
const AIR_SPIN_BOOST := 1.1
const AIR_ANGULAR_DAMP := 0.04
const AIR_DAMP_DELAY := 0.1   ## s en el aire antes de soltar la amortiguación de giro.


func _lean() -> void:
	if absf(intent.lean) < 0.01:
		return
	var grounded_any := rear.grounded or front.grounded
	var accel := stats.ground_lean_accel if grounded_any else stats.air_lean_accel * AIR_LEAN_BOOST
	var max_spin := stats.max_spin_speed * (1.0 if grounded_any else AIR_SPIN_BOOST)
	var spin := chassis.angular_velocity * signf(intent.lean)
	var headroom := 1.0 - clampf(spin / max_spin, 0.0, 1.0)
	chassis.apply_torque(intent.lean * accel * stats.chassis_inertia * headroom)


func _drag() -> void:
	var v := chassis.linear_velocity
	var speed := v.length()
	if speed > 1.0:
		chassis.apply_central_force(-v * speed * stats.drag * stats.chassis_mass)
