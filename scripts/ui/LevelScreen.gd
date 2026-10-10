class_name LevelScreen
extends MenuScreen

signal tutorial_requested
## NIVEL: elegir el nivel de inglés (A1 a C1) que usan las palabras de la carrera.

var _picked: String = "A1"
var _cards: HBoxContainer
var _title_label: Label
var _detail_label: Label


func _ready() -> void:
	setup_screen("LEVEL")
	content.add_theme_constant_override("separation", 14)
	content.add_child(UITheme.label("CHOOSE YOUR ENGLISH LEVEL", 30, UITheme.TEXT, HORIZONTAL_ALIGNMENT_CENTER))
	content.add_child(UITheme.label("It changes the words and the time to put them in order.", 20, UITheme.TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER))
	content.add_child(UITheme.spacer(16))
	_cards = HBoxContainer.new()
	_cards.add_theme_constant_override("separation", 16)
	content.add_child(_cards)
	var info := UITheme.panel(UITheme.PANEL)
	content.add_child(info)
	var iv := VBoxContainer.new()
	info.add_child(iv)
	_title_label = UITheme.title("", 26, UITheme.ACCENT)
	iv.add_child(_title_label)
	_detail_label = UITheme.label("", 22, UITheme.TEXT)
	iv.add_child(_detail_label)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(spacer)
	content.add_child(UITheme.button("CONFIRM", _confirm_level, true, 34))
	content.add_child(UITheme.button("WATCH THE TUTORIAL", func() -> void: tutorial_requested.emit(), false, 26))


func on_shown() -> void:
	_picked = EnglishData.level()
	super.on_shown()


func refresh() -> void:
	if _cards == null:
		return
	clear(_cards)
	for lvl in EnglishData.LEVELS:
		var card := VBoxContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_constant_override("separation", 6)
		var b := UITheme.button(lvl, _select.bind(lvl), lvl == _picked, 56)
		b.custom_minimum_size = Vector2(0, 150)
		card.add_child(b)
		card.add_child(UITheme.label(str(EnglishData.NAMES[lvl]), 20, UITheme.TEXT if lvl == _picked else UITheme.TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER))
		_cards.add_child(card)
	var r := EnglishData.letter_range(_picked)
	_title_label.text = "%s  ·  %s" % [_picked, str(EnglishData.NAMES[_picked]).to_upper()]
	_detail_label.text = "Words of %d to %d letters   ·   %d s to order them" % [r.x, r.y, int(EnglishData.ORDER_SECONDS[_picked])]


func _select(lvl: String) -> void:
	_picked = lvl
	refresh()


func _confirm_level() -> void:
	SaveManager.data.settings["english_level"] = _picked
	SaveManager.commit()
	back_requested.emit()
