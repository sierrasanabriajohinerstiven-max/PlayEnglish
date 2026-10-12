class_name WordHUD
extends CanvasLayer
## Panel de la palabra, barra de nitro y aviso de piruetas durante la carrera.

var _level_label: Label
var _slots: WordSlots
var _mean_label: Label
var _nitro: NitroBar
var _trick_box: VBoxContainer
var _trick_main: Label
var _trick_sub: Label
var _trick_coins: Label
var _trick_tween: Tween


func _ready() -> void:
	layer = 31
	var vs := get_viewport().get_visible_rect().size
	var root := Control.new()
	UITheme.full_rect(root)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	var word_panel := UITheme.panel(Color(0.05, 0.05, 0.06, 0.72))
	word_panel.position = Vector2(18, 150)
	word_panel.custom_minimum_size = Vector2(300, 0)
	word_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(word_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	word_panel.add_child(v)
	_level_label = UITheme.label("", 17, UITheme.TEXT_DIM)
	v.add_child(_level_label)
	_slots = WordSlots.new()
	v.add_child(_slots)
	_mean_label = UITheme.label("", 16, UITheme.TEXT_DIM)
	v.add_child(_mean_label)

	var nitro_panel := UITheme.panel(Color(0.05, 0.05, 0.06, 0.72))
	nitro_panel.position = Vector2(18, vs.y - 88)
	nitro_panel.custom_minimum_size = Vector2(300, 0)
	nitro_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(nitro_panel)
	var nv := VBoxContainer.new()
	nv.add_theme_constant_override("separation", 4)
	nitro_panel.add_child(nv)
	nv.add_child(UITheme.label("NITRO", 16, UITheme.TEXT_DIM))
	_nitro = NitroBar.new()
	nv.add_child(_nitro)

	_trick_box = VBoxContainer.new()
	_trick_box.custom_minimum_size = Vector2(900, 0)
	_trick_box.position = Vector2((vs.x - 900.0) * 0.5, 110)
	_trick_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_trick_box.modulate.a = 0.0
	root.add_child(_trick_box)
	_trick_main = UITheme.hud_label("", 92, UITheme.ACCENT)
	_trick_sub = UITheme.hud_label("", 34, UITheme.TEXT)
	_trick_coins = UITheme.hud_label("", 24, UITheme.GOLD)
	for l: Label in [_trick_main, _trick_sub, _trick_coins]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_trick_box.add_child(l)


func set_word(level: String, length: int, meaning: String, picked: Array[String]) -> void:
	_level_label.text = "WORD  ·  %s" % level
	_slots.count = length
	_slots.letters = picked.duplicate()
	_slots.queue_redraw()
	_mean_label.text = meaning


## Centro de la casilla i del panel, en pantalla.
func slot_center(i: int) -> Vector2:
	var n := maxi(_slots.count, 1)
	var gap := 6.0
	var w := minf(46.0, (_slots.size.x - gap * float(n - 1)) / float(n))
	return _slots.global_position + Vector2(float(i) * (w + gap) + w * 0.5, 27.0)


## La letra aparece sobre el piloto, se queda un momento y vuela a su casilla del panel.
func fly_letter(letter: String, kind: StringName, from: Callable, slot: int, on_done: Callable) -> void:
	var f := FlyingLetter.new()
	f.setup(letter, kind, from, slot_center(slot), on_done)
	add_child(f)


class FlyingLetter extends Node2D:
	var letter: String = ""
	var kind: StringName = &"moneda"
	var follow: Callable
	var target: Vector2
	var done: Callable
	var _t: float = 0.0

	func setup(p_letter: String, p_kind: StringName, p_from: Callable, p_target: Vector2, p_done: Callable) -> void:
		letter = p_letter
		kind = p_kind
		follow = p_from
		target = p_target
		done = p_done
		z_index = 50

	func _process(delta: float) -> void:
		_t += delta
		var hold := 0.7
		var fly := 0.55
		var base: Vector2 = follow.call()
		if _t < hold:
			var k := minf(_t / 0.25, 1.0)
			position = base + Vector2(0.0, -120.0 - 10.0 * sin(_t * 8.0))
			scale = Vector2.ONE * (0.3 + 0.9 * sin(k * PI * 0.5))
		else:
			var k := clampf((_t - hold) / fly, 0.0, 1.0)
			var e := k * k * (3.0 - 2.0 * k)
			position = (base + Vector2(0.0, -120.0)).lerp(target, e) + Vector2(0.0, -60.0 * sin(e * PI))
			scale = Vector2.ONE * lerpf(1.2, 0.8, e)
			if k >= 1.0:
				if done.is_valid():
					done.call()
				queue_free()
				return
		queue_redraw()

	func _draw() -> void:
		LetterPickup.draw_tile(self, kind, letter, _t)


func set_nitro(fraction: float) -> void:
	_nitro.value = fraction
	_nitro.queue_redraw()


func show_trick(praise: String, kind: String, coins: int) -> void:
	_trick_main.text = praise
	_trick_sub.text = kind
	_trick_coins.text = "COINS +%d     NITRO" % coins
	if _trick_tween != null and _trick_tween.is_valid():
		_trick_tween.kill()
	_trick_box.modulate.a = 1.0
	_trick_tween = create_tween()
	_trick_tween.tween_interval(1.4)
	_trick_tween.tween_property(_trick_box, "modulate:a", 0.0, 0.4)


class NitroBar extends Control:
	var value: float = 0.0

	func _init() -> void:
		custom_minimum_size = Vector2(256, 14)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(1, 1, 1, 0.14))
		draw_rect(Rect2(Vector2.ZERO, Vector2(size.x * clampf(value, 0.0, 1.0), size.y)), Color(1.0, 0.59, 0.16))


class WordSlots extends Control:
	var count: int = 0
	var letters: Array[String] = []

	func _init() -> void:
		custom_minimum_size = Vector2(256, 56)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var n := count
		if n == 0:
			return
		var gap := 6.0
		var w := minf(46.0, (size.x - gap * float(n - 1)) / float(n))
		var font := UITheme.heading_font()
		for i in n:
			var r := Rect2(Vector2(float(i) * (w + gap), 4.0), Vector2(w, 46.0))
			var done := i < letters.size()
			draw_rect(r, Color(1.0, 0.43, 0.09, 0.22) if done else Color(1, 1, 1, 0.08))
			draw_rect(r, UITheme.ACCENT if done else Color(1, 1, 1, 0.3), false, 2.0)
			if done:
				var tw := font.get_string_size(letters[i], HORIZONTAL_ALIGNMENT_CENTER, -1, 34).x
				draw_string(font, Vector2(r.position.x + (w - tw) * 0.5, r.position.y + 35.0), letters[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 34, UITheme.TEXT)
