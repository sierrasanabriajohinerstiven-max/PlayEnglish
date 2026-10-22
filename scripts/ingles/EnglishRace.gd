class_name EnglishRace
extends Node
## Palabra por letras, piruetas con nitro y orden de la palabra en la meta.

const NITRO_SECONDS := 3.0
const NITRO_PICKUP_SECONDS := 2.5   ## Segundos de nitro que da cada bidón.
const NITRO_MAX := 6.0              ## Tope acumulable.
const NITRO_ACCEL := 700.0
const NITRO_SPEED_CAP := 1.25
const NITRO_MAX_ANGLE := 0.5       ## rad: inclinación máxima hacia la que empuja (no apunta al cielo).

var scene: RaceScene
var level: String = "A1"
var word: String = ""
var meaning: String = ""
var collected: Array[bool] = []
var picked: Array[String] = []
var trick_coins: int = 0
var tricks: int = 0
var hud: WordHUD

var _letters: Array[LetterPickup] = []
var _detector := TrickDetector.new()
var _nitro: float = 0.0
var _order: OrderScreen = null


func setup(p_scene: RaceScene) -> void:
	scene = p_scene
	hud = WordHUD.new()
	scene.add_child(hud)
	_detector.trick_done.connect(_on_trick)


## Llamar al empezar o reiniciar la carrera, tras restablecer las monedas.
func begin() -> void:
	if _order != null and is_instance_valid(_order):
		_order.cancel()
	_clear_letters()
	level = EnglishData.level()
	var pick := EnglishData.pick_word(level)
	word = str(pick[0])
	meaning = str(pick[1])
	collected.clear()
	collected.resize(word.length())
	collected.fill(false)
	picked.clear()
	trick_coins = 0
	tricks = 0
	_nitro = 0.0
	_detector.reset(scene.moto.chassis.rotation)
	_spawn_letters()
	hud.set_word(level, word.length(), meaning, picked)
	hud.set_nitro(0.0)


func _clear_letters() -> void:
	for l in _letters:
		l.queue_free()
	_letters.clear()


func _spawn_letters() -> void:
	var spots := _peaks()
	if spots.size() < word.length():
		spots = scene.track.geometry.coins
		if spots.size() < word.length() + 2:
			return
	var step := float(spots.size()) / float(word.length())
	var order := EnglishData.letter_order(word.length())
	for k in word.length():
		var spot := spots[mini(int(step * (float(k) + 0.5)), spots.size() - 1)]
		var l := LetterPickup.new()
		scene.track.add_child(l)
		l.style = LetterPickup.style_for(scene.track_data.biome)
		l.build(order[k], word[order[k]].to_upper(), spot)
		l.picked.connect(_on_letter)
		_letters.append(l)


## Cimas del relieve (máximos locales) fuera de la salida, la meta y las estructuras.
func _peaks() -> Array[Vector2]:
	var pts := scene.track.points
	var td := scene.track_data
	var lo := td.start_length + 1500.0
	var hi := pts[pts.size() - 1].x - td.end_length - 2200.0
	var found: Array[Vector2] = []
	var win := 14
	var i := win
	while i < pts.size() - win:
		var p := pts[i]
		if p.x < lo or p.x > hi:
			i += 1
			continue
		var top := true
		for k in range(i - win, i + win + 1):
			if pts[k].y < p.y:
				top = false
				break
		if top and (found.is_empty() or p.x - found[found.size() - 1].x > 600.0):
			found.append(p)
			i += win
		else:
			i += 1
	var out: Array[Vector2] = []
	for f in found:
		out.append(f + Vector2(0.0, -70.0))
	return out


func _on_letter(i: int) -> void:
	collected[i] = true
	var letter := word[i].to_upper()
	AudioManager.play_sfx(&"coin", -2.0, 1.25)
	var slot := picked.size()
	picked.append(letter)
	var anchor := func() -> Vector2:
		return scene.get_viewport().get_canvas_transform() * scene.moto.chassis.global_position
	hud.fly_letter(letter, LetterPickup.style_for(scene.track_data.biome), anchor, slot, func() -> void:
		hud.set_word(level, word.length(), meaning, picked))


## Suma segundos de nitro (bidones de la pista). Se acumulan hasta NITRO_MAX.
func add_nitro(seconds: float) -> void:
	_nitro = minf(maxf(_nitro, 0.0) + seconds, NITRO_MAX)
	hud.set_nitro(_nitro / NITRO_MAX)


func _on_trick(flips: int, backward: bool) -> void:
	tricks += flips
	var coins := flips * (EnglishData.BACKFLIP_COINS if backward else EnglishData.FRONTFLIP_COINS)
	trick_coins += coins
	_nitro = minf(maxf(_nitro, 0.0) + NITRO_SECONDS, NITRO_MAX)
	var kind := "BACKFLIP" if backward else "FRONTFLIP"
	if flips > 1:
		kind += "  x%d" % flips
	hud.show_trick(EnglishData.praise(level, flips).to_upper() + "!", kind, coins)
	AudioManager.play_sfx(&"checkpoint")


func _physics_process(delta: float) -> void:
	if scene == null or scene.moto == null or not scene.race.is_racing():
		return
	var m := scene.moto
	_detector.update(delta, m.chassis.rotation, m.physics.airborne, m.state == Motorcycle.State.ACTIVE)
	if _nitro <= 0.0:
		return
	_nitro -= delta
	var moto := scene.moto
	var ch := moto.chassis
	if moto.state == Motorcycle.State.ACTIVE and moto.physics.drive_enabled \
			and ch.linear_velocity.length() < moto.stats.max_speed * NITRO_SPEED_CAP:
		moto.rig.push_body(nitro_force(moto))
	hud.set_nitro(maxf(_nitro, 0.0) / NITRO_MAX)


## Fuerza del nitro: solo con una rueda en el suelo y siguiendo la línea de las ruedas (el terreno).
## Empujar según el chasis, o en el aire, lanzaba la moto al cielo con el morro arriba o en una rampa.
static func nitro_force(moto: Motorcycle) -> Vector2:
	if moto.physics.airborne:
		return Vector2.ZERO
	var along: Vector2 = moto.front_wheel.global_position - moto.rear_wheel.global_position
	var angle := clampf(along.angle(), -NITRO_MAX_ANGLE, NITRO_MAX_ANGLE)
	return Vector2.RIGHT.rotated(angle) * moto.stats.chassis_mass * NITRO_ACCEL


func order_open() -> bool:
	return _order != null and is_instance_valid(_order)


## Muestra la pantalla de ordenar y devuelve { word, tricks, word_ok } en monedas.
func ask_order(rewards: bool) -> Dictionary:
	_order = OrderScreen.new()
	scene.add_child(_order)
	_order.open(word, meaning, collected, int(EnglishData.ORDER_SECONDS[level]))
	var ok: bool = await _order.finished
	if _order != null and is_instance_valid(_order):
		_order.queue_free()
	_order = null
	if not rewards:
		return {"word": 0, "tricks": 0, "word_ok": ok}
	var got := collected.count(true)
	var bonus := EnglishData.WORD_MISS
	if ok:
		bonus = int(round(EnglishData.WORD_BONUS * (0.4 + 0.6 * float(got) / float(word.length()))))
	return {"word": bonus, "tricks": trick_coins, "word_ok": ok}
