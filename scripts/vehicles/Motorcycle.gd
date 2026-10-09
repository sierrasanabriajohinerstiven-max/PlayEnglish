class_name Motorcycle
extends Node2D
## Ensambla y gobierna una moto: chasis + 2 ruedas (RigidBody2D), ranuras de
## suspensión (GrooveJoint2D), física de fuerzas, detector de caídas y visual.
##
## El nodo raíz permanece siempre en el origen del mundo; los cuerpos físicos
## se mueven por su cuenta. Para colocar la moto usa spawn_xform / teleport().

signal crashed(reason: StringName)
signal touched_down(impact_speed: float)
signal respawned
signal rider_dismounted(ragdoll: RiderRagdoll)
signal impact_hit(strength: float, world_pos: Vector2)   ## Golpe fuerte (chispas, daño).

enum State { ACTIVE, CRASHED }

## Fracción del recorrido en la que arrancan las ruedas (cerca del equilibrio).
const START_TRAVEL_FRACTION := 0.6
## Altura del centro de las ruedas sobre el eje al extender del todo = radio + este margen.
const WHEEL_DROP_MARGIN := 14.0
const REAR_AXIS := Vector2(-0.15, 1.0)
const FRONT_AXIS := Vector2(0.42, 0.906)  ## Horquilla inclinada ≈ 25°.

var data: VehicleData
var stats: VehicleStats
var state: State = State.ACTIVE
var intent: VehicleIntent = VehicleIntent.new()

var chassis: Chassis
var rear_wheel: Wheel
var front_wheel: Wheel
var rear_susp: Suspension
var front_susp: Suspension
var physics: VehiclePhysics
var controller: VehicleController
var crash_detector: CrashDetector
var visual: MotorcycleVisual
var ragdoll: RiderRagdoll = null
## Daño, piezas perdidas, barro y sangre. Cambia solo el aspecto: la moto sigue funcionando.
var condition: BikeCondition = BikeCondition.new()

var _rear_rest: Vector2
var _front_rest: Vector2


## Construye la moto. `local_player` crea un VehicleController que lee la entrada;
## sin él, quien posea la moto debe rellenar `intent` (red, IA, tests).
func build(p_data: VehicleData, p_stats: VehicleStats, terrains: Dictionary,
		spawn_xform: Transform2D, local_player: bool = true, with_visual: bool = true) -> void:
	data = p_data
	stats = p_stats
	var rear_axis := REAR_AXIS.normalized()
	var front_axis := FRONT_AXIS.normalized()
	var rear_anchor := rear_anchor_local(stats)
	var front_anchor := front_anchor_local(stats)
	var d0 := stats.susp_travel * START_TRAVEL_FRACTION
	_rear_rest = rear_wheel_local(stats, 1.0 - START_TRAVEL_FRACTION)
	_front_rest = front_wheel_local(stats, 1.0 - START_TRAVEL_FRACTION)

	chassis = Chassis.new()
	chassis.name = "Chassis"
	add_child(chassis)
	chassis.setup(stats)
	chassis.global_transform = spawn_xform

	rear_wheel = _make_wheel("RearWheel", _rear_rest, spawn_xform)
	front_wheel = _make_wheel("FrontWheel", _front_rest, spawn_xform)
	rear_wheel.touched_down.connect(_on_wheel_touched_down)
	front_wheel.touched_down.connect(_on_wheel_touched_down)

	_add_groove(rear_anchor, rear_axis, d0, rear_wheel, spawn_xform)
	_add_groove(front_anchor, front_axis, d0, front_wheel, spawn_xform)

	rear_susp = Suspension.new()
	rear_susp.setup(chassis, rear_wheel, rear_anchor, rear_axis, stats)
	front_susp = Suspension.new()
	front_susp.setup(chassis, front_wheel, front_anchor, front_axis, stats)

	if local_player:
		controller = VehicleController.new()
		controller.name = "Controller"
		add_child(controller)
		intent = controller.intent

	physics = VehiclePhysics.new()
	physics.name = "Physics"
	add_child(physics)
	physics.setup(stats, chassis, rear_wheel, front_wheel, rear_susp, front_susp, intent, terrains)

	crash_detector = CrashDetector.new()
	crash_detector.setup(chassis, rear_wheel, front_wheel)
	chassis.impacted.connect(_on_chassis_impact)
	condition.part_lost.connect(_on_part_lost)

	if with_visual:
		visual = MotorcycleVisual.new()
		visual.name = "Visual"
		add_child(visual)
		visual.setup(self)
		if local_player:
			visual.look = Customization.apply(SaveManager.data, data)


# --- Geometría (la usan también los fantasmas remotos para dibujar la moto) ---

static func rear_anchor_local(stats: VehicleStats) -> Vector2:
	return Vector2(-stats.wheelbase * 0.5, stats.wheel_radius + WHEEL_DROP_MARGIN) - REAR_AXIS.normalized() * stats.susp_travel


static func front_anchor_local(stats: VehicleStats) -> Vector2:
	return Vector2(stats.wheelbase * 0.5, stats.wheel_radius + WHEEL_DROP_MARGIN) - FRONT_AXIS.normalized() * stats.susp_travel


## Centro de la rueda trasera en el sistema del chasis para una compresión 0..1.
static func rear_wheel_local(stats: VehicleStats, compression: float) -> Vector2:
	return rear_anchor_local(stats) + REAR_AXIS.normalized() * stats.susp_travel * (1.0 - clampf(compression, 0.0, 1.0))


static func front_wheel_local(stats: VehicleStats, compression: float) -> Vector2:
	return front_anchor_local(stats) + FRONT_AXIS.normalized() * stats.susp_travel * (1.0 - clampf(compression, 0.0, 1.0))


func _make_wheel(wheel_name: String, local_pos: Vector2, spawn_xform: Transform2D) -> Wheel:
	var w := Wheel.new()
	w.name = wheel_name
	add_child(w)
	w.setup(stats.wheel_radius, stats.wheel_mass, stats.wheel_inertia())
	w.global_transform = spawn_xform * Transform2D(0.0, local_pos)
	return w


func _add_groove(anchor_local: Vector2, axis_local: Vector2, d_start: float, wheel: Wheel, spawn_xform: Transform2D) -> void:
	var joint := GrooveJoint2D.new()
	# +Y local del joint apunta a lo largo del eje de la suspensión.
	var angle := axis_local.angle() - PI * 0.5
	joint.global_transform = Transform2D(angle + spawn_xform.get_rotation(), spawn_xform * anchor_local)
	joint.length = stats.susp_travel
	joint.initial_offset = d_start
	joint.disable_collision = true
	joint.node_a = chassis.get_path()
	joint.node_b = wheel.get_path()
	add_child(joint)


func _physics_process(delta: float) -> void:
	_update_dirt(delta)
	if state != State.ACTIVE or crash_detector == null:
		return
	var reason := crash_detector.update(delta)
	if reason != &"":
		_crash(reason)


func _crash(reason: StringName) -> void:
	state = State.CRASHED
	condition.hit(0.07)
	_dismount()
	physics.drive_enabled = false
	if controller != null:
		controller.enabled = false
	crashed.emit(reason)


## El piloto sale despedido: se convierte en un muñeco con física y la moto sigue sola.
## (Solo con visual: en servidor y pruebas sin gráficos no hay muñeco.)
func _dismount() -> void:
	if visual == null or ragdoll != null:
		return
	var v := chassis.linear_velocity
	# Sale despedido hacia delante y hacia arriba (mezcla de "arriba del mundo" y "arriba de la moto"),
	# con la fuerza suficiente para separarse de la moto aunque esta quede boca abajo.
	var heading := 1.0 if v.x >= 0.0 else -1.0
	var up_dir := (Vector2.UP * 0.65 + Vector2.UP.rotated(chassis.rotation) * 0.35).normalized()
	var eject := Vector2(heading, 0.0) * v.length() * 0.28 + up_dir * clampf(v.length() * 0.45, 140.0, 430.0)
	ragdoll = RiderRagdoll.spawn(self, visual.look if visual.look != null else data, chassis.global_transform,
		visual.lean_value(), visual.crouch_value(), v, chassis.angular_velocity, eject)
	ragdoll.condition = condition
	visual.rider_visible = false
	chassis.set_rider_enabled(false)
	rider_dismounted.emit(ragdoll)


## Restaura la moto y al piloto (nueva carrera): sin daños, sin barro ni sangre.
func repair() -> void:
	condition.reset()


func _on_chassis_impact(strength: float, world_pos: Vector2) -> void:
	condition.hit(clampf((strength - 240.0) / 2600.0, 0.0, 0.3))
	impact_hit.emit(strength, world_pos)


## La pieza se suelta: cae al suelo como un trozo con física y se oye el golpe metálico.
func _on_part_lost(part: StringName) -> void:
	AudioManager.play_sfx(&"crash", -9.0, 1.6)
	if visual == null:
		return
	var xf := chassis.global_transform
	var pos := xf * Vector2(0.0, 0.0)
	match part:
		&"front_fender": pos = front_wheel.global_position + xf.basis_xform(Vector2(10.0, -34.0))
		&"rear_fender": pos = xf * Vector2(-62.0, -20.0)
		&"front_plate": pos = xf * Vector2(48.0, -40.0)
		&"side_plate": pos = xf * Vector2(-39.0, -10.0)
		&"exhaust": pos = xf * Vector2(-70.0, -6.0)
		&"shroud": pos = xf * Vector2(34.0, -6.0)
	var vel := chassis.linear_velocity * 0.6 + Vector2(randf_range(-90.0, 90.0), -randf_range(140.0, 300.0))
	BikeDebris.spawn(self, part, visual.look if visual.look != null else data, Transform2D(chassis.global_rotation, pos), vel, randf_range(-8.0, 8.0))


## Suciedad: el barro y los charcos ensucian la moto cuando las ruedas van deprisa.
func _update_dirt(delta: float) -> void:
	if chassis == null or rear_wheel == null:
		return
	var speed := chassis.linear_velocity.length()
	if speed < 120.0:
		return
	var gain := 0.0
	for w: Wheel in [rear_wheel, front_wheel]:
		if w.in_water and w.submerge > 0.05:
			gain += 0.05
		elif w.grounded:
			match w.terrain_id:
				&"mud": gain += 0.09
				&"sand": gain += 0.012
				&"dirt": gain += 0.008
	if gain > 0.0:
		condition.add_dirt(gain * minf(speed / 500.0, 1.2) * delta)


func _remount() -> void:
	if ragdoll != null:
		ragdoll.queue_free()
		ragdoll = null
	if visual != null:
		visual.rider_visible = true
	chassis.set_rider_enabled(true)


func _on_wheel_touched_down(impact_speed: float) -> void:
	if impact_speed > 750.0:
		condition.hit((impact_speed - 750.0) / 6500.0)
	touched_down.emit(impact_speed)


## Coloca la moto (chasis en `xf`) sin velocidad y la deja lista para conducir.
func teleport(xf: Transform2D) -> void:
	_place(chassis, xf)
	_place(rear_wheel, xf * Transform2D(0.0, _rear_rest))
	_place(front_wheel, xf * Transform2D(0.0, _front_rest))
	rear_wheel.reset_state()
	front_wheel.reset_state()
	chassis.reset_state()
	physics.reset_state()
	crash_detector.reset()


## Reaparece tras una caída o reinicio.
func recover(xf: Transform2D) -> void:
	_remount()
	teleport(xf)
	state = State.ACTIVE
	physics.drive_enabled = true
	if controller != null:
		controller.enabled = true
	respawned.emit()


func set_drive_enabled(enabled: bool) -> void:
	physics.drive_enabled = enabled


## Tras la meta: sin motor, la moto sigue rodando y frena sola hasta parar.
func coast_to_stop() -> void:
	physics.drive_enabled = false
	physics.coasting = true


## Distancia desde el origen del chasis hasta el suelo con las ruedas en reposo.
func ride_height() -> float:
	return maxf(_rear_rest.y, _front_rest.y) + stats.wheel_radius


func speed() -> float:
	return chassis.linear_velocity.length()


func _place(body: RigidBody2D, xf: Transform2D) -> void:
	var rid := body.get_rid()
	PhysicsServer2D.body_set_state(rid, PhysicsServer2D.BODY_STATE_TRANSFORM, xf)
	PhysicsServer2D.body_set_state(rid, PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY, Vector2.ZERO)
	PhysicsServer2D.body_set_state(rid, PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY, 0.0)
	body.global_transform = xf
