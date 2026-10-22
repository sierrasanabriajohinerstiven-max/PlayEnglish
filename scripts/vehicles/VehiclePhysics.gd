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
const SLOPE_GRIP_BONUS := 0.3         ## Empuje extra con el morro arriba subiendo o abajo bajando.
const SLOPE_MIN := 0.12               ## rad: pendiente mínima para que cuente.
const WHEELIE_SLOPE_BOOST := 1.6      ## El caballito sube más rápido en una cuesta.
const AIR_FLIP_BOOST := 1.0           ## Acelerar en el aire hace girar el chasis con más fuerza.
const ACCEL_LOW_BOOST := 1.1          ## Empuje extra al arrancar (a pocas vueltas); la velocidad máxima no cambia.
const LAUNCH_PUSH := 650.0            ## px/s² de empuje directo al arrancar: no levanta el morro como el torque de la rueda.
const LAUNCH_PUSH_END := 0.92         ## Fracción de la velocidad máxima a la que el empuje directo se apaga.
const HILL_PUSH := 420.0              ## px/s² de empuje directo al subir una cuesta empinada.
const HILL_ASSIST := 1.2              ## Empuje extra al subir: a más pendiente, más fuerza, para no perder velocidad.
const COM_SHIFT := 10.0               ## px que se mueve el centro de gravedad al inclinar al piloto.
const COM_SHIFT_SPEED := 70.0         ## px/s a los que se mueve.
const WEIGHT_GRIP := 0.3              ## Agarre extra de la rueda que carga más peso.
const WEIGHT_PUSH := 0.12             ## Empuje extra con el peso atrás al acelerar.
const WHEELIE_LIMIT_START := 48.0    ## ° a partir de los que el motor empieza a aflojar con el morro arriba en el suelo.
const HOLD_ANGLE := 44.0           ## ° del caballito sostenido (gas a fondo e inclinarse atrás).
const HOLD_LIMIT := 54.0           ## ° a los que el motor afloja si se mantiene el caballito.
const HOLD_AIR_GRACE := 1.5          ## s en el aire (un bache) en que el caballito sigue sostenido; después manda el truco.
const HOLD_RATE_GAIN := 9.0     ## 1/s: velocidad de giro que pide el servo por radián de error.
const HOLD_RATE_MAX := 5.0      ## rad/s máximos de giro del servo.
const STOPPIE_ANGLE := 30.0       ## ° del morro hacia abajo al levantar la rueda trasera.
const STOPPIE_MIN_SPEED := 150.0
const LOOP_LIMIT := 58.0         ## ° máximos del morro con la rueda trasera en el suelo.
const HOLD_ACCEL := 320.0        ## rad/s² máximos de cambio del servo.
const WHEELIE_LIMIT_RANGE := 22.0     ## ° hasta cortar el empuje por completo.
const LANDING_MIN_AIR := 0.25         ## s en el aire para que el aterrizaje cuente.
const LANDING_BOOST_TIME := 1.8       ## s que dura el torque extra tras aterrizar.
const LANDING_BOOST := 0.0            ## Torque extra al aterrizar (se desvanece con el tiempo).
const LANDING_GRIP := 0.25            ## Agarre extra de la rueda trasera tras aterrizar.
const LANDING_KICK := 0.0            ## px/s de empujón hacia adelante al tocar suelo acelerando.
const FRONT_BRAKE_SHARE := 0.4
const REAR_BRAKE_SHARE := 0.6
const BRAKE_BOOST := 1.5            ## Frenos algo más fuertes para acompañar la mayor aceleración.

var stats: VehicleStats
var chassis: Chassis
var rear: Wheel
var front: Wheel
var rear_susp: Suspension
var front_susp: Suspension
var rig: VerletRig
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
var gravity_scale: float = 1.0   ## Gravedad del mapa: con poca, la moto levanta menos la rueda.
var holding_wheelie: bool = false
var holding_stoppie: bool = false
var dbg_hold: Array = []
var wind: float = 0.0         ## px/s² de viento sobre la moto (negativo = en contra).
var fuel_drain: float = 0.0   ## Fracción de tanque por segundo a todo gas (0 = sin gasolina).
var fuel: float = 1.0
var _wind_time: float = 0.0
var _com_shift: float = 0.0    ## Desplazamiento del centro de gravedad: negativo = peso atrás, positivo = adelante.
var _air_time: float = 0.0     ## s seguidos en el aire.
var _landing_boost: float = 0.0   ## s restantes de torque extra tras un aterrizaje.


func setup(p_stats: VehicleStats, p_chassis: Chassis, p_rear: Wheel, p_front: Wheel,
		p_rear_susp: Suspension, p_front_susp: Suspension, p_intent: VehicleIntent, p_terrains: Dictionary, p_rig: VerletRig = null) -> void:
	rig = p_rig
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
	_com_shift = 0.0
	refuel()
	_air_time = 0.0
	_landing_boost = 0.0
	_pump_time = 0.0


func refuel() -> void:
	fuel = 1.0
	if fuel_drain > 0.0:
		engine_running = true


func _physics_process(delta: float) -> void:
	if stats == null or chassis == null:
		return
	_hazards(delta)
	var forward := Vector2.RIGHT.rotated(chassis.rotation)
	forward_speed = chassis.linear_velocity.dot(forward)
	airborne = not (rear.grounded or front.grounded or chassis.body_contact)

	_landing(delta, forward)
	var rear_terrain := _terrain_for(rear)
	var front_terrain := _terrain_for(front)
	_weight_shift(delta)
	_apply_terrain(rear, rear_terrain, (1.0 + WEIGHT_GRIP * _weight_back()) * (1.0 + LANDING_GRIP * _landing_frac()))
	_apply_terrain(front, front_terrain, 1.0 + WEIGHT_GRIP * _weight_front())

	_water(rear)
	_water(front)
	_water_drag(delta)
	# En el aire el giro apenas se amortigua (permite dar vueltas); al tocar suelo vuelve el valor normal.
	var flying := airborne and minf(rear.air_time, front.air_time) > AIR_DAMP_DELAY
	var released := absf(intent.lean) < 0.01 and minf(rear.air_time, front.air_time) > AIR_RELEASE_GRACE
	chassis.angular_damp = (AIR_RELEASE_DRAG if released else AIR_ANGULAR_DAMP) if flying else stats.chassis_angular_damp

	if drive_enabled:
		_engine(delta, rear_terrain)
		_brakes(delta)
		_lean()
	elif coasting:
		_coast_brake(delta)
	_drag()
	if flying:
		rig.limit_spin(AIR_SPIN_CAP)
	_step_rig(delta)


func _step_rig(delta: float) -> void:
	if rig == null:
		return
	rig.gravity_scale = gravity_scale
	rig.step(delta)
	rear_susp.compression = rig.rear_compression
	front_susp.compression = rig.front_compression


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
		rig.push_wheel(wheel == rear, Vector2(0.0, -wheel.mass * 980.0 * WATER_BUOYANCY * wheel.submerge))


func _water_drag(delta: float) -> void:
	var frac := (rear.submerge + front.submerge) * 0.5
	var now_in := rear.in_water or front.in_water
	if now_in and not _was_in_water:
		var v := chassis.linear_velocity
		entered_water.emit(v.length())
		# Choque con el agua: pérdida brusca de velocidad y una ola de proa que decae.
		rig.impulse_body(-v * stats.chassis_mass * WATER_ENTRY_IMPULSE)
		_entry_wave = 1.0
	_was_in_water = now_in
	_entry_wave = maxf(0.0, _entry_wave - delta / WATER_ENTRY_TIME)
	if frac > 0.0:
		var vel := chassis.linear_velocity
		var k := (WATER_DRAG + WATER_DRAG_QUAD * vel.length()) * (1.0 + WATER_ENTRY_DRAG * _entry_wave)
		rig.push_body(-vel * stats.chassis_mass * k * frac)


func _terrain_for(wheel: Wheel) -> TerrainData:
	return terrains.get(wheel.terrain_id, _default_terrain)


## Al caer de un salto la moto recupera fuerza: torque extra un rato, más agarre y un pequeño empujón hacia adelante.
## Viento en contra y gasolina del mapa.
func _hazards(delta: float) -> void:
	if wind != 0.0 and not coasting and drive_enabled:
		var speed := chassis.linear_velocity.length()
		_wind_time += delta
		var gust := 0.8 + 0.2 * sin(_wind_time * 0.9)
		rig.push_body(Vector2(wind * gust * (0.35 + 0.65 * clampf(speed / 700.0, 0.0, 1.0)), 0.0) * stats.chassis_mass)
	if fuel_drain > 0.0 and drive_enabled:
		fuel = maxf(fuel - fuel_drain * throttle_smooth * delta, 0.0)
		engine_running = fuel > 0.0


var _pump_time: float = 0.0


func _landing(delta: float, forward: Vector2) -> void:
	if airborne:
		_air_time += delta
		if intent.brake > 0.2 and drive_enabled:
			rig.push_body(Vector2.DOWN * stats.chassis_mass * PUMP_ACCEL * intent.brake)
			_pump_time = minf(_pump_time + delta, PUMP_MAX_TIME)
		return
	if _pump_time > 0.1 and forward_speed > 0.0 and _ground_slope() < -0.03:
		rig.impulse_body(forward * stats.chassis_mass * PUMP_KICK * clampf(_pump_time / PUMP_MAX_TIME, 0.0, 1.0))
	_pump_time = 0.0
	if _air_time > LANDING_MIN_AIR and (rear.grounded or front.grounded) and drive_enabled:
		_landing_boost = LANDING_BOOST_TIME
		if intent.throttle > 0.4 and forward_speed > 0.0:
			rig.impulse_body(forward * stats.chassis_mass * LANDING_KICK)
	_air_time = 0.0
	_landing_boost = maxf(_landing_boost - delta, 0.0)


func _landing_frac() -> float:
	return clampf(_landing_boost / LANDING_BOOST_TIME, 0.0, 1.0)


## El piloto mueve el peso: inclinarse atrás carga la rueda trasera, adelante la delantera.
func _weight_shift(delta: float) -> void:
	var target := intent.lean * COM_SHIFT if drive_enabled and (rear.grounded or front.grounded) else 0.0
	_com_shift = move_toward(_com_shift, target, COM_SHIFT_SPEED * delta)


func _weight_back() -> float:
	return clampf(-_com_shift / COM_SHIFT, 0.0, 1.0)


func _weight_front() -> float:
	return clampf(_com_shift / COM_SHIFT, 0.0, 1.0)


func _apply_terrain(wheel: Wheel, terrain: TerrainData, grip_mult: float = 1.0) -> void:
	wheel.set_friction(stats.tire_grip * terrain.grip * grip_mult)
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
		var lean_bonus := _slope_bonus()
		efficiency = lerpf(efficiency, 1.0, lean_bonus)
		var launch_boost := 1.0 + ACCEL_LOW_BOOST * pow(1.0 - x, 2.0)
		torque = stats.engine_torque * throttle_smooth * curve * efficiency * (1.0 + SLOPE_GRIP_BONUS * lean_bonus) \
				* launch_boost * (1.0 + WEIGHT_PUSH * _weight_back()) * (1.0 + LANDING_BOOST * _landing_frac()) \
				* (1.0 + HILL_ASSIST * clampf(maxf(_ground_slope(), 0.0) / 0.5, 0.0, 1.0))
	elif intent.brake > 0.0 and forward_speed < MOVING_FORWARD_THRESHOLD and engine_running:
		# Marcha atrás: torque limitado y velocidad máxima reducida.
		var x := clampf(-w / (w_max * REVERSE_SPEED_FRACTION), 0.0, 1.0)
		torque = -stats.engine_torque * REVERSE_TORQUE_FRACTION * intent.brake * (1.0 - x * x)
	# Control de caballito: con el morro muy arriba y la rueda trasera en el suelo el motor afloja, para no volcar al arrancar.
	if _air_time < LANDING_MIN_AIR:
		var limit_start := HOLD_LIMIT if holding_wheelie else WHEELIE_LIMIT_START
		torque *= clampf(1.0 - (-rad_to_deg(chassis.rotation) - limit_start) / WHEELIE_LIMIT_RANGE, 0.0, 1.0)
	if torque != 0.0:
		rig.spin_wheel(true, torque)
		# En el aire el motor hace girar el chasis más fácil: si va muy hacia atrás y sigue acelerando, da la vuelta.
		rig.torque_body(-torque * stats.reaction_factor * (AIR_FLIP_BOOST if airborne else 1.0 - 0.6 * maxf(intent.lean, 0.0)))
	_push_along_ground(terrain)
	_wheelie()
	_wheelie_hold()
	_loop_guard()
	_stoppie_hold()


## Empuje directo a lo largo del suelo, aplicado en el centro de la moto: da arranque y fuerza en cuestas sin levantar el morro.
## Depende del agarre del terreno: en hielo casi no empuja.
func _push_along_ground(terrain: TerrainData) -> void:
	if not rear.grounded or throttle_smooth < 0.3 or not engine_running or forward_speed < -20.0:
		return
	var traction := clampf(terrain.grip / 0.9, 0.0, 1.0) * lerpf(terrain.drive_efficiency, 1.0, stats.loose_traction)
	var n := rear.ground_normal
	var tangent := Vector2(-n.y, n.x)
	var launch := LAUNCH_PUSH * clampf(1.0 - forward_speed / (stats.max_speed * LAUNCH_PUSH_END), 0.0, 1.0)
	var hill := HILL_PUSH * clampf((maxf(_ground_slope(), 0.0) - SLOPE_MIN) / 0.4, 0.0, 1.0) \
			* clampf(1.0 - forward_speed / (stats.max_wheel_omega() * rear.radius), 0.0, 1.0)
	rig.push_body(tangent * stats.chassis_mass * (launch + hill) * throttle_smooth * traction)


## Pendiente del suelo bajo la rueda trasera (rad): positiva al subir hacia la derecha.
func _ground_slope() -> float:
	if not rear.grounded:
		return 0.0
	return asin(clampf(-rear.ground_normal.x, -1.0, 1.0))


## 0..1: cuánto agarre extra da ir con el morro arriba en una subida o con el morro abajo en una bajada.
func _slope_bonus() -> float:
	var slope := _ground_slope()
	var nose_up := -chassis.rotation - slope
	if slope > SLOPE_MIN and nose_up > 0.1:
		return clampf(nose_up / 0.45, 0.0, 1.0) * clampf(slope / 0.4, 0.3, 1.0)
	if slope < -SLOPE_MIN and nose_up < -0.1:
		return clampf(-nose_up / 0.45, 0.0, 1.0) * clampf(-slope / 0.4, 0.3, 1.0)
	return 0.0


func _wheelie() -> void:
	if throttle_smooth < WHEELIE_MIN_THROTTLE or not rear.grounded or intent.lean > -0.2:
		return
	var slope_up := maxf(_ground_slope(), 0.0)
	var cap := deg_to_rad(WHEELIE_MAX_ANGLE) + slope_up
	var pitch_up := clampf(-chassis.rotation / cap, 0.0, 1.0)
	var launch := 1.0 - clampf(forward_speed / (stats.max_wheel_omega() * rear.radius * WHEELIE_SPEED_FRACTION), 0.0, 1.0)
	var power := (throttle_smooth - WHEELIE_MIN_THROTTLE) / (1.0 - WHEELIE_MIN_THROTTLE)
	var hill := 1.0 + WHEELIE_SLOPE_BOOST * clampf(slope_up / 0.4, 0.0, 1.0)
	var held := (0.1 if intent.lean < -0.5 else 1.0) * clampf(-intent.lean, 0.0, 1.0)
	rig.torque_body(-stats.chassis_inertia * WHEELIE_ACCEL * power * launch * hill * (1.0 - pitch_up) * gravity_scale * gravity_scale * held)


## Caballito sostenido: con gas a fondo e inclinado atrás, un control suave mantiene el morro cerca de HOLD_ANGLE.
## Ayuda opcional para levantar la rueda de atrás: solo si el jugador se inclina adelante y frena.
func _stoppie_hold() -> void:
	holding_stoppie = false
	if intent.lean < 0.5 or intent.brake < 0.3 or not drive_enabled or forward_speed < STOPPIE_MIN_SPEED or not front.grounded:
		return
	holding_stoppie = true
	var vel := chassis.linear_velocity
	var path := clampf(atan2(-vel.y, maxf(vel.x, 1.0)), -0.5, 0.7) if vel.length() > 150.0 else 0.0
	var target := clampf(-deg_to_rad(STOPPIE_ANGLE) + path, -deg_to_rad(50.0), -deg_to_rad(12.0))
	var want := clampf(HOLD_RATE_GAIN * (target - (-chassis.rotation)), -HOLD_RATE_MAX, HOLD_RATE_MAX)
	var dt := get_physics_process_delta_time()
	rig.spin_about_rear(clampf(want - rig.nose_up_rate(), -HOLD_ACCEL * dt, HOLD_ACCEL * dt))


## Freno anti-vuelco: con la rueda trasera en el suelo el morro no pasa de LOOP_LIMIT (la moto no da la vuelta al arrancar).
func _loop_guard() -> void:
	if not rear.grounded or not drive_enabled:
		return
	var up := -chassis.rotation
	var limit := deg_to_rad(LOOP_LIMIT)
	if front.grounded and up < -deg_to_rad(LOOP_LIMIT + 6.0) and rig.nose_up_rate() < 0.0:
		rig.spin_about_rear(minf(-rig.nose_up_rate(), HOLD_ACCEL * get_physics_process_delta_time() * 2.0))
		return
	if up <= limit or rig.nose_up_rate() <= 0.0:
		return
	var delta := get_physics_process_delta_time()
	rig.spin_about_rear(-minf(rig.nose_up_rate(), HOLD_ACCEL * delta * (1.0 + (up - limit) * 4.0)))


func _wheelie_hold() -> void:
	holding_wheelie = false
	if intent.lean > -0.5 or throttle_smooth < 0.7 or not drive_enabled or (not rear.grounded and (_air_time > HOLD_AIR_GRACE or up_angle_deg() > 70.0)):
		return
	var up := -chassis.rotation
	if up < deg_to_rad(3.0):
		return
	holding_wheelie = true
	var vel := chassis.linear_velocity
	var path := clampf(atan2(-vel.y, maxf(vel.x, 1.0)), -0.5, 0.7) if vel.length() > 150.0 else 0.0
	var target := clampf(deg_to_rad(HOLD_ANGLE) + path, deg_to_rad(20.0), deg_to_rad(66.0))
	var err := target - up
	var want := clampf(HOLD_RATE_GAIN * err, -HOLD_RATE_MAX, HOLD_RATE_MAX)
	var delta_rate := clampf(want - rig.nose_up_rate(), -HOLD_ACCEL * get_physics_process_delta_time(), HOLD_ACCEL * get_physics_process_delta_time())
	rig.spin_about_rear(delta_rate)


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
	var t := minf(stats.brake_torque * BRAKE_BOOST * share * intent.brake, max_t)
	rig.spin_wheel(wheel == rear, -signf(w) * t)
	rig.torque_body(signf(w) * t * stats.reaction_factor)


## Piruetas: en el aire la moto gira con más fuerza, hasta más velocidad y casi sin frenarse sola.
const AIR_LEAN_BOOST := 1.1
const AIR_SPIN_BOOST := 1.1
const AIR_ANGULAR_DAMP := 0.3     ## Resistencia al giro en el aire (el aire y el peso del piloto lo frenan).
const AIR_SPIN_CAP := 4.2         ## rad/s máximos de giro en el aire (≈0,7 vueltas/s): una vuelta completa pide un salto grande.
const AIR_RELEASE_DRAG := 3.0     ## Al soltar la inclinación en el aire el giro se frena rápido.
const AIR_RELEASE_GRACE := 0.35  ## s tras despegar en que el giro de la rampa se conserva.
const PUMP_ACCEL := 1100.0       ## px/s² hacia abajo al bombear (freno) en el aire.
const PUMP_KICK := 170.0         ## px/s extra al aterrizar en bajada tras bombear.
const PUMP_MAX_TIME := 0.6       ## s de bombeo que cuentan para el empujón.
const AIR_DAMP_DELAY := 0.1   ## s en el aire antes de soltar la amortiguación de giro.


func _lean() -> void:
	if absf(intent.lean) < 0.01:
		return
	var grounded_any := rear.grounded or front.grounded
	var accel := stats.ground_lean_accel if grounded_any else stats.air_lean_accel * AIR_LEAN_BOOST
	var max_spin := stats.max_spin_speed * (1.0 if grounded_any else AIR_SPIN_BOOST)
	var spin := chassis.angular_velocity * signf(intent.lean)
	var headroom := 1.0 - clampf(spin / max_spin, 0.0, 1.0)
	rig.torque_body(intent.lean * accel * stats.chassis_inertia * headroom)


func _drag() -> void:
	var v := chassis.linear_velocity
	var speed := v.length()
	if speed > 1.0:
		rig.push_body(-v * speed * stats.drag * stats.chassis_mass)


func up_angle_deg() -> float:
	return -rad_to_deg(chassis.rotation)
