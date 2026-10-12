class_name UpgradeData
extends Resource
## Categoría de mejora con varios niveles. Cada nivel modifica de verdad las
## estadísticas físicas (VehicleStats): `mods` multiplica y `adds` suma, por nivel.

@export var id: StringName = &"engine"
@export var display_name: String = "Engine"
@export_multiline var description: String = ""
@export var order: int = 0
@export var max_level: int = 5
## Coste en monedas de comprar el nivel 1, 2, 3...
@export var costs: PackedInt32Array = PackedInt32Array([200, 400, 700, 1100, 1600])
## { stat: fracción por nivel }  p. ej. {&"engine_torque": 0.07} → +7 % por nivel.
@export var mods: Dictionary = {}
## { stat: incremento por nivel } para stats que se suman (stability, loose_traction).
@export var adds: Dictionary = {}


## Coste del siguiente nivel, o -1 si ya está al máximo.
func cost_for(current_level: int) -> int:
	if current_level >= max_level or current_level >= costs.size():
		return -1
	return costs[current_level]
