class_name TouchControls
extends Control
## Cuatro botones táctiles grandes (pulgares en horizontal):
##   izquierda: INCLINAR ATRÁS / INCLINAR ADELANTE
##   derecha:   FRENAR / ACELERAR
## Soporta multitoque real: cada dedo se asigna a un botón y se reasigna al arrastrar.
## Inyecta las mismas acciones que el teclado, así el resto del juego no distingue.

const MARGIN := 28.0
const GAP := 22.0
const HIT_PAD := 14.0
const BASE_HEIGHT := 720.0

## Para probar en PC: trata el ratón como un dedo.
var mouse_emulation: bool = false

var _buttons: Array[Dictionary] = []   # { action, label, rect, kind }
var _fingers: Dictionary = {}          # índice de dedo → índice de botón
var _press: Dictionary = {}            # acción → 0..1 (animación visual)
var _held: Dictionary = {}             # acción → bool (lo que hemos pulsado nosotros)
var _style_up: StyleBoxFlat
var _style_down: StyleBoxFlat
var _laid_out_size: Vector2 = Vector2.ZERO


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	_style_up = _make_style(Color(1, 1, 1, 0.16), Color(1, 1, 1, 0.55))
	_style_down = _make_style(Color(1, 0.85, 0.2, 0.42), Color(1, 0.9, 0.4, 0.95))
	resized.connect(_layout)
	_layout()


func _make_style(fill: Color, border: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.border_color = border
	s.set_border_width_all(4)
	s.set_corner_radius_all(30)
	s.anti_aliasing = true
	return s


func _layout() -> void:
	_laid_out_size = size
	if size.y <= 1.0:
		_buttons.clear()
		return
	var k := size.y / BASE_HEIGHT
	var small := Vector2(170.0, 150.0) * k
	var big := Vector2(210.0, 190.0) * k
	var m := MARGIN * k
	var g := GAP * k
	var y_small := size.y - m - small.y
	var y_big := size.y - m - big.y
	_buttons = [
		{"action": InputConfig.LEAN_BACK, "label": "ATRÁS", "kind": "left",
			"rect": Rect2(m, y_small, small.x, small.y)},
		{"action": InputConfig.LEAN_FORWARD, "label": "ADELANTE", "kind": "right",
			"rect": Rect2(m + small.x + g, y_small, small.x, small.y)},
		{"action": InputConfig.BRAKE, "label": "FRENAR", "kind": "square",
			"rect": Rect2(size.x - m - big.x - g - small.x, y_small, small.x, small.y)},
		{"action": InputConfig.ACCELERATE, "label": "ACELERAR", "kind": "up",
			"rect": Rect2(size.x - m - big.x, y_big, big.x, big.y)},
	]
	queue_redraw()


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event is InputEventScreenTouch:
		var e := make_input_local(event) as InputEventScreenTouch
		_finger(e.index, e.position, e.pressed)
	elif event is InputEventScreenDrag:
		var e := make_input_local(event) as InputEventScreenDrag
		_finger(e.index, e.position, true)
	elif mouse_emulation and event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var e := make_input_local(event) as InputEventMouseButton
		_finger(-1, e.position, e.pressed)
	elif mouse_emulation and event is InputEventMouseMotion and (event.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
		var e := make_input_local(event) as InputEventMouseMotion
		_finger(-1, e.position, true)


func _finger(index: int, pos: Vector2, down: bool) -> void:
	if down:
		var hit := _button_at(pos)
		if hit >= 0:
			_fingers[index] = hit
		else:
			_fingers.erase(index)
	else:
		_fingers.erase(index)
	_sync_actions()


func _button_at(pos: Vector2) -> int:
	var best := -1
	var best_dist := INF
	for i in _buttons.size():
		var r: Rect2 = (_buttons[i]["rect"] as Rect2).grow(HIT_PAD)
		if r.has_point(pos):
			var d := r.get_center().distance_squared_to(pos)
			if d < best_dist:
				best_dist = d
				best = i
	return best


func _sync_actions() -> void:
	var active := {}
	for b: int in _fingers.values():
		active[_buttons[b]["action"]] = true
	for btn in _buttons:
		var action: StringName = btn["action"]
		var want := active.has(action)
		var have: bool = _held.get(action, false)
		if want and not have:
			Input.action_press(action)
		elif have and not want:
			Input.action_release(action)
		_held[action] = want
	queue_redraw()


## Suelta todo (al pausar o perder foco) para no dejar el acelerador atascado.
func release_all() -> void:
	_fingers.clear()
	_sync_actions()


func _exit_tree() -> void:
	release_all()


func _process(delta: float) -> void:
	# Animación de pulsación: cada botón se hunde y se ilumina con suavidad.
	var moving := false
	for btn in _buttons:
		var action: StringName = btn["action"]
		var target := 1.0 if _held.get(action, false) else 0.0
		var cur: float = _press.get(action, 0.0)
		if not is_equal_approx(cur, target):
			_press[action] = move_toward(cur, target, delta * 9.0)
			moving = true
	if moving:
		queue_redraw()


func _draw() -> void:
	if size != _laid_out_size:
		_layout()  # El tamaño llega después de _ready en algunos casos.
	if _buttons.is_empty():
		return
	for btn in _buttons:
		var press: float = _press.get(btn["action"], 0.0)
		var rect: Rect2 = btn["rect"]
		var shrink := rect.size * 0.05 * press
		var r := Rect2(rect.position + shrink, rect.size - shrink * 2.0)
		_draw_button(r, press)
		_draw_icon(btn["kind"], r, press)
		var font := UITheme.heading_font()
		var fs := maxi(12, int(r.size.y * 0.14))
		draw_string(font, Vector2(r.position.x, r.end.y - r.size.y * 0.1), btn["label"],
			HORIZONTAL_ALIGNMENT_CENTER, r.size.x, fs, Color(1, 1, 1, 0.55 + 0.4 * press))


## Botón de cristal oscuro con esquinas cortadas; el borde y el relleno se vuelven naranjas al pulsar.
func _draw_button(rect: Rect2, press: float) -> void:
	var poly := UITheme.chamfer(rect.size, 22.0)
	var pts := PackedVector2Array()
	for p in poly:
		pts.append(p + rect.position)
	var idle := Color(0.06, 0.06, 0.075, 0.5)
	var fill := idle.lerp(Color(UITheme.ACCENT.r, UITheme.ACCENT.g, UITheme.ACCENT.b, 0.72), press)
	var edge := Color(1, 1, 1, 0.5).lerp(UITheme.ACCENT.lightened(0.25), press)
	draw_colored_polygon(pts, fill)
	var outline := pts.duplicate()
	outline.append(pts[0])
	draw_polyline(outline, Color(edge.r, edge.g, edge.b, 0.06 + 0.2 * press), 9.0, true)
	draw_polyline(outline, Color(edge.r, edge.g, edge.b, 0.55 + 0.4 * press), 2.5, true)
	draw_line(rect.position + Vector2(24.0, 3.0), rect.position + Vector2(rect.size.x - 6.0, 3.0), Color(1, 1, 1, 0.12), 2.0)


func _draw_icon(kind: String, rect: Rect2, press: float) -> void:
	var c := rect.get_center() + Vector2(0.0, -rect.size.y * 0.1)
	var r := minf(rect.size.x, rect.size.y) * 0.24
	var col := Color(1, 1, 1, 0.7 + 0.3 * press)
	var w := maxf(4.0, r * 0.28)
	match kind:
		"left":   # doble chevrón: inclinar atrás
			for k in 2:
				var o := Vector2((k - 0.5) * r * 0.9, 0.0)
				draw_polyline(PackedVector2Array([c + o + Vector2(r * 0.5, -r), c + o + Vector2(-r * 0.4, 0), c + o + Vector2(r * 0.5, r)]), col, w, true)
		"right":
			for k in 2:
				var o := Vector2((k - 0.5) * r * 0.9, 0.0)
				draw_polyline(PackedVector2Array([c + o + Vector2(-r * 0.5, -r), c + o + Vector2(r * 0.4, 0), c + o + Vector2(-r * 0.5, r)]), col, w, true)
		"up":     # triple chevrón: acelerar
			for k in 3:
				var o := Vector2(0.0, (k - 1) * r * 0.75)
				draw_polyline(PackedVector2Array([c + o + Vector2(-r, r * 0.35), c + o + Vector2(0, -r * 0.45), c + o + Vector2(r, r * 0.35)]), Color(col.r, col.g, col.b, col.a * (0.45 + 0.27 * k)), w * 1.1, true)
		"square": # freno: dos barras
			draw_rect(Rect2(c + Vector2(-r * 0.75, -r * 0.8), Vector2(r * 0.55, r * 1.6)), col)
			draw_rect(Rect2(c + Vector2(r * 0.2, -r * 0.8), Vector2(r * 0.55, r * 1.6)), col)
