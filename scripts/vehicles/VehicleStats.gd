class_name VehicleStats
extends RefCounted
## Valores finales que consume la física: VehicleData (base) × mejoras.
## La física solo lee de aquí, nunca de VehicleData, así las mejoras afectan
## de verdad la simulación sin que el código de física conozca las mejoras.

# --- Motor ---
var max_speed: float
var engine_torque: float
var power_shape: float      ## Exponente de la curva de torque (alto = torque sostenido).
var throttle_response: float ## 1/s con que sube el acelerador.
var brake_torque: float
# --- Masa ---
var chassis_mass: float
var wheel_mass: float
var chassis_inertia: float
var chassis_com: Vector2
var chassis_angular_damp: float
# --- Ruedas ---
var wheel_radius: float
var wheelbase: float
var tire_grip: float
# --- Suspensión ---
var susp_stiffness: float
var susp_compression: float
var susp_rebound: float
var susp_travel: float
# --- Control ---
var air_lean_accel: float     ## rad/s² al inclinar en el aire.
var ground_lean_accel: float  ## rad/s² al inclinar con una rueda en el suelo.
var max_spin_speed: float = 12.0
var reaction_factor: float    ## Fracción del torque del motor que reacciona sobre el chasis.
var drag: float = 0.00005     ## Resistencia aerodinámica (F = drag·v²·masa).
var loose_traction: float = 0.0  ## 0..0.8: recupera potencia y reduce resistencia en barro/arena.

const WHEEL_MASS := 1.5
const SPEED_SCALE := 1.0   ## Multiplica la velocidad máxima de todas las motos: más rápidas sin cambiar cuál es mejor.
const TORQUE_SCALE := 0.85   ## Multiplica el empuje del motor de todas las motos: arrancan y aceleran con más peso (el juego va de recoger letras, no de correr).
const STAT_KEYS: Array[StringName] = [
	&"max_speed", &"engine_torque", &"power_shape", &"throttle_response", &"brake_torque",
	&"chassis_mass", &"tire_grip", &"susp_stiffness", &"susp_compression", &"susp_rebound",
	&"susp_travel", &"air_lean_accel", &"ground_lean_accel", &"reaction_factor",
]


## Compone las estadísticas.
##  mods = { stat: multiplicador }   (motor, suspensión, neumáticos...)
##  adds = { stat: suma }            (&"stability" y &"loose_traction")
static func from_data(d: VehicleData, mods: Dictionary = {}, adds: Dictionary = {}) -> VehicleStats:
	var s := VehicleStats.new()
	var acc := d.acceleration
	var stab := clampf(d.stability + float(adds.get(&"stability", 0.0)), 0.0, 1.0)
	s.loose_traction = clampf(float(adds.get(&"loose_traction", 0.0)), 0.0, 0.8)
	for key: StringName in adds:
		if key != &"stability" and key != &"loose_traction":
			Log.warn("Suma desconocida ignorada: %s" % key, "VehicleStats")
	s.max_speed = d.max_speed * SPEED_SCALE
	s.engine_torque = d.torque * TORQUE_SCALE
	s.power_shape = lerpf(1.0, 3.5, acc)
	s.throttle_response = lerpf(4.0, 14.0, acc)
	s.brake_torque = d.brake_power
	s.chassis_mass = d.weight
	s.wheel_mass = WHEEL_MASS
	s.wheel_radius = d.wheel_radius
	s.wheelbase = d.wheelbase
	s.tire_grip = d.grip
	s.susp_stiffness = d.susp_stiffness
	s.susp_compression = d.susp_compression
	s.susp_rebound = d.susp_rebound
	s.susp_travel = d.susp_travel
	s.air_lean_accel = d.air_control
	s.ground_lean_accel = d.air_control * 0.55
	s.reaction_factor = lerpf(1.0, 0.55, stab)
	for key: StringName in mods:
		if key in STAT_KEYS:
			s.set(key, float(s.get(key)) * float(mods[key]))
		else:
			Log.warn("Modificador desconocido ignorado: %s" % key, "VehicleStats")
	# Derivados que dependen de masa y estabilidad (tras aplicar mejoras).
	var gyration := lerpf(42.0, 56.0, stab)
	s.chassis_inertia = s.chassis_mass * gyration * gyration
	s.chassis_com = Vector2(0.0, lerpf(-4.0, 14.0, stab))
	s.chassis_angular_damp = lerpf(0.05, 0.8, stab)
	return s


func wheel_inertia() -> float:
	return 0.6 * wheel_mass * wheel_radius * wheel_radius


## Máxima velocidad angular de la rueda motriz (rad/s).
func max_wheel_omega() -> float:
	return max_speed / wheel_radius


## Valores 0..1 para mostrar en menús (barras de estadísticas).
func ratings() -> Dictionary:
	return {
		&"speed": clampf(max_speed / (1600.0 * SPEED_SCALE), 0.0, 1.0),
		&"acceleration": clampf((engine_torque / TORQUE_SCALE / chassis_mass) / 18000.0 * 0.7 + (power_shape - 1.0) / 2.5 * 0.3, 0.0, 1.0),
		&"weight": clampf(chassis_mass / 20.0, 0.0, 1.0),
		&"torque": clampf(engine_torque / TORQUE_SCALE / 160000.0, 0.0, 1.0),
		&"grip": clampf(tire_grip / 1.5, 0.0, 1.0),
		&"suspension": clampf(susp_travel / 70.0, 0.0, 1.0),
		&"stability": clampf(1.0 - reaction_factor + 0.45, 0.0, 1.0),
		&"air_control": clampf(air_lean_accel / 16.0, 0.0, 1.0),
	}
