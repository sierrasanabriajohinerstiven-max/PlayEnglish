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
	if state != State.ACTIVE or crash_detector == null:
		return
	var reason := crash_detector.update(delta)
	if reason != &"":
		_crash(reason)


func _crash(reason: StringName) -> void:
	state = State.CRASHED
	physics.drive_enabled = false
	if controller != null:
		controller.enabled = false
	crashed.emit(reason)


func _on_wheel_touched_down(impact_speed: float) -> void:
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
	teleport(xf)
	state = State.ACTIVE
	physics.drive_enabled = true
	if controller != null:
		controller.enabled = true
	respawned.emit()


func set_drive_enabled(enabled: bool) -> void:
	physics.drive_enabled = enabled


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
