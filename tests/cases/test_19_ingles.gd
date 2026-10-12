extends TestCase


func run() -> void:
	for lvl in EnglishData.LEVELS:
		var w := EnglishData.pick_word(lvl)
		check(str(w[0]).length() > 1 and str(w[1]) != "", "%s: palabra con significado (%s)" % [lvl, w[0]])
		check(EnglishData.praise(lvl, 1) != EnglishData.praise(lvl, 3), "%s: el elogio sube con las vueltas" % lvl)
	check(EnglishData.letter_range("A1").x == 3, "A1 incluye palabras de 3 letras")

	var res: Array = []
	var screen := OrderScreen.new()
	add_child(screen)
	var got: Array[bool] = [true, true, true, false, true]
	screen.open("apple", "manzana", got, 30)
	screen.finished.connect(func(ok: bool) -> void: res.append(ok))
	check(screen._tile_letters.size() == 4, "solo salen las letras recogidas")
	for i in screen._tile_letters.size():
		screen._pick(i)
	screen._submit()
	check(res.is_empty(), "con una letra perdida no se puede completar la palabra")
	screen.cancel()
	check(res == [false], "saltar la palabra no da acierto")
	screen.queue_free()

	res.clear()
	screen = OrderScreen.new()
	add_child(screen)
	screen.open("apple", "manzana", [true, true, true, true, true] as Array[bool], 30)
	screen.finished.connect(func(ok: bool) -> void: res.append(ok))
	screen._submit()
	check(res.is_empty(), "no se puede confirmar con huecos vacíos")
	for ch in "APPLE":
		for i in screen._tile_letters.size():
			if screen._tile_letters[i] == ch and not (i in screen._placed):
				screen._pick(i)
				break
	screen._submit()
	check(res == [true], "ordenar bien la palabra da acierto")
	screen.queue_free()

	res.clear()
	screen = OrderScreen.new()
	add_child(screen)
	screen.open("dog", "perro", [true, true, true] as Array[bool], 1)
	screen.finished.connect(func(ok: bool) -> void: res.append(ok))
	await wait_sim(1.5)
	check(res.is_empty(), "al acabarse el tiempo la ventana no se cierra sola")
	for ch in "DOG":
		for i in screen._tile_letters.size():
			if screen._tile_letters[i] == ch and not (i in screen._placed):
				screen._pick(i)
				break
	screen._submit()
	check(res == [false], "ordenar fuera de tiempo se cierra sin acierto")
	screen.queue_free()

	for n in [3, 5, 9]:
		var shuffled_ok := true
		for _i in 30:
			var o := EnglishData.letter_order(n)
			var sorted := o.duplicate()
			sorted.sort()
			var identity: Array[int] = []
			for k in n:
				identity.append(k)
			if o == identity or sorted != identity:
				shuffled_ok = false
		check(shuffled_ok, "las letras de una palabra de %d salen en otro orden en la pista" % n)
	_trick_logic()


func _spin(det: TrickDetector, total: float, seconds: float) -> void:
	var dt := 1.0 / 120.0
	var n := int(seconds / dt)
	for i in n:
		det.update(dt, total * float(i + 1) / float(n), true, true)


func _land(det: TrickDetector, rot: float, active: bool = true) -> void:
	var dt := 1.0 / 120.0
	for _i in 80:
		det.update(dt, rot, false, active)


func _trick_logic() -> void:
	var tricks: Array = []
	var det := TrickDetector.new()
	det.trick_done.connect(func(f: int, back: bool) -> void: tricks.append([f, back]))
	_spin(det, -TAU, 1.4)
	_land(det, -TAU)
	check(tricks == [[1, true]], "un giro completo hacia atrás cuenta un backflip")

	tricks.clear()
	det.reset()
	_spin(det, TAU, 1.4)
	_land(det, TAU)
	check(tricks == [[1, false]], "un giro completo hacia adelante cuenta un frontflip")

	tricks.clear()
	det.reset()
	_spin(det, -2.0 * TAU, 2.0)
	_land(det, -2.0 * TAU)
	check(tricks == [[2, true]], "dos vueltas se cuentan juntas")

	tricks.clear()
	det.reset()
	_spin(det, -PI, 1.0)
	_land(det, -PI)
	check(tricks.is_empty(), "media vuelta no cuenta")

	tricks.clear()
	det.reset()
	_spin(det, -TAU, 0.2)
	_land(det, -TAU)
	check(tricks.is_empty(), "un salto muy corto no cuenta")

	tricks.clear()
	det.reset()
	_spin(det, -TAU, 1.4)
	_land(det, -TAU, false)
	check(tricks.is_empty(), "si la moto se cae al aterrizar no cuenta")
