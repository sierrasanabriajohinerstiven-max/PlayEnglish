class_name SurfaceZone
extends Resource
## Tramo de pista con un tipo de terreno. Va de `start_x` hasta el inicio de la
## siguiente zona (o el final de la pista).

@export var start_x: float = 0.0
@export var terrain_id: StringName = &"dirt"


static func make(p_start_x: float, p_terrain_id: StringName) -> SurfaceZone:
	var z := SurfaceZone.new()
	z.start_x = p_start_x
	z.terrain_id = p_terrain_id
	return z
