class_name OrderScreen
extends CanvasLayer
## En la meta: ordenar las letras de la palabra antes de que se acabe el tiempo.

signal finished(correct: bool)

const TILE := Vector2(96, 96)
const NOTE_NORMAL := "Put every letter in its place"
const NOTE_MISSING := "You missed letters on the track. The word cannot be completed: no rewards"
const NOTE_LATE := "Time is up: you can still order it, but with no bonus"

var _word: String = ""
var _tile_letters: Array[String] = []
var _tile_btns: Array[Button] = []
var _slot_btns: Array[Button] = []
var _placed: Array[int] = []
var _confirm: Button
var _timer_bar: TimerBar
var _left: float = 0.0
var _total: float = 1.0
var _done: bool = false
var _timed_out: bool = false
var _missing: bool = false
var _note: Label


func _ready() -> void:
	layer = 75
	process_mode = Node.PROCESS_MODE_ALWAYS


func open(word: String, meaning: String, collected: Array[bool], seconds: int) -> void:
	_word = word.to_upper()
	_left = float(seconds)
	_total = float(seconds)
	var root := Control.new()
	UITheme.full_rect(root)
	add_child(root)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	UITheme.full_rect(dim)
	root.add_child(dim)
	var center := CenterContainer.new()
	UITheme.full_rect(center)
	root.add_child(center)
	var panel := UITheme.panel(UITheme.PANEL, 30)
	panel.custom_minimum_size = Vector2(780, 0)
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	panel.add_child(box)

	box.add_child(UITheme.title("PUT THE WORD IN ORDER", 44, UITheme.TEXT, HORIZONTAL_ALIGNMENT_CENTER))
	box.add_child(UITheme.label("%d letters  ·  %s" % [_word.length(), meaning], 22, UITheme.TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER))
	_timer_bar = TimerBar.new()
	box.add_child(_timer_bar)

	var slots := HBoxContainer.new()
	slots.alignment = BoxContainer.ALIGNMENT_CENTER
	slots.add_theme_constant_override("separation", 12)
	box.add_child(slots)
	for i in _word.length():
		var s := UITheme.button("", _remove_slot.bind(i), false, 56)
		s.custom_minimum_size = TILE
		slots.add_child(s)
		_slot_btns.append(s)

	_tile_letters = _shuffled(_got(collected))
	_missing = _tile_letters.size() < _word.length()
	var tiles := HBoxContainer.new()
	tiles.alignment = BoxContainer.ALIGNMENT_CENTER
	tiles.add_theme_constant_override("separation", 12)
	box.add_child(tiles)
	for i in _tile_letters.size():
		var t := UITheme.button(_tile_letters[i], _pick.bind(i), false, 56)
		t.custom_minimum_size = TILE
		tiles.add_child(t)
		_tile_btns.append(t)
	_note = UITheme.label(NOTE_MISSING if _missing else NOTE_NORMAL, 18, UITheme.TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER)
	box.add_child(_note)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	box.add_child(row)
	var clear_btn := UITheme.button("CLEAR", _remove_last, false, 28)
	clear_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(clear_btn)
	_confirm = UITheme.button("SKIP" if _missing else "CONFIRM", cancel if _missing else _submit, true, 28)
	_confirm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_confirm)
	_refresh()
	if _tile_btns.is_empty():
		_confirm.grab_focus()
	else:
		_tile_btns[0].grab_focus()


## Solo las letras que se recogieron en la pista.
func _got(collected: Array[bool]) -> String:
	var out := ""
	for i in _word.length():
		if collected[i]:
			out += _word[i]
	return out


func _shuffled(word: String) -> Array[String]:
	var letters: Array[String] = []
	for i in word.length():
		letters.append(word[i])
	for _try in 12:
		letters.shuffle()
		if "".join(letters) != word:
			break
	return letters


func _pick(tile: int) -> void:
	if _done or tile in _placed or _placed.size() >= _word.length():
		return
	_placed.append(tile)
	_refresh()


func _remove_slot(slot: int) -> void:
	if _done or slot >= _placed.size():
		return
	_placed.remove_at(slot)
	_refresh()


func _remove_last() -> void:
	if not _placed.is_empty():
		_remove_slot(_placed.size() - 1)


func _submit() -> void:
	if _done or _placed.size() != _word.length():
		return
	var guess := ""
	for t in _placed:
		guess += _tile_letters[t]
	_finish(guess == _word and not _timed_out)


func cancel() -> void:
	_finish(false)


func _finish(ok: bool) -> void:
	if _done:
		return
	_done = true
	finished.emit(ok)


func _refresh() -> void:
	for i in _slot_btns.size():
		_slot_btns[i].text = _tile_letters[_placed[i]] if i < _placed.size() else ""
		_slot_btns[i].queue_redraw()
	for i in _tile_btns.size():
		_tile_btns[i].disabled = i in _placed
		_tile_btns[i].queue_redraw()
	_confirm.disabled = not _missing and _placed.size() != _word.length()
	_confirm.queue_redraw()


func _process(delta: float) -> void:
	if _done:
		return
	_left -= delta
	_timer_bar.value = clampf(_left / _total, 0.0, 1.0)
	_timer_bar.queue_redraw()
	if _left <= 0.0 and not _timed_out:
		_timed_out = true
		if not _missing:
			_note.text = NOTE_LATE
		_note.add_theme_color_override("font_color", UITheme.BAD)


func _unhandled_key_input(event: InputEvent) -> void:
	if _done or not (event is InputEventKey):
		return
	get_viewport().set_input_as_handled()
	var k := event as InputEventKey
	if not k.pressed or k.echo:
		return
	if k.keycode == KEY_BACKSPACE:
		_remove_last()
	elif k.keycode == KEY_ENTER or k.keycode == KEY_KP_ENTER:
		_submit()
	else:
		var ch := OS.get_keycode_string(k.keycode)
		for i in _tile_letters.size():
			if ch.length() == 1 and _tile_letters[i] == ch and not (i in _placed):
				_pick(i)
				break


class TimerBar extends Control:
	var value: float = 1.0

	func _init() -> void:
		custom_minimum_size = Vector2(0, 12)

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(1, 1, 1, 0.14))
		draw_rect(Rect2(Vector2.ZERO, Vector2(size.x * clampf(value, 0.0, 1.0), size.y)), UITheme.ACCENT)
