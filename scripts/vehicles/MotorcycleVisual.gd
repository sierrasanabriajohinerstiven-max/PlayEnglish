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


func setup(p_moto: Motorcycle) -> void:
	moto = p_moto
	z_index = 10


func _process(delta: float) -> void:
	if moto == null:
		return
	_lean_smooth = lerpf(_lean_smooth, moto.intent.lean, minf(1.0, 9.0 * delta))
	queue_redraw()


func _draw() -> void:
	if moto == null or moto.chassis == null:
		return
	BikeArt.draw(self, look if look != null else moto.data, moto.chassis.global_transform,
		moto.rear_wheel.global_position, moto.rear_wheel.rotation,
		moto.front_wheel.global_position, moto.front_wheel.rotation,
		moto.stats.wheel_radius, _lean_smooth, _ground().x, _ground().y, _crouch())


## 0..1: cuánto se agacha el piloto según la compresión media de la suspensión.
func _crouch() -> float:
	var avg := (moto.rear_susp.compression + moto.front_susp.compression) * 0.5
	return clampf((avg - 0.3) * 2.6, 0.0, 1.0)


## Suelo bajo la moto: x = altura del suelo, y = ángulo de la pendiente (INF si no se conoce).
func _ground() -> Vector2:
	if ground_query.is_valid():
		return ground_query.call(moto.chassis.global_position.x)
	return Vector2(INF, 0.0)
