class_name TutorialGuide
extends CanvasLayer
## Guía en pantalla: cada paso se da por hecho cuando el jugador hace lo que enseña.

signal finished

const STEPS := [
	{"id": "gas", "text": "Press and hold the GAS key. Your bike goes faster!", "need": 1.5,
		"keys": [["W", InputConfig.ACCELERATE], ["↑", InputConfig.ACCELERATE]], "touch": "Touch: GAS button"},
	{"id": "brake", "text": "Now press the BRAKE key. Your bike slows down.", "need": 0.6,
		"keys": [["S", InputConfig.BRAKE], ["↓", InputConfig.BRAKE]], "touch": "Touch: BRAKE button"},
	{"id": "lean", "text": "Press A to lean back and D to lean forward.", "need": 0.8,
		"keys": [["A", InputConfig.LEAN_BACK], ["D", InputConfig.LEAN_FORWARD]], "touch": "Touch: LEAN buttons"},
	{"id": "trick", "text": "Jump from a ramp. Lean in the air to do a FULL FLIP, then land well!", "need": 0.0,
		"keys": [["A", InputConfig.LEAN_BACK], ["D", InputConfig.LEAN_FORWARD]], "touch": "Touch: LEAN buttons"},
	{"id": "letter", "text": "Pick up a LETTER. Letters make the secret word.", "need": 0.0, "keys": [], "touch": ""},
	{"id": "finish", "text": "Go to the FINISH. Then put the letters in order.", "need": 0.0, "keys": [], "touch": ""},
]

var scene: RaceScene
var english: EnglishRace

var _step := 0
var _held := 0.0
var _finished_race := false
var _done := false
var _count_label: Label
var _text_label: Label
var _keys_label: Label
var _keys_row: HBoxContainer
var _bar: ProgressBar
var _dots: HBoxContainer


func setup(p_scene: RaceScene, p_english: EnglishRace) -> void:
	scene = p_scene
	english = p_english
	scene.race.race_finished.connect(func(_r: RaceResult) -> void: _finished_race = true)


func _ready() -> void:
	layer = 32
	var vs := get_viewport().get_visible_rect().size
	var root := Control.new()
	UITheme.full_rect(root)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	var panel := UITheme.panel(Color(0.05, 0.05, 0.06, 0.86))
	panel.custom_minimum_size = Vector2(minf(760.0, vs.x - 40.0), 0)
	panel.position = Vector2((vs.x - minf(760.0, vs.x - 40.0)) * 0.5, 14.0)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	panel.add_child(v)
	_count_label = UITheme.label("", 17, UITheme.ACCENT)
	v.add_child(_count_label)
	_text_label = UITheme.label("", 26, UITheme.TEXT)
	_text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_text_label)
	_keys_row = HBoxContainer.new()
	_keys_row.add_theme_constant_override("separation", 10)
	v.add_child(_keys_row)
	_keys_label = UITheme.label("", 17, UITheme.GOLD)
	v.add_child(_keys_label)
	_bar = ProgressBar.new()
	_bar.custom_minimum_size = Vector2(0, 10)
	_bar.max_value = 1.0
	_bar.show_percentage = false
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.add_theme_stylebox_override("fill", UITheme.box(UITheme.GOOD, 5))
	_bar.add_theme_stylebox_override("background", UITheme.box(Color(0.2, 0.2, 0.24, 0.9), 5))
	v.add_child(_bar)
	_dots = HBoxContainer.new()
	_dots.add_theme_constant_override("separation", 6)
	v.add_child(_dots)
	_show_step()


func _physics_process(delta: float) -> void:
	if _done or scene == null or scene.moto == null or not scene.race.is_racing():
		return
	var s: Dictionary = STEPS[_step]
	match s.id:
		"gas":
			_hold(delta, Input.is_action_pressed(InputConfig.ACCELERATE), s.need)
		"brake":
			_hold(delta, Input.is_action_pressed(InputConfig.BRAKE), s.need)
		"lean":
			_hold(delta, Input.is_action_pressed(InputConfig.LEAN_BACK) or Input.is_action_pressed(InputConfig.LEAN_FORWARD), s.need)
		"trick":
			if english.tricks >= 1:
				_next()
		"letter":
			if english.picked.size() >= 1:
				_next()
		"finish":
			if _finished_race:
				_next()


func _hold(delta: float, pressed: bool, need: float) -> void:
	if not pressed:
		return
	_held += delta
	_bar.value = minf(_held / need, 1.0)
	if _held >= need:
		_next()


func _next() -> void:
	AudioManager.play_sfx(&"checkpoint")
	_held = 0.0
	_bar.value = 0.0
	_step += 1
	if _step >= STEPS.size():
		_done = true
		_count_label.text = "COACH SAM"
		_text_label.text = "Great job, rider! You are ready to race."
		_keys_label.text = ""
		_clear_keys()
		_bar.visible = false
		_paint_dots()
		finished.emit()
		return
	_show_step()


func _show_step() -> void:
	var s: Dictionary = STEPS[_step]
	_count_label.text = "COACH SAM  ·  STEP %d OF %d" % [_step + 1, STEPS.size()]
	_text_label.text = str(s.text)
	_clear_keys()
	var touch := GameManager.show_touch_controls
	_keys_label.text = str(s.touch) if touch else ""
	if not touch:
		for k: Array in s.keys:
			_keys_row.add_child(KeyCap.make(str(k[0]), k[1]))
	_bar.visible = float(s.need) > 0.0
	_bar.value = 0.0
	_paint_dots()


func _paint_dots() -> void:
	for c in _dots.get_children():
		c.queue_free()
	for i in STEPS.size():
		var d := ColorRect.new()
		d.custom_minimum_size = Vector2(26, 6)
		d.color = UITheme.GOOD if i < _step or _done else (UITheme.ACCENT if i == _step else UITheme.TEXT_DIM)
		_dots.add_child(d)


func _clear_keys() -> void:
	for c in _keys_row.get_children():
		c.queue_free()
