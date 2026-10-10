class_name MotorcycleVisual
extends Node2D
## Dibujo de la moto y el piloto durante la carrera. Solo LEE el estado de los
## cuerpos físicos y nunca los modifica: la lógica visual queda separada de la
## física. Se dibuja en coordenadas globales (el nodo está en el origen del mundo).

var moto: Motorcycle
## (x) → Vector2(y del suelo, ángulo de pendiente). Lo pone quien conoce la pista.
var ground_query: Callable = Callable()
var _lean_smooth: float = 0.0
## Aspecto personalizado (solo la moto del jugador local); si es null se usa moto.data.
var look: VehicleData = null
## false cuando el piloto se ha bajado (lo dibuja el ragdoll).
var rider_visible: bool = true

## Estado de los dos últimos pasos de física: se dibuja entre ambos (interpolación) para que la
## moto avance con suavidad aunque los fotogramas no coincidan con los 120 pasos por segundo.
var _tint_src: VehicleData = null     ## Aspecto sobre el que se calculó el teñido.
var _tint_level: float = -1.0
var _tinted: VehicleData = null
var _prev: Dictionary = {}
var _cur: Dictionary = {}
static var interpolate: bool = true


func setup(p_moto: Motorcycle) -> void:
	moto = p_moto
	z_index = 10


func _physics_process(_delta: float) -> void:
	if moto == null or moto.chassis == null or moto.rear_wheel == null:
		return
	var snap := {
		"pos": moto.chassis.global_position, "rot": moto.chassis.global_rotation,
		"rear": moto.rear_wheel.global_position, "rear_rot": moto.rear_wheel.rotation,
		"front": moto.front_wheel.global_position, "front_rot": moto.front_wheel.rotation,
	}
	# Teletransporte (reaparición, salida): sin interpolar para no "arrastrar" la moto.
	if _cur.is_empty() or (snap.pos as Vector2).distance_to(_cur.pos) > 160.0:
		_prev = snap
	else:
		_prev = _cur
	_cur = snap


## Posición del chasis tal como se dibuja ahora (la cámara la usa para no vibrar respecto a la moto).
func render_position() -> Vector2:
	if _cur.is_empty() or not interpolate:
		return moto.chassis.global_position
	return (_prev.pos as Vector2).lerp(_cur.pos, Engine.get_physics_interpolation_fraction())


func _process(delta: float) -> void:
	if moto == null:
		return
	_lean_smooth = lerpf(_lean_smooth, moto.intent.lean, minf(1.0, 9.0 * delta))
	queue_redraw()


func _draw() -> void:
	if moto == null or moto.chassis == null:
		return
	var xf := moto.chassis.global_transform
	var rear := moto.rear_wheel.global_position
	var rear_rot := moto.rear_wheel.rotation
	var front := moto.front_wheel.global_position
	var front_rot := moto.front_wheel.rotation
	if interpolate and not _cur.is_empty():
		var f := Engine.get_physics_interpolation_fraction()
		xf = Transform2D(lerp_angle(_prev.rot, _cur.rot, f), (_prev.pos as Vector2).lerp(_cur.pos, f))
		rear = (_prev.rear as Vector2).lerp(_cur.rear, f)
		front = (_prev.front as Vector2).lerp(_cur.front, f)
		rear_rot = lerp_angle(_prev.rear_rot, _cur.rear_rot, f)
		front_rot = lerp_angle(_prev.front_rot, _cur.front_rot, f)
	BikeArt.draw(self, _dirty_look(), xf, rear, rear_rot, front, front_rot,
		moto.stats.wheel_radius, _lean_smooth, _ground().x, _ground().y, _crouch(), rider_visible, moto.condition.look())


## Aspecto con los colores de la pintura mezclados con barro según la suciedad (la moto "se ensucia"
## de verdad, no solo lleva manchas encima). Se recalcula solo cuando cambia el nivel.
func _dirty_look() -> VehicleData:
	var base: VehicleData = look if look != null else moto.data
	var dirt := moto.condition.dirt
	if dirt < 0.04:
		return base
	var level := snappedf(dirt, 0.05)
	if _tinted == null or level != _tint_level or base != _tint_src:
		_tint_src = base
		_tint_level = level
		_tinted = base.duplicate() as VehicleData
		var mud := Color(0.34, 0.22, 0.12)
		_tinted.color_primary = base.color_primary.lerp(mud, 0.55 * level)
		_tinted.color_secondary = base.color_secondary.lerp(mud, 0.35 * level)
		_tinted.color_rider = base.color_rider.lerp(mud, 0.4 * level)
	return _tinted


func lean_value() -> float:
	return _lean_smooth


func crouch_value() -> float:
	return _crouch()


## 0..1: cuánto se agacha el piloto según la compresión media de la suspensión.
func _crouch() -> float:
	var avg := (moto.rear_susp.compression + moto.front_susp.compression) * 0.5
	return clampf((avg - 0.3) * 2.6, 0.0, 1.0)


## Suelo bajo la moto: x = altura del suelo, y = ángulo de la pendiente (INF si no se conoce).
func _ground() -> Vector2:
	if ground_query.is_valid():
		return ground_query.call(moto.chassis.global_position.x)
	return Vector2(INF, 0.0)
