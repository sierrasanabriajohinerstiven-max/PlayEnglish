class_name RaceRequest
extends RefCounted
## Descripción de la carrera que se va a disputar. Compartida por modo offline
## y online: cambia quien la crea (menú local o servidor), no quien la ejecuta.

var track_id: StringName = &"valle_rojo"
var vehicle_id: StringName = &"rookie"
## Niveles de mejora por categoría { &"engine": 2, ... }. Vacío = sin mejoras.
var upgrade_levels: Dictionary = {}
var mode: StringName = &"race"  # &"race" | &"training"
var fuel_enabled: bool = false
