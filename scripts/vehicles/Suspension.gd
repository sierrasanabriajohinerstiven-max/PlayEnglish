class_name Suspension
extends RefCounted
## Suspensión de una rueda: muelle + amortiguador asimétrico a lo largo de un eje
## fijado al chasis. El GrooveJoint2D limita el recorrido; aquí vive la fuerza.
##
## Coordenada d: 0 = totalmente comprimida, travel = totalmente extendida.
## El muelle empuja la rueda hacia d=travel, así el peso del chasis comprime
## el muelle hasta un punto de equilibrio (el "sag").

var chassis: RigidBody2D
var wheel: RigidBody2D
var anchor_local: Vector2     ## Extremo comprimido del eje, en el sistema del chasis.
var axis_local: Vector2       ## Dirección unitaria hacia la rueda.
var travel: float
var stiffness: float
var compression_damping: float
var rebound_damping: float

## Estado para efectos/HUD (0 = extendida, 1 = comprimida).
var compression: float = 0.0
var last_force: float = 0.0

const BUMP_STOP_ZONE := 0.12   ## Fracción final del recorrido con rigidez progresiva.
const BUMP_STOP_GAIN := 6.0


func setup(p_chassis: RigidBody2D, p_wheel: RigidBody2D, p_anchor: Vector2, p_axis: Vector2, stats: VehicleStats) -> void:
	chassis = p_chassis
	wheel = p_wheel
	anchor_local = p_anchor
	axis_local = p_axis.normalized()
	travel = stats.susp_travel
	stiffness = stats.susp_stiffness
	compression_damping = stats.susp_compression
	rebound_damping = stats.susp_rebound


func update() -> void:
	var xf := chassis.global_transform
	var anchor := xf * anchor_local
	var axis := xf.basis_xform(axis_local)
	var d := (wheel.global_position - anchor).dot(axis)
	compression = clampf(1.0 - d / travel, 0.0, 1.0)

	# Velocidad del punto de anclaje (movimiento del chasis + giro alrededor de su centro de masa).
	var com := xf * chassis.center_of_mass
	var r := anchor - com
	var w := chassis.angular_velocity
	var v_anchor := chassis.linear_velocity + Vector2(-w * r.y, w * r.x)
	var v_ext := (wheel.linear_velocity - v_anchor).dot(axis)  # >0 extendiendo

	var damping := rebound_damping if v_ext > 0.0 else compression_damping
	var f := stiffness * (travel - d) - damping * v_ext
	var stop_zone := travel * BUMP_STOP_ZONE
	if d < stop_zone:
		f += stiffness * BUMP_STOP_GAIN * (stop_zone - d)
	var f_max := stiffness * travel * 6.0
	f = clampf(f, -f_max, f_max)
	last_force = f

	wheel.apply_central_force(axis * f)
	chassis.apply_force(-axis * f, anchor - chassis.global_position)
