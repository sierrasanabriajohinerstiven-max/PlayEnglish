class_name EnglishRace
extends Node
## Palabra por letras, piruetas con nitro y orden de la palabra en la meta.

const NITRO_SECONDS := 3.0
const NITRO_ACCEL := 700.0
const NITRO_SPEED_CAP := 1.25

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
	var coins := scene.track.coins
	if coins.size() < word.length() + 2:
		return
	var step := float(coins.size()) / float(word.length() + 1)
	var order := EnglishData.letter_order(word.length())
	for k in word.length():
		var coin := coins[int(step * float(k + 1))]
		coin.taken = true
		coin.hide()
		coin.set_deferred("monitoring", false)
		var l := LetterPickup.new()
		scene.track.add_child(l)
		l.build(order[k], word[order[k]].to_upper(), coin.position)
		l.picked.connect(_on_letter)
		_letters.append(l)


func _on_letter(i: int) -> void:
	collected[i] = true
	picked.append(word[i].to_upper())
	AudioManager.play_sfx(&"coin", -2.0, 1.25)
	hud.set_word(level, word.length(), meaning, picked)


func _on_trick(flips: int, backward: bool) -> void:
	tricks += flips
	var coins := flips * (EnglishData.BACKFLIP_COINS if backward else EnglishData.FRONTFLIP_COINS)
	trick_coins += coins
	_nitro = NITRO_SECONDS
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
		ch.apply_central_force(Vector2.RIGHT.rotated(ch.rotation) * ch.mass * NITRO_ACCEL)
	hud.set_nitro(maxf(_nitro, 0.0) / NITRO_SECONDS)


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
