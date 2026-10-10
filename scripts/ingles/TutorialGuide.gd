class_name TutorialGuide
extends CanvasLayer
## Guía en pantalla: cada paso se da por hecho cuando el jugador hace lo que enseña.

signal finished

const STEPS := [
	{"id": "gas", "es": "Mantén ACELERAR para avanzar.", "en": "Hold ACCELERATE to move forward.", "need": 1.5},
	{"id": "brake", "es": "Ahora FRENA para bajar la velocidad.", "en": "Now BRAKE to slow down.", "need": 0.6},
	{"id": "lean", "es": "INCLÍNATE atrás y adelante para equilibrar la moto.", "en": "LEAN back and forward to balance the bike.", "need": 0.8},
	{"id": "trick", "es": "En un salto, da una VUELTA COMPLETA en el aire y aterriza bien. Eso es una pirueta.", "en": "In a jump, do a FULL FLIP in the air and land safely. That is a trick.", "need": 0.0},
	{"id": "letter", "es": "Recoge una LETRA: forman la palabra de la carrera.", "en": "Pick up a LETTER. They spell the word of the race.", "need": 0.0},
	{"id": "finish", "es": "Llega a la META y ordena la palabra.", "en": "Reach the FINISH and put the word in order.", "need": 0.0},
]

var scene: RaceScene
var english: EnglishRace

var _step := 0
var _held := 0.0
var _finished_race := false
var _done := false
var _count_label: Label
var _es_label: Label
var _en_label: Label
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
	_es_label = UITheme.label("", 24, UITheme.TEXT)
	_es_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_es_label)
	_en_label = UITheme.label("", 19, UITheme.TEXT_DIM)
	_en_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_en_label)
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
		_count_label.text = "TUTORIAL COMPLETO"
		_es_label.text = "¡Listo! Ya sabes jugar."
		_en_label.text = "Done! You know how to play."
		_keys_label.text = ""
		_paint_dots()
		finished.emit()
		return
	_show_step()


func _show_step() -> void:
	var s: Dictionary = STEPS[_step]
	_count_label.text = "TUTORIAL  ·  PASO %d DE %d" % [_step + 1, STEPS.size()]
	var both := EnglishData.level() in ["A1", "A2"]
	_es_label.text = str(s.es) if both else str(s.en)
	_en_label.text = str(s.en) if both else ""
	_en_label.visible = both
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
			return "Botón ACELERAR" if touch else "Tecla W o flecha arriba"
		"brake":
			return "Botón FRENAR" if touch else "Tecla S o flecha abajo"
		"lean", "trick":
			return "Botones de inclinar" if touch else "Teclas A y D (o flechas izquierda y derecha)"
		_:
			return ""
