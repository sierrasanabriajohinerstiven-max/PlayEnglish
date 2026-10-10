class_name TutorialGuide
extends CanvasLayer
## Guía en pantalla: cada paso se da por hecho cuando el jugador hace lo que enseña.

signal finished

const STEPS := [
	{"id": "gas", "text": "Hold GAS to ride forward.", "need": 1.5},
	{"id": "brake", "text": "Good! Now BRAKE to slow down.", "need": 0.6},
	{"id": "lean", "text": "LEAN back and forward to keep your balance.", "need": 0.8},
	{"id": "trick", "text": "Jump and do a FULL FLIP in the air. Land well. That is a trick!", "need": 0.0},
	{"id": "letter", "text": "Pick up a LETTER. Letters make the secret word.", "need": 0.0},
	{"id": "finish", "text": "Go to the FINISH. Then put the letters in order.", "need": 0.0},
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
	_keys_label = UITheme.label("", 17, UITheme.GOLD)
	v.add_child(_keys_label)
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
	if _held >= need:
		_next()


func _next() -> void:
	AudioManager.play_sfx(&"checkpoint")
	_held = 0.0
	_step += 1
	if _step >= STEPS.size():
		_done = true
		_count_label.text = "COACH SAM"
		_text_label.text = "Great job, rider! You are ready to race."
		_keys_label.text = ""
		_paint_dots()
		finished.emit()
		return
	_show_step()


func _show_step() -> void:
	var s: Dictionary = STEPS[_step]
	_count_label.text = "COACH SAM  ·  STEP %d OF %d" % [_step + 1, STEPS.size()]
	_text_label.text = str(s.text)
	_keys_label.text = _controls_hint(str(s.id))
	_paint_dots()


func _paint_dots() -> void:
	for c in _dots.get_children():
		c.queue_free()
	for i in STEPS.size():
		var d := ColorRect.new()
		d.custom_minimum_size = Vector2(26, 6)
		d.color = UITheme.GOOD if i < _step or _done else (UITheme.ACCENT if i == _step else UITheme.TEXT_DIM)
		_dots.add_child(d)


func _controls_hint(id: String) -> String:
	var touch := GameManager.show_touch_controls
	match id:
		"gas":
			return "Touch: GAS button" if touch else "Key: W or Up arrow"
		"brake":
			return "Touch: BRAKE button" if touch else "Key: S or Down arrow"
		"lean", "trick":
			return "Touch: LEAN buttons" if touch else "Keys: A and D (or Left and Right arrows)"
		_:
			return ""
