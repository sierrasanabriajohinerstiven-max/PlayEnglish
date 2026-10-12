class_name Wheel
extends CharacterBody2D
## Rueda. Su estado lo calcula VerletRig y se copia aquí (cuerpo congelado): contacto con el suelo,
## agarre, superficie y aterrizajes para los efectos, el sonido y la lógica.

signal touched_down(impact_speed: float)

var radius: float = 30.0
var mass: float = 1.5
var inertia: float = 800.0
var angular_damp: float = 0.1
var linear_velocity: Vector2 = Vector2.ZERO
var angular_velocity: float = 0.0
var grounded: bool = false
var ground_normal: Vector2 = Vector2.UP
var terrain_id: StringName = &"dirt"
var air_time: float = 0.0
var in_water: bool = false      ## La rueda está (en parte) sumergida en un charco.
var submerge: float = 0.0       ## Fracción 0..1 sumergida.

## Los pone VerletRig en cada paso.
var friction: float = 1.0
var bounce: float = 0.0
var contact_gap: float = 99.0   ## Distancia entre la rueda y el suelo (<0 = penetra).
var contact_n: Vector2 = Vector2.UP
var contact_id: StringName = &"dirt"

var _air_velocity: Vector2 = Vector2.ZERO
var _was_grounded: bool = false


func setup(p_radius: float, p_mass: float, p_inertia: float) -> void:
	radius = p_radius
	mass = p_mass
	inertia = p_inertia
	collision_layer = PhysLayers.VEHICLES
	collision_mask = 0
	angular_damp = 0.1
	var shape := CircleShape2D.new()
	shape.radius = p_radius
	var cs := CollisionShape2D.new()
	cs.shape = shape
	add_child(cs)


## Fricción efectiva = agarre del neumático × agarre del terreno.
func set_friction(value: float) -> void:
	friction = clampf(value, 0.02, 1.5)


func scale_friction(factor: float) -> void:
	friction = clampf(friction * factor, 0.02, 1.5)


func set_bounce(value: float) -> void:
	bounce = clampf(value, 0.0, 1.0)


func reset_state() -> void:
	grounded = false
	_was_grounded = false
	air_time = 0.0
	_air_velocity = Vector2.ZERO


## Contacto de este paso (lo llama VerletRig).
func set_touch(touching: bool, dt: float) -> void:
	grounded = touching
	if touching:
		ground_normal = contact_n
		terrain_id = contact_id
		if not _was_grounded and air_time > 0.12:
			touched_down.emit(maxf(0.0, -_air_velocity.dot(ground_normal)))
		air_time = 0.0
	else:
		air_time += dt
	_was_grounded = touching


func set_state_from_rig(xf: Transform2D, v: Vector2, w: float) -> void:
	global_transform = xf
	linear_velocity = v
	angular_velocity = w
	if not grounded:
		_air_velocity = v
