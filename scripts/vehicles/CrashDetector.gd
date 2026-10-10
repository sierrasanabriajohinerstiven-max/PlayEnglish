class_name CrashDetector
extends RefCounted
## Decide cuándo la moto "se cayó". Tres causas:
##  - &"rider":   el piloto (torso/cabeza) toca el suelo.
##  - &"flipped": la moto está boca abajo apoyada en algo.
##  - &"stuck":   casi parada en una posición irrecuperable.

const RIDER_HIT_TIME := 0.06
const FLIPPED_TIME := 2.5     ## Red de seguridad: boca abajo y apoyada tanto tiempo (lo normal es que el piloto toque el suelo antes).
const FLIPPED_COS := -0.25       ## cos(inclinación): por debajo ≈ más de 104° → boca abajo.
const STUCK_TIME := 2.5
const STUCK_SPEED := 25.0
const STUCK_ANGLE_COS := 0.35    ## Más de ~70° de inclinación.

var chassis: Chassis
var rear: Wheel
var front: Wheel

var _rider_time: float = 0.0
var _flipped_time: float = 0.0
var _stuck_time: float = 0.0


func setup(p_chassis: Chassis, p_rear: Wheel, p_front: Wheel) -> void:
	chassis = p_chassis
	rear = p_rear
	front = p_front


func reset() -> void:
	_rider_time = 0.0
	_flipped_time = 0.0
	_stuck_time = 0.0


## Devuelve la causa de caída o &"" si todo va bien.
func update(delta: float) -> StringName:
	var up_cos := cos(chassis.rotation)
	var in_contact := rear.grounded or front.grounded or chassis.body_contact or chassis.rider_hit

	_rider_time = _rider_time + delta if chassis.rider_hit else 0.0
	if _rider_time >= RIDER_HIT_TIME:
		return &"rider"

	_flipped_time = _flipped_time + delta if (up_cos < FLIPPED_COS and in_contact) else 0.0
	if _flipped_time >= FLIPPED_TIME:
		return &"flipped"

	var slow := chassis.linear_velocity.length() < STUCK_SPEED
	_stuck_time = _stuck_time + delta if (slow and in_contact and up_cos < STUCK_ANGLE_COS) else 0.0
	if _stuck_time >= STUCK_TIME:
		return &"stuck"
	return &""
