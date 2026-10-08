class_name MenuScreen
extends Control
## Base de las pantallas de menú: cabecera con título y monedas, zona de
## contenido y botón ATRÁS. Las subclases añaden su contenido a `content`
## y reaccionan a `refresh()` cuando cambian los datos del jugador.

signal back_requested

var content: VBoxContainer
var title_label: Label

var _coins_label: Label
var _toast: Label
var _toast_tween: Tween
var _back_button: Button


func setup_screen(title: String, back_text: String = "ATRÁS") -> void:
	UITheme.full_rect(self)
	var margin := MarginContainer.new()
	UITheme.full_rect(margin)
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 48)
	margin.add_theme_constant_override("margin_top", 16)
	margin.add_theme_constant_override("margin_bottom", 16)
	add_child(margin)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	margin.add_child(root)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 22)
	_back_button = UITheme.button("< " + back_text, func() -> void: back_requested.emit(), false, 26)
	_back_button.custom_minimum_size = Vector2(190, 64)
	header.add_child(_back_button)
	title_label = UITheme.title(title, 46, UITheme.ACCENT)
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(title_label)
	var badge := UITheme.panel(UITheme.PANEL_LIGHT)
	var bh := HBoxContainer.new()
	bh.add_theme_constant_override("separation", 10)
	badge.add_child(bh)
	var icon := CoinIcon.new()
	icon.custom_minimum_size = Vector2(30, 30)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bh.add_child(icon)
	_coins_label = UITheme.title("", 30, UITheme.GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	_coins_label.custom_minimum_size.x = 90
	bh.add_child(_coins_label)
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(badge)
	root.add_child(header)

	content = VBoxContainer.new()
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(content)

	_toast = UITheme.label("", 28, UITheme.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	_toast.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_toast.size = Vector2(900, 50)
	_toast.position = Vector2(-450, -120)
	_toast.modulate.a = 0.0
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_toast.add_theme_constant_override("outline_size", 8)
	add_child(_toast)

	SaveManager.changed.connect(_on_data_changed)
	_update_coins()


func _on_data_changed() -> void:
	_update_coins()
	refresh()


func _update_coins() -> void:
	_coins_label.text = "%d" % SaveManager.data.coins


## Las subclases reconstruyen aquí lo que dependa del perfil.
func refresh() -> void:
	pass


## Pantalla visible: da el foco al botón principal.
func on_shown() -> void:
	_update_coins()
	refresh()
	_back_button.grab_focus()


func toast(text: String, color: Color = UITheme.TEXT) -> void:
	_toast.text = text
	_toast.add_theme_color_override("font_color", color)
	if _toast_tween != null and _toast_tween.is_valid():
		_toast_tween.kill()
	_toast.modulate.a = 1.0
	_toast_tween = create_tween()
	_toast_tween.tween_interval(1.6)
	_toast_tween.tween_property(_toast, "modulate:a", 0.0, 0.4)


## Atajo para que ESC / "atrás" vuelva en cualquier pantalla.
func _unhandled_key_input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		back_requested.emit()
		get_viewport().set_input_as_handled()


func clear(container: Node) -> void:
	for c in container.get_children():
		container.remove_child(c)
		c.queue_free()
