class_name UITheme
extends RefCounted
## Estilo visual futurista común de menús y HUD: paneles de cristal oscuro con
## esquinas cortadas, bordes de neón (ámbar y cian), tipografía moderna del
## sistema. Se construye por código, sin assets. Pensado para táctil.

const BG := Color(0.045, 0.047, 0.055, 1.0)
const PANEL := Color(0.075, 0.078, 0.092, 0.84)
const PANEL_LIGHT := Color(0.125, 0.13, 0.15, 0.9)
const ACCENT := Color(1.0, 0.43, 0.09)           ## Único color de acento: naranja eléctrico.
const ACCENT_DARK := Color(0.82, 0.28, 0.03)
const CYAN := Color(0.8, 0.84, 0.92)             ## (nombre heredado) acero claro para bordes y marcadores neutros.
const GOOD := Color(0.4, 0.92, 0.55)
const BAD := Color(1.0, 0.32, 0.36)
const TEXT := Color(0.96, 0.96, 0.98)
const TEXT_DIM := Color(0.6, 0.62, 0.69)
const GOLD := Color(1.0, 0.82, 0.25)
const SILVER := Color(0.82, 0.85, 0.9)
const BRONZE := Color(0.85, 0.55, 0.3)

const BUTTON_HEIGHT := 76.0

static var _heading: Font = null
static var _body: Font = null


## Fuente de títulos y cifras: gruesa e inclinada (sensación de velocidad).
static func heading_font() -> Font:
	if _heading == null and OS.has_feature("web"):
		_heading = _bundled("res://assets/fonts/BarlowCondensed-BoldItalic.ttf")
	if _heading == null:
		var sf := SystemFont.new()
		sf.font_names = PackedStringArray(["Bahnschrift", "Eurostile", "Impact", "Arial Black", "sans-serif-condensed", "sans-serif"])
		sf.font_weight = 700
		sf.font_italic = true
		sf.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
		_heading = sf
	return _heading


static func body_font() -> Font:
	if _body == null and OS.has_feature("web"):
		_body = _bundled("res://assets/fonts/Barlow-Medium.ttf")
	if _body == null:
		var sf := SystemFont.new()
		sf.font_names = PackedStringArray(["Bahnschrift", "Segoe UI", "Roboto", "sans-serif"])
		sf.font_weight = 500
		_body = sf
	return _body


## En el navegador no hay fuentes del sistema (todo saldría como cuadros): se usa Barlow (licencia OFL), incluida en el juego.
static func _bundled(path: String) -> Font:
	# Al exportar, la fuente importada solo existe como recurso: se carga con load(), no como archivo.
	return load(path) as Font


## Instala la tipografía como predeterminada de toda la interfaz.
static func install() -> void:
	var theme := ThemeDB.get_default_theme()
	theme.default_font = body_font()
	# Barras deslizantes con look neón.
	var track := StyleBoxFlat.new()
	track.bg_color = Color(1, 1, 1, 0.12)
	track.set_corner_radius_all(3)
	track.content_margin_top = 3
	track.content_margin_bottom = 3
	var fill := StyleBoxFlat.new()
	fill.bg_color = ACCENT
	fill.set_corner_radius_all(3)
	fill.content_margin_top = 3
	fill.content_margin_bottom = 3
	theme.set_stylebox("slider", "HSlider", track)
	theme.set_stylebox("grabber_area", "HSlider", fill)
	theme.set_stylebox("grabber_area_highlight", "HSlider", fill)
	var line := StyleBoxFlat.new()
	line.bg_color = Color(0.05, 0.05, 0.06, 0.95)
	line.border_color = Color(1, 1, 1, 0.25)
	line.set_border_width_all(2)
	line.set_corner_radius_all(2)
	line.content_margin_left = 14
	line.content_margin_right = 14
	theme.set_stylebox("normal", "LineEdit", line)
	var focus := line.duplicate() as StyleBoxFlat
	focus.border_color = ACCENT
	theme.set_stylebox("focus", "LineEdit", focus)
	theme.set_color("font_color", "LineEdit", TEXT)
	theme.set_color("font_placeholder_color", "LineEdit", TEXT_DIM)


static func box(fill: Color, radius: int = 18, border: Color = Color(0, 0, 0, 0), border_w: int = 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.set_corner_radius_all(radius)
	s.set_border_width_all(border_w)
	s.border_color = border
	s.content_margin_left = 22
	s.content_margin_right = 22
	s.content_margin_top = 12
	s.content_margin_bottom = 12
	s.anti_aliasing = true
	return s


## Ajusta un botón ya creado (NeonButton o Button estándar).
static func style_button(b: Button, accent: bool = false, font_size: int = 30) -> void:
	if b is NeonButton:
		(b as NeonButton).configure(accent, font_size)
		return
	var base := ACCENT if accent else PANEL_LIGHT
	var text_col := Color(0.1, 0.07, 0.02) if accent else TEXT
	b.add_theme_stylebox_override("normal", box(base))
	b.add_theme_stylebox_override("hover", box(base.lightened(0.12)))
	b.add_theme_stylebox_override("pressed", box(base.darkened(0.15)))
	b.add_theme_color_override("font_color", text_col)
	b.add_theme_font_size_override("font_size", font_size)
	b.custom_minimum_size.y = maxf(b.custom_minimum_size.y, BUTTON_HEIGHT)


static func button(text: String, on_press: Callable, accent: bool = false, font_size: int = 30) -> Button:
	var b := NeonButton.new()
	b.text = text
	b.configure(accent, font_size)
	b.pressed.connect(func() -> void: AudioManager.play_ui(&"click"))
	if on_press.is_valid():
		b.pressed.connect(on_press)
	return b


static func label(text: String, size: int = 26, color: Color = TEXT, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = align
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


## Texto de título/cifra: tipografía gruesa inclinada.
static func title(text: String, size: int = 44, color: Color = ACCENT, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := label(text, size, color, align)
	l.add_theme_font_override("font", heading_font())
	return l


## Texto con contorno oscuro (legible sobre el juego).
static func hud_label(text: String, size: int = 28, color: Color = TEXT) -> Label:
	var l := label(text, size, color)
	l.add_theme_font_override("font", heading_font())
	l.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.07, 0.9))
	l.add_theme_constant_override("outline_size", 7)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func panel(fill: Color = PANEL, _radius: int = 24) -> PanelContainer:
	var p := NeonPanel.new()
	p.fill = fill
	return p


static func full_rect(c: Control) -> void:
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


static func spacer(h: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


## Polígono con las esquinas superior izquierda e inferior derecha cortadas.
static func chamfer(size: Vector2, cut: float) -> PackedVector2Array:
	var c := minf(cut, minf(size.x, size.y) * 0.4)
	return PackedVector2Array([
		Vector2(c, 0), Vector2(size.x, 0), Vector2(size.x, size.y - c),
		Vector2(size.x - c, size.y), Vector2(0, size.y), Vector2(0, c)])
