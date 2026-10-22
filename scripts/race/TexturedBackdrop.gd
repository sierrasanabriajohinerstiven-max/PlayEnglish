class_name TexturedBackdrop
extends RefCounted
## Capas ilustradas del fondo por bioma, con parallax. El cielo, el sol y las nubes los pinta Backdrop.

const DIR := "res://assets/art/fondos/"

## Cada bioma: capa lejana y cercana. `*_par` = cuánto se mueven respecto a la cámara,
## `*_h` = alto de la capa como fracción de la pantalla, `*_base` = dónde queda su base (fracción del alto).
const BIOMES := {
	&"valle": {"far": "valle_far", "near": "valle_near", "far_par": 0.05, "near_par": 0.4,
		"far_h": 0.46, "near_h": 0.36, "far_base": 0.80, "near_base": 0.86},
	&"desierto": {"far": "desierto_far", "near": "desierto_near", "far_par": 0.05, "near_par": 0.4,
		"far_h": 0.34, "near_h": 0.42, "far_base": 0.80, "near_base": 0.87},
	&"nieve": {"far": "nieve_far", "near": "nieve_near", "far_par": 0.05, "near_par": 0.4,
		"far_h": 0.42, "near_h": 0.40, "far_base": 0.80, "near_base": 0.87},
	&"noche": {"far": "noche_far", "near": "noche_near", "far_par": 0.05, "near_par": 0.4,
		"far_h": 0.44, "near_h": 0.38, "far_base": 0.80, "near_base": 0.87},
	&"halloween": {"far": "noche_far", "near": "noche_near", "far_par": 0.05, "near_par": 0.4,
		"far_h": 0.44, "near_h": 0.38, "far_base": 0.80, "near_base": 0.87},
	&"navidad": {"far": "nieve_far", "near": "nieve_near", "far_par": 0.05, "near_par": 0.4,
		"far_h": 0.42, "near_h": 0.40, "far_base": 0.80, "near_base": 0.87},
	&"ciudad": {"far": "noche_far", "near": "noche_near", "far_par": 0.05, "near_par": 0.4,
		"far_h": 0.44, "near_h": 0.38, "far_base": 0.80, "near_base": 0.87, "tint": Color(1.0, 0.62, 0.95)},
	&"playa": {"far": "desierto_far", "near": "desierto_near", "far_par": 0.05, "near_par": 0.4,
		"far_h": 0.34, "near_h": 0.42, "far_base": 0.80, "near_base": 0.87, "tint": Color(0.75, 1.0, 1.0)},
	&"estadio": {"far": "valle_far", "near": "valle_near", "far_par": 0.05, "near_par": 0.4,
		"far_h": 0.46, "near_h": 0.36, "far_base": 0.80, "near_base": 0.86, "tint": Color(0.82, 0.88, 1.0)},
	&"selva": {"far": "noche_far", "far_par": 0.05, "near_par": 0.4,
		"far_h": 0.44, "near_h": 0.36, "far_base": 0.80, "near_base": 0.86, "tint": Color(0.55, 1.0, 0.6)},
	&"cavernas": {"far": "noche_far", "far_par": 0.05, "near_par": 0.4,
		"far_h": 0.48, "near_h": 0.38, "far_base": 0.82, "near_base": 0.87, "tint": Color(0.5, 0.85, 1.0)},
	&"cielo": {"far": "nieve_far", "far_par": 0.05, "near_par": 0.4,
		"far_h": 0.40, "near_h": 0.30, "far_base": 0.84, "near_base": 0.88, "tint": Color(0.85, 0.9, 1.0)},
	&"piramide": {"far": "desierto_far", "near": "desierto_near", "far_par": 0.05, "near_par": 0.4,
		"far_h": 0.34, "near_h": 0.42, "far_base": 0.80, "near_base": 0.87, "tint": Color(1.0, 0.85, 0.65)},
	&"fabrica": {"far": "noche_far", "far_par": 0.05, "near_par": 0.4,
		"far_h": 0.44, "near_h": 0.38, "far_base": 0.80, "near_base": 0.87, "tint": Color(1.0, 0.65, 0.4)},
	&"oceano": {"far": "desierto_far", "far_par": 0.05, "near_par": 0.4,
		"far_h": 0.40, "near_h": 0.42, "far_base": 0.86, "near_base": 0.87, "tint": Color(0.3, 0.85, 1.0)},
	&"volcan": {"far": "noche_far", "far_par": 0.05, "near_par": 0.4,
		"far_h": 0.46, "near_h": 0.38, "far_base": 0.82, "near_base": 0.87, "tint": Color(1.0, 0.42, 0.28)},
	&"otono": {"far": "valle_far", "far_par": 0.05, "near_par": 0.4,
		"far_h": 0.44, "near_h": 0.36, "far_base": 0.82, "near_base": 0.86, "tint": Color(1.0, 0.7, 0.38)},
	&"sakura": {"far": "nieve_far", "far_par": 0.05, "near_par": 0.4,
		"far_h": 0.42, "near_h": 0.4, "far_base": 0.82, "near_base": 0.87, "tint": Color(1.0, 0.8, 0.94)},
	&"sabana": {"far": "desierto_far", "far_par": 0.05, "near_par": 0.4,
		"far_h": 0.3, "near_h": 0.42, "far_base": 0.82, "near_base": 0.87, "tint": Color(1.0, 0.95, 0.55)},
	# El parque usa de momento las capas del valle (su arte propio queda por hacer).
	&"parque": {"far": "valle_far", "near": "valle_near", "far_par": 0.05, "near_par": 0.4,
		"far_h": 0.46, "near_h": 0.36, "far_base": 0.80, "near_base": 0.86},
}

static var _cache: Dictionary = {}


static func _tex(name: String) -> Texture2D:
	if not _cache.has(name):
		_cache[name] = load(DIR + name + ".png")
	return _cache[name]


static func has_layers(t: TrackData) -> bool:
	return BIOMES.has(t.biome)


static func paint(canvas: Control, size: Vector2, cam: Vector2, t: TrackData) -> void:
	var biome: Dictionary = BIOMES.get(t.biome, BIOMES[&"valle"])
	canvas.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var tint: Color = biome.get("tint", Color.WHITE)
	# Las capas quedan fijas en vertical (solo se desplazan en horizontal con el parallax): si siguieran la altura
	# de la cámara o del suelo, el fondo subiría y bajaría con cada bache.
	_layer(canvas, size, cam, _tex(biome.far), float(biome.far_par), float(biome.far_h), float(biome.far_base), Color(1, 1, 1, 0.95) * tint)
	if biome.has("near"):
		_layer(canvas, size, cam, _tex(biome.near), float(biome.near_par), float(biome.near_h), float(biome.near_base), tint)
	_mist(canvas, size, cam, biome, t)


## Difumina el borde inferior de las capas: en cañones se ve niebla con fondo, no un recorte.
static func _mist(canvas: Control, size: Vector2, cam: Vector2, biome: Dictionary, t: TrackData) -> void:
	var base: float = float(biome.far_base)
	var top := size.y * base - size.y * 0.13
	var col := t.sky_bottom.lerp(t.far_color, 0.5).darkened(0.35)
	var mid := top + size.y * 0.14
	canvas.draw_polygon(PackedVector2Array([Vector2(0, top), Vector2(size.x, top), Vector2(size.x, mid), Vector2(0, mid)]),
		PackedColorArray([Color(col, 0.0), Color(col, 0.0), Color(col, 0.95), Color(col, 0.95)]))
	canvas.draw_rect(Rect2(0, mid, size.x, size.y), Color(col, 0.95))


static func _layer(canvas: Control, size: Vector2, cam: Vector2, tx: Texture2D, par: float, height_frac: float, base_frac: float, tint: Color) -> void:
	if tx == null:
		return
	var h := size.y * height_frac
	var w := tx.get_width() * h / tx.get_height()
	# El fondo casi no sube ni baja con la altura de la cámara: si lo hiciera, al bajar una cuesta la franja de
	# rocas y cactus se despegaría del suelo y parecería "terreno volando".
	var y := size.y * base_frac - h - clampf(cam.y * par * 0.01, -10.0, 10.0)
	var x := -fposmod(cam.x * par, w)
	while x < size.x:
		canvas.draw_texture_rect(tx, Rect2(x, y, w, h), false, tint)
		x += w
