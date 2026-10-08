class_name Customization
extends RefCounted
## Personalización visual de cada moto: color de pintura y del traje del piloto.
## Es solo estética (no afecta a la física ni al servidor). El índice 0 de cada
## paleta conserva los colores originales de la moto.

const PAINTS: Array[Dictionary] = [
	{"name": "ORIGINAL", "color": Color(0, 0, 0, 0)},
	{"name": "NARANJA", "color": Color(1.0, 0.43, 0.09)},
	{"name": "ROJO", "color": Color(0.85, 0.15, 0.15)},
	{"name": "AZUL", "color": Color(0.14, 0.4, 0.9)},
	{"name": "VERDE", "color": Color(0.16, 0.65, 0.3)},
	{"name": "AMARILLO", "color": Color(0.97, 0.8, 0.12)},
	{"name": "BLANCO", "color": Color(0.93, 0.93, 0.95)},
	{"name": "NEGRO", "color": Color(0.14, 0.14, 0.17)},
	{"name": "MORADO", "color": Color(0.5, 0.25, 0.8)},
]

const SUITS: Array[Dictionary] = [
	{"name": "ORIGINAL", "color": Color(0, 0, 0, 0)},
	{"name": "NARANJA", "color": Color(0.98, 0.5, 0.1)},
	{"name": "ROJO", "color": Color(0.8, 0.14, 0.16)},
	{"name": "AZUL", "color": Color(0.16, 0.42, 0.88)},
	{"name": "VERDE", "color": Color(0.2, 0.62, 0.32)},
	{"name": "AMARILLO", "color": Color(0.95, 0.82, 0.18)},
	{"name": "BLANCO", "color": Color(0.9, 0.9, 0.93)},
	{"name": "NEGRO", "color": Color(0.16, 0.16, 0.19)},
	{"name": "MORADO", "color": Color(0.52, 0.28, 0.8)},
]


static func choice(p: PlayerData, vehicle_id: StringName) -> Dictionary:
	var c: Dictionary = p.customization.get(String(vehicle_id), {})
	return {"paint": clampi(int(c.get("paint", 0)), 0, PAINTS.size() - 1), "suit": clampi(int(c.get("suit", 0)), 0, SUITS.size() - 1)}


static func set_choice(p: PlayerData, vehicle_id: StringName, paint: int, suit: int) -> void:
	p.customization[String(vehicle_id)] = {"paint": clampi(paint, 0, PAINTS.size() - 1), "suit": clampi(suit, 0, SUITS.size() - 1)}


## Copia de `v` con los colores del jugador; si no hay cambios devuelve `v` tal cual.
static func apply(p: PlayerData, v: VehicleData) -> VehicleData:
	if v == null:
		return null
	var c := choice(p, v.id)
	return with_indices(v, c.paint, c.suit)


## Igual que apply() pero con índices recibidos (p. ej. por red): se acotan siempre.
static func with_indices(v: VehicleData, paint: int, suit: int) -> VehicleData:
	if v == null:
		return null
	var c := {"paint": clampi(paint, 0, PAINTS.size() - 1), "suit": clampi(suit, 0, SUITS.size() - 1)}
	if c.paint == 0 and c.suit == 0:
		return v
	var out := v.duplicate() as VehicleData
	if c.paint > 0:
		var col: Color = PAINTS[c.paint].color
		out.color_primary = col
		# El color secundario (carenado/pantalones) se mantiene salvo que choque con la pintura.
		if out.color_secondary.get_luminance() > 0.8 or absf(out.color_secondary.get_luminance() - col.get_luminance()) < 0.12:
			out.color_secondary = Color(0.1, 0.1, 0.12) if col.get_luminance() > 0.35 else Color(0.85, 0.85, 0.88)
	if c.suit > 0:
		out.color_rider = SUITS[c.suit].color
	return out
