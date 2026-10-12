extends TestCase
## Tutorial: pista de práctica, guía por pasos y marca de "ya hecho".

var _scene: Node


func run() -> void:
	SaveManager.reset_directory("user://_test_save_tutorial")
	check(GameData.track(&"practica") != null, "existe la pista de práctica")
	var coins := GameData.track(&"practica").coin_groups.size()
	check(coins >= 11, "la práctica tiene monedas para una palabra de 9 letras (%d)" % coins)
	check(not bool(SaveManager.data.settings.get("tutorial_done", false)), "al inicio el tutorial no está hecho")

	var req := RaceRequest.new()
	req.mode = &"tutorial"
	req.track_id = &"practica"
	GameManager.current_request = req
	var packed := load("res://scenes/race/OfflineRace.tscn") as PackedScene
	_scene = packed.instantiate()
	_scene.skip_countdown = true
	add_child(_scene)
	await steps(10)

	var guide: TutorialGuide = _scene.get_node_or_null("Tutorial")
	check(guide != null, "el modo tutorial crea la guía")
	check(guide._step == 0, "la guía empieza en el paso 1")
	check(bool(SaveManager.data.settings.get("tutorial_done", false)), "al abrir el tutorial queda marcado como hecho")

	check(guide._keys_row.get_child_count() == 2, "el paso 1 muestra las teclas W y flecha arriba")
	Input.action_press(InputConfig.ACCELERATE)
	await wait_sim(0.7)
	check(guide._bar.value > 0.2 and guide._bar.value < 1.0, "una barra muestra cuánto falta mientras se mantiene la tecla")
	await wait_sim(1.5)
	Input.action_release(InputConfig.ACCELERATE)
	check(guide._step == 1, "acelerar un rato completa el paso 1")

	Input.action_press(InputConfig.BRAKE)
	await wait_sim(1.0)
	Input.action_release(InputConfig.BRAKE)
	check(guide._step == 2, "frenar completa el paso 2")

	Input.action_press(InputConfig.LEAN_BACK)
	await wait_sim(1.2)
	Input.action_release(InputConfig.LEAN_BACK)
	check(guide._step == 3, "inclinar completa el paso 3")

	guide.english.tricks = 1
	for i in 60:
		if guide._step >= 4:
			break
		await steps(1)
	check(guide._step == 4, "una pirueta completa el paso 4")

	guide.english.picked.append("A")
	await steps(4)
	check(guide._step == 5, "recoger una letra completa el paso 5")

	var done := [false]
	guide.finished.connect(func() -> void: done[0] = true)
	guide._finished_race = true
	await steps(4)
	check(done[0], "llegar a la meta termina el tutorial")

	_scene.queue_free()
	await steps(2)
