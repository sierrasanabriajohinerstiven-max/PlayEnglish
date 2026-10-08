class_name Wheel
extends RigidBody2D
## Rueda física. Solo mide su contacto con el suelo (agarre, superficie,
## aterrizajes); las fuerzas las aplica VehiclePhysics.

signal touched_down(impact_speed: float)

var radius: float = 30.0
var grounded: bool = false
var ground_normal: Vector2 = Vector2.UP
var terrain_id: StringName = &"dirt"
var air_time: float = 0.0
var in_water: bool = false      ## La rueda está (en parte) sumergida en un charco.
var submerge: float = 0.0       ## Fracción 0..1 sumergida.

var _material: PhysicsMaterial
var _air_velocity: Vector2 = Vector2.ZERO
var _was_grounded: bool = false


func setup(p_radius: float, p_mass: float, p_inertia: float) -> void:
	radius = p_radius
	mass = p_mass
	inertia = p_inertia
	_material = PhysicsMaterial.new()
	_material.friction = 1.0
	_material.bounce = 0.0
	physics_material_override = _material
	collision_layer = PhysLayers.VEHICLES
	collision_mask = PhysLayers.TERRAIN
	continuous_cd = RigidBody2D.CCD_MODE_CAST_RAY
	can_sleep = false
	contact_monitor = true
	max_contacts_reported = 4
	angular_damp = 0.1
	var shape := CircleShape2D.new()
	shape.radius = p_radius
	var cs := CollisionShape2D.new()
	cs.shape = shape
	add_child(cs)


## Fricción efectiva = agarre del neumático × agarre del terreno (tope 1.0:
## el motor de física combina con el mínimo, y el suelo tiene 1.0).
func set_friction(value: float) -> void:
	_material.friction = clampf(value, 0.02, 1.0)


func scale_friction(factor: float) -> void:
	_material.friction = clampf(_material.friction * factor, 0.02, 1.0)


func set_bounce(value: float) -> void:
	_material.bounce = clampf(value, 0.0, 1.0)


func reset_state() -> void:
	grounded = false
	_was_grounded = false
	air_time = 0.0
	_air_velocity = Vector2.ZERO


func _integrate_forces(state: PhysicsDirectBodyState2D) -> void:
	var count := state.get_contact_count()
	var pos := state.transform.origin
	var n_sum := Vector2.ZERO
	var tid: StringName = &""
	var touching := false
	for i in count:
		var cp := state.get_contact_local_position(i)
		var n := pos - cp
		if n.length_squared() < 0.0001:
			continue
		touching = true
		n_sum += n.normalized()
		var obj := state.get_contact_collider_object(i)
		if tid == &"" and obj != null and obj.has_meta(&"terrain_id"):
			tid = obj.get_meta(&"terrain_id")
	grounded = touching
	if touching:
		ground_normal = n_sum.normalized() if n_sum.length_squared() > 0.0001 else Vector2.UP
		if tid != &"":
			terrain_id = tid
		if not _was_grounded and air_time > 0.12:
			touched_down.emit(maxf(0.0, -_air_velocity.dot(ground_normal)))
		air_time = 0.0
	else:
		air_time += state.step
		_air_velocity = state.linear_velocity
	_was_grounded = touching
