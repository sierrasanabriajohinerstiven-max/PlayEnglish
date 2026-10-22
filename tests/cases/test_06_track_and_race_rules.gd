extends TestCase
## Perfil de pista (determinista y continuo) y reglas de carrera (checkpoints en orden, meta válida).


## ¿x cae dentro de un hueco mortal (VALLEY profundo)?
func _in_pit(track: TrackData, x: float) -> bool:
	var sx := track.start_length
	for seg in track.segments:
		if seg.kind == TrackSegment.Kind.VALLEY and seg.amount >= 500.0 and x >= sx - 1.0 and x <= sx + seg.length + 1.0:
			return true
		sx += seg.length
	return false


func run() -> void:
	_test_profile()
	await _test_race_manager()
	await _test_countdown()


func _test_profile() -> void:
	var track := GameData.track(&"valle_rojo")
	check(track != null, "Valle Rojo carga desde data/")
	var terrains := GameData.terrains()
	var pts := TrackProfile.build(track, terrains)
	var pts2 := TrackProfile.build(track, terrains)
	check(pts == pts2, "el perfil es determinista (dos generaciones idénticas)")

	var monotonic := true
	var max_step := 0.0
	var min_y := INF
	var max_y := -INF
	for i in range(1, pts.size()):
		if pts[i].x <= pts[i - 1].x:
			monotonic = false
		# Las paredes de un foso (hueco con cuchillas) son verticales a propósito: no se suben, se saltan.
		if not _in_pit(track, pts[i].x):
			max_step = maxf(max_step, absf(pts[i].y - pts[i - 1].y) / (pts[i].x - pts[i - 1].x))
		min_y = minf(min_y, pts[i].y)
		max_y = maxf(max_y, pts[i].y)
	check(monotonic, "x estrictamente creciente")
	log_line("puntos %d | largo %.0f px | pendiente máx %.2f (%.0f°) | altura %.0f..%.0f" % [
		pts.size(), pts[pts.size() - 1].x - pts[0].x, max_step, rad_to_deg(atan(max_step)), -max_y, -min_y])
	check(max_step < tan(deg_to_rad(52.0)), "ninguna pendiente supera 52° (%.0f°)" % rad_to_deg(atan(max_step)))
	check(absf((pts[pts.size() - 1].x - pts[0].x) - (track.total_length() + TrackProfile.RUN_IN)) < 1.0,
		"largo del perfil = largo de la pista + run-in")

	var tm := TrackManager.new()
	add_child(tm)
	tm.build(track, terrains, false)
	log_line("checkpoints %d | meta x=%.0f | zonas %d" % [tm.checkpoints.size(), tm.finish_x(), track.zones.size()])
	check(tm.checkpoints.size() >= 4, "hay checkpoints suficientes (%d)" % tm.checkpoints.size())
	var ordered := true
	for i in range(1, tm.checkpoints.size()):
		if tm.checkpoints[i].position.x <= tm.checkpoints[i - 1].position.x:
			ordered = false
	check(ordered, "checkpoints ordenados de izquierda a derecha")
	check(tm.checkpoints[-1].position.x < tm.finish_x(), "el último checkpoint está antes de la meta")
	check(tm.finish_x() > 30000.0, "la pista es suficientemente larga (%.0f px)" % tm.finish_x())
	tm.queue_free()


func _test_race_manager() -> void:
	var rm := RaceManager.new()
	add_child(rm)
	rm.setup(3)
	var finished: Array = []
	rm.race_finished.connect(func(r: RaceResult) -> void: finished.append(r))
	check(rm.state == RaceManager.State.PREPARING, "estado inicial: preparación")
	check(not rm.register_checkpoint(0), "no se cuentan checkpoints antes de empezar")
	rm.begin(true)
	check(rm.state == RaceManager.State.RACING, "begin(skip) arranca la carrera")
	check(not rm.register_checkpoint(1), "no se puede saltar al checkpoint 1")
	check(rm.register_checkpoint(0), "checkpoint 0 válido")
	check(not rm.register_checkpoint(0), "no se repite el checkpoint 0")
	check(not rm.register_finish(&"t", &"v"), "la meta no vale sin todos los checkpoints")
	check(rm.register_checkpoint(1) and rm.register_checkpoint(2), "checkpoints 1 y 2 en orden")
	await wait_sim(0.5)
	check_between(rm.elapsed, 0.45, 0.6, "el cronómetro avanza con la física")
	rm.register_crash()
	check(rm.register_finish(&"t", &"v"), "meta válida con todos los checkpoints")
	check(finished.size() == 1 and finished[0].crashes == 1, "resultado emitido con 1 caída")
	check(not rm.register_finish(&"t", &"v"), "no se puede terminar dos veces")
	rm.queue_free()


func _test_countdown() -> void:
	var rm := RaceManager.new()
	add_child(rm)
	rm.setup(1)
	var ticks: Array[int] = []
	rm.countdown_tick.connect(func(v: int) -> void: ticks.append(v))
	rm.begin(false)
	check(rm.state == RaceManager.State.COUNTDOWN, "cuenta atrás en marcha")
	await wait_sim(3.2)
	check(ticks == [3, 2, 1, 0], "secuencia 3-2-1-GO (%s)" % str(ticks))
	check(rm.is_racing(), "tras la cuenta atrás está en carrera")
	rm.queue_free()
