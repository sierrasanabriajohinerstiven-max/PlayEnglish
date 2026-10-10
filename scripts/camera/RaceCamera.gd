class_name RaceCamera
extends Camera2D
## Cámara lateral dinámica: sigue al objetivo anticipando la dirección de
## movimiento, se aleja con la velocidad y suaviza todo con filtros
## exponenciales independientes de los FPS.

@export var look_ahead_time: float = 0.45      ## s de velocidad que se anticipan.
@export var max_look_ahead: float = 340.0      ## px máximos de anticipación horizontal.
@export var vertical_offset: float = -60.0     ## Desplazamiento fijo (negativo = ver más arriba).
@export var follow_rate: float = 5.0           ## Rapidez de seguimiento (1/s).
@export var look_rate: float = 2.2             ## Rapidez con que cambia la anticipación.
@export var zoom_near: float = 0.74
@export var zoom_far: float = 0.56
@export var zoom_speed_ref: float = 1200.0     ## Velocidad a la que se alcanza zoom_far.
@export var zoom_rate: float = 1.5

var target: Node2D
var max_x: float = INF   ## Tope horizontal: la cámara se queda aquí (la meta).
## Si existe, la posición del objetivo se toma de aquí (ya interpolada entre pasos de física).
var render_source: MotorcycleVisual
var _look: Vector2 = Vector2.ZERO
var _frozen: bool = false
var _zoom_now: float = 0.74
var _shake: float = 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_zoom_now = zoom_near
	zoom = Vector2.ONE * _zoom_now
	position_smoothing_enabled = false
	process_callback = Camera2D.CAMERA2D_PROCESS_IDLE


## Coloca la cámara sobre el objetivo de golpe (al empezar o reaparecer).
## Congela la vista (al cruzar la meta): la cámara se queda quieta y la moto sigue su camino.
func freeze_view() -> void:
	_frozen = true
	offset = Vector2.ZERO


func snap_to_target() -> void:
	if target == null:
		return
	_frozen = false
	_look = Vector2.ZERO
	global_position = _target_position() + Vector2(0.0, vertical_offset)
	global_position.x = minf(global_position.x, max_x)
	reset_smoothing()


func _target_position() -> Vector2:
	if render_source != null and is_instance_valid(render_source) and render_source.moto != null:
		return render_source.render_position()
	return target.global_position


func add_trauma(amount: float) -> void:
	_shake = minf(1.0, _shake + amount)


func _process(delta: float) -> void:
	if target == null or _frozen:
		return
	var vel := Vector2.ZERO
	if target is RigidBody2D:
		vel = (target as RigidBody2D).linear_velocity
	var want_look := Vector2(
		clampf(vel.x * look_ahead_time, -max_look_ahead, max_look_ahead),
		clampf(vel.y * look_ahead_time * 0.4, -140.0, 140.0))
	_look = _look.lerp(want_look, 1.0 - exp(-look_rate * delta))

	var desired := _target_position() + _look + Vector2(0.0, vertical_offset)
	desired.x = minf(desired.x, max_x)
	global_position = global_position.lerp(desired, 1.0 - exp(-follow_rate * delta))

	var z_target := lerpf(zoom_near, zoom_far, clampf(vel.length() / zoom_speed_ref, 0.0, 1.0))
	_zoom_now = lerpf(_zoom_now, z_target, 1.0 - exp(-zoom_rate * delta))
	zoom = Vector2.ONE * _zoom_now

	if _shake > 0.0:
		offset = Vector2(_rng.randf_range(-1.0, 1.0), _rng.randf_range(-1.0, 1.0)) * _shake * 14.0
		_shake = maxf(0.0, _shake - delta * 2.5)
	else:
		offset = Vector2.ZERO
