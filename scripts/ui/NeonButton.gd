class_name NeonButton
extends Button
## Botón futurista: cristal oscuro con esquinas cortadas, borde de neón que se
## ilumina al pasar el cursor / enfocar, y variante "accent" naranja. Dibuja su
## propio texto (el del Button se oculta) para controlar la tipografía.

var accent: bool = false
var font_px: int = 30
var _glow: float = 0.0
var _tween: Tween


func configure(p_accent: bool, p_font_px: int) -> void:
	accent = p_accent
	font_px = p_font_px
	custom_minimum_size.y = maxf(custom_minimum_size.y, UITheme.BUTTON_HEIGHT)
	queue_redraw()


func _ready() -> void:
	focus_mode = Control.FOCUS_ALL
	for state in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_disabled_color", "font_focus_color", "font_hover_pressed_color"]:
		add_theme_color_override(c, Color(0, 0, 0, 0))
	mouse_entered.connect(_set_glow_target.bind(1.0))
	mouse_exited.connect(func() -> void: _set_glow_target(1.0 if has_focus() else 0.0))
	focus_entered.connect(_set_glow_target.bind(1.0))
	focus_exited.connect(func() -> void: _set_glow_target(1.0 if is_hovered() else 0.0))
	button_down.connect(_squash.bind(0.97))
	button_up.connect(_squash.bind(1.0))
	resized.connect(func() -> void:
		pivot_offset = size * 0.5
		queue_redraw())


## Micro-interacción: el botón se encoge al pulsar y recupera su tamaño con rebote.
func _squash(to: float) -> void:
	pivot_offset = size * 0.5
	var tw := create_tween()
	tw.tween_property(self, "scale", Vector2(to, to), 0.09 if to < 1.0 else 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	queue_redraw()


func _set_glow_target(v: float) -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	_tween.tween_method(_set_glow, _glow, v, 0.12)


func _set_glow(v: float) -> void:
	_glow = v
	queue_redraw()


func _draw() -> void:
	var s := size
	if s.x < 4.0 or s.y < 4.0:
		return
	var poly := UITheme.chamfer(s, 14.0)
	var pressed_now := button_pressed or (is_pressed() and not disabled)
	var top: Color
	var bottom: Color
	var border: Color
	var text_col: Color
	if disabled:
		top = Color(0.11, 0.11, 0.125, 0.85)
		bottom = Color(0.08, 0.08, 0.09, 0.85)
		border = Color(0.4, 0.4, 0.45, 0.5)
		text_col = Color(0.48, 0.49, 0.54)
	elif accent:
		top = Color(1.0, 0.56, 0.2).lerp(Color(1.0, 0.68, 0.3), _glow * 0.6)
		bottom = Color(0.96, 0.36, 0.06).lerp(Color(1.0, 0.45, 0.1), _glow * 0.6)
		border = Color(1.0, 0.78, 0.55)
		text_col = Color(0.1, 0.04, 0.0)
	else:
		top = Color(0.15, 0.155, 0.18, 0.88).lerp(Color(0.22, 0.225, 0.26, 0.95), _glow)
		bottom = Color(0.08, 0.085, 0.1, 0.88).lerp(Color(0.12, 0.125, 0.15, 0.95), _glow)
		border = Color(1, 1, 1).lerp(UITheme.ACCENT, _glow)
		text_col = UITheme.TEXT
	if pressed_now:
		top = top.darkened(0.2)
		bottom = bottom.darkened(0.2)
	var cols := PackedColorArray()
	for p in poly:
		cols.append(top if p.y < s.y * 0.5 else bottom)
	draw_polygon(poly, cols)
	# Resplandor del borde (más intenso con el foco) y borde nítido.
	var outline := poly.duplicate()
	outline.append(poly[0])
	if not disabled:
		draw_polyline(outline, Color(border.r, border.g, border.b, 0.04 + 0.2 * _glow), 8.0, true)
	draw_polyline(outline, Color(border.r, border.g, border.b, (0.18 + 0.7 * _glow) if not accent else 0.9), 2.0, true)
	# Barra de acento a la izquierda y brillo superior.
	if not accent and not disabled:
		draw_rect(Rect2(0, s.y * 0.2 - 6.0 * _glow, 4.0 + 5.0 * _glow, s.y * 0.6 + 12.0 * _glow), UITheme.ACCENT)
	draw_line(Vector2(16.0, 2.0), Vector2(s.x - 4.0, 2.0), Color(1, 1, 1, 0.14), 1.5)
	if has_focus() and not disabled:
		draw_polyline(outline, Color(1, 1, 1, 0.55), 1.2, true)
	# Texto (varias líneas centradas) con la tipografía de títulos.
	var font := UITheme.heading_font()
	var lines := text.split("\n")
	var line_h := font_px * 1.15
	var y := (s.y - line_h * lines.size()) * 0.5 + font_px * 0.88
	if pressed_now:
		y += 1.5
	for i in lines.size():
		var fs := font_px if i == 0 else int(font_px * 0.78)
		var col := text_col if i == 0 else Color(text_col.r, text_col.g, text_col.b, text_col.a * 0.78)
		draw_string(font, Vector2(0, y + i * line_h * (1.0 if i == 0 else 0.92)), lines[i], HORIZONTAL_ALIGNMENT_CENTER, s.x, fs, col)
