class_name TutorialStory
extends Control
## Historia de bienvenida, en inglés sencillo, que explica cómo es una carrera.

signal accepted
signal skipped

const PAGES := [
	{"title": "WELCOME TO WORD VALLEY", "text": "Hi, rider! I am Coach Sam. Welcome to Word Valley. Here, you learn English on a motorbike."},
	{"title": "THE RACE", "text": "Ride to the finish line. Go fast, but do not fall! If you fall, you start again."},
	{"title": "THE LETTERS", "text": "There are letters on the track. Pick them up! Together, they make a secret word."},
	{"title": "THE TRICKS", "text": "Jump and flip in the air. Land well! You get NITRO and coins. Nitro makes your bike fast."},
	{"title": "THE FINISH", "text": "At the finish, put the letters in order. Right word? More coins! Use coins in the Garage to buy a better bike."},
	{"title": "LET'S PRACTICE", "text": "Follow my steps on a short track. Ready, rider?"},
]

var _page := 0
var _title: Label
var _text: Label
var _dots: HBoxContainer
var _next: Button


func _ready() -> void:
	UITheme.full_rect(self)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var veil := ColorRect.new()
	UITheme.full_rect(veil)
	veil.color = Color(0.0, 0.0, 0.02, 0.82)
	add_child(veil)
	var center := CenterContainer.new()
	UITheme.full_rect(center)
	add_child(center)
	var panel := UITheme.panel(UITheme.PANEL)
	panel.custom_minimum_size = Vector2(minf(760.0, get_viewport_rect().size.x - 40.0), 0)
	center.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	panel.add_child(v)
	v.add_child(UITheme.label("COACH SAM", 20, UITheme.GOLD, HORIZONTAL_ALIGNMENT_CENTER))
	_title = UITheme.title("", 40, UITheme.ACCENT, HORIZONTAL_ALIGNMENT_CENTER)
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_title)
	_text = UITheme.label("", 28, UITheme.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.custom_minimum_size = Vector2(0, 150)
	v.add_child(_text)
	_dots = HBoxContainer.new()
	_dots.alignment = BoxContainer.ALIGNMENT_CENTER
	_dots.add_theme_constant_override("separation", 8)
	v.add_child(_dots)
	_next = UITheme.button("NEXT", _advance, true, 34)
	v.add_child(_next)
	v.add_child(UITheme.button("SKIP", func() -> void: skipped.emit(), false, 24))
	_show_page()


func _advance() -> void:
	if _page >= PAGES.size() - 1:
		accepted.emit()
		return
	_page += 1
	_show_page()


func _show_page() -> void:
	var p: Dictionary = PAGES[_page]
	_title.text = str(p.title)
	_text.text = str(p.text)
	_next.text = "START" if _page == PAGES.size() - 1 else "NEXT"
	for c in _dots.get_children():
		c.queue_free()
	for i in PAGES.size():
		var d := ColorRect.new()
		d.custom_minimum_size = Vector2(26, 6)
		d.color = UITheme.ACCENT if i == _page else UITheme.TEXT_DIM
		_dots.add_child(d)
