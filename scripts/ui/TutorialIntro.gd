class_name TutorialIntro
extends Control
## Bienvenida que aparece la primera vez: ofrece el tutorial o saltarlo.

signal accepted
signal skipped


func _ready() -> void:
	UITheme.full_rect(self)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var veil := ColorRect.new()
	UITheme.full_rect(veil)
	veil.color = Color(0.0, 0.0, 0.02, 0.78)
	add_child(veil)
	var center := CenterContainer.new()
	UITheme.full_rect(center)
	add_child(center)
	var panel := UITheme.panel(UITheme.PANEL)
	panel.custom_minimum_size = Vector2(minf(720.0, get_viewport_rect().size.x - 40.0), 0)
	center.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	panel.add_child(v)
	v.add_child(UITheme.title("BIENVENIDO A MOTOSTITH", 38, UITheme.ACCENT, HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(UITheme.label("Aprende a jugar en una pista corta: controles, piruetas y letras.", 24, UITheme.TEXT, HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(UITheme.label("Learn the controls, tricks and letters on a short track.", 20, UITheme.TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER))
	for l in v.get_children():
		if l is Label:
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(UITheme.spacer(8))
	v.add_child(UITheme.button("EMPEZAR EL TUTORIAL", func() -> void: accepted.emit(), true, 34))
	v.add_child(UITheme.button("OMITIR", func() -> void: skipped.emit(), false, 26))
