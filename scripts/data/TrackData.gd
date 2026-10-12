class_name TrackData
extends Resource
## Definición de una pista: perfil, superficies, checkpoints y metadatos.
## El perfil se genera de forma determinista (TrackProfile) para que cliente
## y servidor obtengan exactamente el mismo terreno.

## Nivel de inglés activo (0 = A1 ... 4 = C1): decide qué piezas de la pista existen (TrackSegment.min_level).
## Por defecto todas, para que servidor y pruebas vean la pista completa.
static var active_level: int = 4

@export var id: StringName = &"valle_rojo"
@export var display_name: String = "Red Valley"
@export_multiline var description: String = ""
## 1 (fácil) .. 5 (extremo).
@export_range(1, 5) var difficulty: int = 1
@export var unlock_cost: int = 0
@export var unlocked_by_default: bool = false
## Pista que hay que haber completado antes de poder comprar esta ("" = ninguna).
@export var requires_track: StringName = &""
## Posición en la lista de pistas (menor = antes). Las pistas se desbloquean en este orden.
@export var order: int = 0

@export_group("Hazards")
## Aceleración del viento (px/s²): negativa = en contra de la moto. 0 = sin viento.
@export var wind: float = 0.0
## Fracción de gasolina que se gasta por segundo a todo gas. 0 = sin gasolina. Los checkpoints rellenan el tanque.
@export var fuel_drain: float = 0.0
## Gravedad relativa (1 = normal, 0.3 = Luna).
@export_range(0.05, 2.0) var gravity_scale: float = 1.0
## Monedas base por completar la pista.
@export var reward_coins: int = 150
## Tiempo de referencia (s). Superarlo da bonificación.
@export var par_time: float = 100.0
@export var music_id: StringName = &""
@export var ambient_id: StringName = &""
## Bioma: decide las capas del fondo (valle, desierto...). Ver TexturedBackdrop.BIOMES.
@export var biome: StringName = &"valle"
## Altura de las montañas (px) que se suman al relieve fuera de saltos, puentes y túneles. 0 = sin montañas.
@export var mountain: float = 0.0
## Largo de una vuelta (px) y dónde empieza cada vuelta: solo en la copia "desenrollada" de la pista.
@export var lap_length: float = 0.0
@export var lap_marks: PackedFloat32Array = PackedFloat32Array()

## Cilindrada mínima (cc) de la moto, con sus mejoras, para correr en esta pista. 0 = cualquiera.
@export var required_cc: int = 0
## Vueltas a la pista (la carrera termina al completar todas).
@export var laps: int = 1
## Qué hay bajo la tierra: stones, bones, ice, crystals, lava, craters, pipes o shells.
@export var underground: StringName = &"stones"

@export_group("Profile")
@export var segments: Array[TrackSegment] = []
@export var zones: Array[SurfaceZone] = []
## Distancia plana inicial (px) antes del primer segmento, donde sale la moto.
@export var start_length: float = 500.0
## Distancia plana final (px) tras la meta.
@export var end_length: float = 600.0
## Separación aproximada entre checkpoints (px).
@export var checkpoint_spacing: float = 5000.0

@export_group("Coins")
## x de cada grupo de monedas (cada grupo = `coins_per_group` monedas en fila sobre el suelo).
@export var coin_groups: PackedFloat32Array = PackedFloat32Array()
@export var coins_per_group: int = 5
@export var coin_spacing: float = 48.0
@export var coin_height: float = 80.0
## x de cada bidón de nitro: se recoge como una moneda y da impulso extra.
@export var nitro_xs: PackedFloat32Array = PackedFloat32Array()
@export var nitro_height: float = 120.0

@export_group("Shortcuts")
## Atajos elevados, de cuatro en cuatro: x donde acaba la rampa de despegue, largo de la plataforma, cuánto
## más abajo que el borde de la rampa queda su superficie (px) y nivel de inglés mínimo (0 = A1 ... 4 = C1).
@export var shortcuts: PackedFloat32Array = PackedFloat32Array()
## Distancia entre el borde de la rampa y el inicio de la plataforma.
@export var shortcut_gap: float = 450.0

@export_group("Bridges")
## Puentes de cuerdas sobre cañones o huecos, de tres en tres: x donde empieza, largo y nivel de inglés mínimo.
## Quedan a la altura del borde del cañón.
@export var bridges: PackedFloat32Array = PackedFloat32Array()
## Imagen de la tarjeta del mapa en el menú (res://...). Vacío = solo el perfil.
@export var card_image: String = ""

@export_group("Tunnels")
## Túneles, de tres en tres: x de entrada, x de salida y nivel de inglés mínimo (0 = A1 ... 4 = C1). Solo decoración:
## techo de roca y luces sobre un tramo del camino.
@export var tunnels: PackedFloat32Array = PackedFloat32Array()

@export_group("Props")
## Decorado animado, de seis en seis: tipo (WorldProp.Kind), x, altura sobre el suelo (px), escala, recorrido y nivel mínimo.
@export var props: PackedFloat32Array = PackedFloat32Array()
@export var prop_tint: Color = Color(0.85, 0.8, 0.9)

@export_group("Ambience")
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


## Copia de la pista con todas las vueltas una detrás de otra (copiar y pegar): la moto siempre avanza hacia delante.
func unrolled() -> TrackData:
	if laps <= 1:
		return self
	var u := duplicate(true) as TrackData
	var len := 0.0
	for s in segments:
		len += s.length
	var segs: Array[TrackSegment] = []
	var zs: Array[SurfaceZone] = []
	var marks := PackedFloat32Array()
	for l in laps:
		var off := float(l) * len
		for s in segments:
			segs.append(s.duplicate() as TrackSegment)
		if l > 0:
			marks.append(start_length + off)
			if not zones.is_empty():
				zs.append(SurfaceZone.make(start_length + off, zones[0].terrain_id))
		for z in zones:
			if l == 0 or z.start_x > start_length:
				zs.append(SurfaceZone.make(z.start_x + off, z.terrain_id))
	u.segments = segs
	u.zones = zs
	u.lap_length = len
	u.lap_marks = marks
	u.nitro_xs = _repeat(nitro_xs, len, 1, [0])
	u.coin_groups = _repeat(coin_groups, len, 1, [0])
	u.props = _repeat(props, len, 6, [1])
	u.tunnels = _repeat(tunnels, len, 3, [0, 1])
	u.bridges = _repeat(bridges, len, 3, [0])
	u.shortcuts = _repeat(shortcuts, len, 4, [0])
	return u


func _repeat(arr: PackedFloat32Array, len: float, stride: int, x_idx: Array) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for l in laps:
		var i := 0
		while i + stride <= arr.size():
			for k in stride:
				var v := arr[i + k]
				if x_idx.has(k):
					v += float(l) * len
				out.append(v)
			i += stride
	return out
