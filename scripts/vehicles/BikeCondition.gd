class_name BikeCondition
extends RefCounted
## Estado de la moto durante la carrera: daño acumulado, piezas que se han caído, suciedad
## (barro) y sangre del piloto. La moto sigue siendo funcional aunque pierda piezas:
## solo cambia su aspecto. Se reinicia al empezar cada carrera.

signal part_lost(part: StringName)

## Pieza y daño acumulado (0..1) a partir del cual se desprende.
const PARTS: Array = [
	[&"front_fender", 0.16], [&"rear_fender", 0.30], [&"front_plate", 0.42],
	[&"side_plate", 0.55], [&"exhaust", 0.70], [&"shroud", 0.86],
]

var damage: float = 0.0
var lost: Dictionary = {}
var dirt: float = 0.0
var blood: float = 0.0


func hit(amount: float) -> void:
	if amount <= 0.0:
		return
	damage = minf(1.0, damage + amount)
	for entry: Array in PARTS:
		var part: StringName = entry[0]
		if damage >= float(entry[1]) and not lost.has(part):
			lost[part] = true
			part_lost.emit(part)


func add_dirt(amount: float) -> void:
	dirt = clampf(dirt + amount, 0.0, 1.0)


func add_blood(amount: float) -> void:
	blood = clampf(blood + amount, 0.0, 1.0)


func reset() -> void:
	damage = 0.0
	lost.clear()
	dirt = 0.0
	blood = 0.0


## Datos para dibujar (BikeArt los lee sin conocer esta clase).
func look() -> Dictionary:
	return {"lost": lost, "damage": damage, "dirt": dirt, "blood": blood}
