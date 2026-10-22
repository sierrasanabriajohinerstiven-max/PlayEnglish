extends TestCase
## La tarjeta de resultados nunca se sale de la pantalla y sus botones siempre se ven.


func run() -> void:
	var rs := ResultsScreen.new()
	add_child(rs)
	var result := RaceResult.new()
	result.time = 159.38
	result.new_record = true
	var standings: Array = []
	for i in 8:
		standings.append({"name": "Piloto %d" % i, "position": i + 1, "time": 100.0 + i, "finished": true, "is_local": i == 5})
	var breakdown := {"finish": 511, "time_bonus": 123, "position_bonus": 102, "pickups": 20, "word": 60, "tricks": 15, "total": 831}
	rs.show_result(result, breakdown, standings, "Red Valley")
	await steps(4)
	var screen := get_viewport().get_visible_rect()
	check(rs.is_open(), "la tarjeta de resultados se abre")
	check(screen.encloses(rs._replay_btn.get_global_rect()), "el botón de repetir cabe en la pantalla")
	check(screen.encloses(rs._back_btn.get_global_rect()), "el botón de salir cabe en la pantalla")
	check(rs._scroll.get_v_scroll_bar() != null, "el contenido largo se puede desplazar")
	var got_back: Array[bool] = [false]   # las lambdas copian los valores simples
	rs.back_requested.connect(func() -> void: got_back[0] = true)
	rs._back_btn.pressed.emit()
	check(got_back[0],"el botón de salir emite la señal de volver")
	rs.queue_free()
