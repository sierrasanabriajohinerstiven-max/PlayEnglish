class_name KeyCap
extends PanelContainer
## Tecla dibujada en pantalla: se ilumina mientras se pulsa la acción que muestra.

var action: StringName = &""
var caption: String = ""
var pressed: bool = false

var _idle: StyleBoxFlat
var _lit: StyleBoxFlat
var _label: Label


static func make(p_caption: String, p_action: StringName) -> KeyCap:
	var k := KeyCap.new()
	k.caption = p_caption
	k.action = p_action
	return k


func _ready() -> void:
	custom_minimum_size = Vector2(64, 64)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_idle = UITheme.box(Color(0.16, 0.17, 0.2, 0.95), 12, UITheme.TEXT_DIM, 3)
	_lit = UITheme.box(UITheme.ACCENT, 12, UITheme.TEXT, 3)
	_label = UITheme.label(caption, 30, UITheme.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_label)
	_apply()


func _process(_delta: float) -> void:
	var now := action != &"" and Input.is_action_pressed(action)
	if now != pressed:
		pressed = now
		_apply()


func _apply() -> void:
	add_theme_stylebox_override("panel", _lit if pressed else _idle)
