class_name Suspension
extends RefCounted
## Estado de la suspensión de una rueda (0 = extendida, 1 = comprimida). La fuerza del muelle
## la calcula VerletRig; aquí solo se guarda lo que leen los efectos y el piloto.

var compression: float = 0.0
var last_force: float = 0.0
