class_name TrackData
extends Resource
## Definición de una pista: perfil, superficies, checkpoints y metadatos.
## El perfil se genera de forma determinista (TrackProfile) para que cliente
## y servidor obtengan exactamente el mismo terreno.

@export var id: StringName = &"valle_rojo"
@export var display_name: String = "Valle Rojo"
@export_multiline var description: String = ""
## 1 (fácil) .. 5 (extremo).
@export_range(1, 5) var difficulty: int = 1
@export var unlock_cost: int = 0
@export var unlocked_by_default: bool = false
## Pista que hay que haber completado antes de poder comprar esta ("" = ninguna).
@export var requires_track: StringName = &""
## Monedas base por completar la pista.
@export var reward_coins: int = 150
## Tiempo de referencia (s). Superarlo da bonificación.
@export var par_time: float = 100.0
@export var music_id: StringName = &""
@export var ambient_id: StringName = &""

@export_group("Perfil")
@export var segments: Array[TrackSegment] = []
@export var zones: Array[SurfaceZone] = []
## Distancia plana inicial (px) antes del primer segmento, donde sale la moto.
@export var start_length: float = 500.0
## Distancia plana final (px) tras la meta.
@export var end_length: float = 600.0
## Separación aproximada entre checkpoints (px).
@export var checkpoint_spacing: float = 5000.0

@export_group("Monedas")
## x de cada grupo de monedas (cada grupo = `coins_per_group` monedas en fila sobre el suelo).
@export var coin_groups: PackedFloat32Array = PackedFloat32Array()
@export var coins_per_group: int = 5
@export var coin_spacing: float = 48.0
@export var coin_height: float = 80.0

@export_group("Ambiente")
@export var sky_top: Color = Color(0.36, 0.6, 0.86)
@export var sky_bottom: Color = Color(0.98, 0.82, 0.62)
@export var far_color: Color = Color(0.74, 0.5, 0.45)
@export var near_color: Color = Color(0.62, 0.36, 0.34)
@export var water_color: Color = Color(0.38, 0.55, 0.62, 0.72)   ## Agua turbia de los charcos (refleja el cielo).


## Longitud horizontal total de la pista en px (inicio + segmentos + final).
func total_length() -> float:
	var total := start_length + end_length
	for s in segments:
		total += s.length
	return total


## x de la línea de meta.
func finish_x() -> float:
	return total_length() - end_length
