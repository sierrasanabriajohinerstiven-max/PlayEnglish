class_name LetterPickup
extends Area2D
## Letra de la palabra de la carrera, recogible como una moneda.

signal picked(index: int)

const RADIUS := 26.0

var index: int = 0
var letter: String = ""
var taken: bool = false
var style: StringName = &"moneda"

var _t: float = 0.0


func build(p_index: int, p_letter: String, world_pos: Vector2) -> void:
	index = p_index
	letter = p_letter
	position = world_pos
	_t = float(p_index)
	collision_layer = 0
	collision_mask = PhysLayers.VEHICLES
	monitoring = true
	monitorable = false
	var shape := CircleShape2D.new()
	shape.radius = RADIUS + 12.0
	var cs := CollisionShape2D.new()
	cs.shape = shape
	add_child(cs)
	body_entered.connect(_on_body_entered)
	z_index = 5


func _on_body_entered(body: Node2D) -> void:
	if taken or not (body is Chassis):
		return
	taken = true
	hide()
	set_deferred("monitoring", false)
	picked.emit(index)


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


## Cada bioma tiene su propia letra: tablilla de piedra, cristal, nube, bronce...
static func style_for(biome: StringName) -> StringName:
	match biome:
		&"selva":
			return &"piedra"
		&"cavernas":
			return &"cristal"
		&"cielo":
			return &"nube"
		&"piramide":
			return &"jeroglifo"
		&"fabrica":
			return &"engranaje"
		&"oceano":
			return &"perla"
		&"nieve", &"navidad":
			return &"hielo"
		&"noche", &"halloween":
			return &"fantasma"
		&"luna":
			return &"placa"
		&"ciudad":
			return &"neon"
		&"volcan":
			return &"lava"
		&"otono":
			return &"hoja"
		&"sakura":
			return &"flor"
		&"sabana":
			return &"madera"
		_:
			return &"moneda"


static func draw_tile(c: CanvasItem, kind: StringName, letter: String, t: float) -> void:
	var font := UITheme.heading_font()
	var ink := Color(0.23, 0.16, 0.02)
	var r := RADIUS
	match kind:
		&"piedra":
			c.draw_circle(Vector2.ZERO, r + 12.0, Color(0.5, 0.9, 0.5, 0.12))
			c.draw_rect(Rect2(-r, -r, r * 2.0, r * 2.0), Color(0.45, 0.45, 0.42))
			c.draw_rect(Rect2(-r + 4.0, -r + 4.0, r * 2.0 - 8.0, r * 2.0 - 8.0), Color(0.6, 0.6, 0.55))
			c.draw_rect(Rect2(-r, -r, r * 2.0, r * 2.0), Color(0.08, 0.1, 0.06), false, 3.0)
			c.draw_rect(Rect2(-r, r - 8.0, r * 2.0, 8.0), Color(0.25, 0.5, 0.2))
			ink = Color(0.12, 0.2, 0.1)
		&"cristal":
			c.draw_circle(Vector2.ZERO, r + 14.0, Color(0.6, 0.8, 1.0, 0.18 + 0.06 * sin(t * 4.0)))
			var d := PackedVector2Array([Vector2(0, -r - 6.0), Vector2(r, -4.0), Vector2(r * 0.6, r), Vector2(-r * 0.6, r), Vector2(-r, -4.0)])
			c.draw_colored_polygon(d, Color(0.55, 0.8, 1.0))
			c.draw_colored_polygon(PackedVector2Array([Vector2(0, -r - 6.0), Vector2(r, -4.0), Vector2(0, 2.0)]), Color(0.85, 0.95, 1.0))
			c.draw_polyline(d + PackedVector2Array([d[0]]), Color(0.05, 0.1, 0.25), 3.0)
			ink = Color(0.05, 0.12, 0.3)
		&"nube":
			for k in [[-14.0, 4.0, 17.0], [0.0, -6.0, 21.0], [15.0, 5.0, 16.0], [0.0, 8.0, 19.0]]:
				c.draw_circle(Vector2(k[0], k[1]), k[2], Color(1, 1, 1))
			c.draw_circle(Vector2(0.0, 6.0), 26.0, Color(0.85, 0.92, 1.0, 0.35))
			ink = Color(0.2, 0.35, 0.6)
		&"jeroglifo":
			c.draw_rect(Rect2(-r, -r - 4.0, r * 2.0, r * 2.0 + 8.0), Color(0.82, 0.65, 0.38))
			c.draw_rect(Rect2(-r, -r - 4.0, r * 2.0, r * 2.0 + 8.0), Color(0.3, 0.18, 0.05), false, 3.0)
			c.draw_rect(Rect2(-r + 4.0, -r, r * 2.0 - 8.0, r * 2.0), Color(0.95, 0.8, 0.3), false, 2.0)
			ink = Color(0.3, 0.16, 0.04)
		&"engranaje":
			for k in 10:
				var a := TAU * float(k) / 10.0 + t * 0.6
				c.draw_circle(Vector2(cos(a), sin(a)) * (r + 3.0), 5.5, Color(0.65, 0.42, 0.18))
			c.draw_circle(Vector2.ZERO, r, Color(0.78, 0.52, 0.22))
			c.draw_circle(Vector2.ZERO, r - 5.0, Color(0.9, 0.68, 0.32))
			c.draw_arc(Vector2.ZERO, r, 0.0, TAU, 28, Color(0.2, 0.1, 0.03), 2.5)
			ink = Color(0.25, 0.12, 0.03)
		&"perla":
			c.draw_circle(Vector2.ZERO, r + 12.0, Color(0.6, 1.0, 1.0, 0.16))
			c.draw_circle(Vector2.ZERO, r, Color(0.92, 0.95, 1.0))
			c.draw_circle(Vector2(-8.0, -9.0), 9.0, Color(1, 1, 1, 0.8))
			c.draw_arc(Vector2.ZERO, r, 0.0, TAU, 28, Color(0.3, 0.6, 0.75), 3.0)
			ink = Color(0.1, 0.35, 0.5)
		&"hielo":
			c.draw_rect(Rect2(-r, -r, r * 2.0, r * 2.0), Color(0.75, 0.92, 1.0, 0.95))
			c.draw_rect(Rect2(-r, -r, r * 2.0, r * 2.0), Color(0.2, 0.45, 0.7), false, 3.0)
			c.draw_line(Vector2(-r + 5.0, -r + 5.0), Vector2(-r + 16.0, -r + 5.0), Color.WHITE, 3.0)
			ink = Color(0.1, 0.3, 0.55)
		&"fantasma":
			c.draw_circle(Vector2.ZERO, r + 14.0, Color(0.6, 0.35, 1.0, 0.18))
			c.draw_circle(Vector2.ZERO, r, Color(0.35, 0.18, 0.55))
			c.draw_circle(Vector2.ZERO, r - 4.0, Color(0.55, 0.3, 0.85))
			ink = Color(1.0, 0.9, 0.5)
		&"placa":
			c.draw_rect(Rect2(-r, -r, r * 2.0, r * 2.0), Color(0.7, 0.72, 0.78))
			c.draw_rect(Rect2(-r, -r, r * 2.0, r * 2.0), Color(0.15, 0.17, 0.25), false, 3.0)
			for k in [[-r + 5.0, -r + 5.0], [r - 5.0, -r + 5.0], [-r + 5.0, r - 5.0], [r - 5.0, r - 5.0]]:
				c.draw_circle(Vector2(k[0], k[1]), 2.5, Color(0.2, 0.22, 0.3))
			ink = Color(0.1, 0.12, 0.2)
		&"lava":
			c.draw_circle(Vector2.ZERO, r + 14.0, Color(1.0, 0.4, 0.1, 0.2 + 0.08 * sin(t * 5.0)))
			c.draw_rect(Rect2(-r, -r, r * 2.0, r * 2.0), Color(0.12, 0.1, 0.11))
			c.draw_rect(Rect2(-r, -r, r * 2.0, r * 2.0), Color(1.0, 0.45, 0.1), false, 3.0)
			c.draw_line(Vector2(-r + 4.0, r - 8.0), Vector2(-4.0, r - 14.0), Color(1.0, 0.6, 0.15), 3.0)
			ink = Color(1.0, 0.75, 0.3)
		&"hoja":
			var leaf := PackedVector2Array([Vector2(0, -r - 6.0), Vector2(r, -4.0), Vector2(r * 0.7, r * 0.8), Vector2(0, r), Vector2(-r * 0.7, r * 0.8), Vector2(-r, -4.0)])
			c.draw_colored_polygon(leaf, Color(0.92, 0.45, 0.1))
			c.draw_polyline(leaf + PackedVector2Array([leaf[0]]), Color(0.45, 0.2, 0.05), 3.0)
			c.draw_line(Vector2(0, -r), Vector2(0, r), Color(0.6, 0.28, 0.06), 2.0)
			ink = Color(0.3, 0.12, 0.02)
		&"flor":
			for k in 5:
				var a := TAU * float(k) / 5.0 - PI * 0.5
				c.draw_circle(Vector2(cos(a), sin(a)) * r * 0.62, r * 0.55, Color(1.0, 0.72, 0.84))
			c.draw_circle(Vector2.ZERO, r * 0.7, Color(1.0, 0.88, 0.93))
			ink = Color(0.7, 0.2, 0.4)
		&"madera":
			c.draw_rect(Rect2(-r, -r, r * 2.0, r * 2.0), Color(0.72, 0.5, 0.26))
			c.draw_rect(Rect2(-r, -r, r * 2.0, r * 2.0), Color(0.3, 0.18, 0.08), false, 3.0)
			for k in 3:
				c.draw_line(Vector2(-r + 4.0, -r + 12.0 + float(k) * 16.0), Vector2(r - 4.0, -r + 12.0 + float(k) * 16.0), Color(0.45, 0.3, 0.14, 0.6), 1.5)
			ink = Color(0.25, 0.14, 0.05)
		&"neon":
			c.draw_circle(Vector2.ZERO, r + 14.0, Color(1.0, 0.3, 0.85, 0.2))
			c.draw_rect(Rect2(-r, -r, r * 2.0, r * 2.0), Color(0.1, 0.05, 0.2))
			c.draw_rect(Rect2(-r, -r, r * 2.0, r * 2.0), Color(1.0, 0.35, 0.85), false, 3.5)
			ink = Color(0.4, 1.0, 1.0)
		_:
			c.draw_circle(Vector2.ZERO, r + 12.0, Color(1.0, 0.82, 0.25, 0.16))
			c.draw_circle(Vector2.ZERO, r, Color(0.48, 0.35, 0.06))
			c.draw_circle(Vector2.ZERO, r - 3.0, UITheme.GOLD)
			c.draw_arc(Vector2.ZERO, r - 8.0, 0.0, TAU, 32, Color(1.0, 0.94, 0.67), 2.0, true)
	var w := font.get_string_size(letter, HORIZONTAL_ALIGNMENT_CENTER, -1, 32).x
	c.draw_string(font, Vector2(-w * 0.5, 11.0), letter, HORIZONTAL_ALIGNMENT_LEFT, -1, 32, ink)


func _draw() -> void:
	draw_set_transform(Vector2(0.0, sin(_t * 3.0) * 4.0))
	draw_tile(self, style, letter, _t)
