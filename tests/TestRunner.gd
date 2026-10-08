extends Node
## Ejecuta todos los tests/cases/test_*.gd.
##   godot --headless --path . --fixed-fps 120 res://tests/TestRunner.tscn
##   ... -- --only=drive   (solo los archivos cuyo nombre contenga "drive")

const CASES_DIR := "res://tests/cases"


func _ready() -> void:
	# Las pruebas nunca tocan el perfil real del jugador.
	SaveManager.reset_directory("user://_test_save")
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--hz="):
			Engine.physics_ticks_per_second = int(a.substr(5))
		if a.begins_with("--only="):
			only = a.substr(7)
	var files: Array[String] = []
	for f in DirAccess.get_files_at(CASES_DIR):
		if f.begins_with("test_") and f.ends_with(".gd") and (only == "" or only in f):
			files.append(f)
	files.sort()

	var total_checks := 0
	var failed: Array[String] = []
	for f in files:
		print("\n== %s" % f)
		var script := load(CASES_DIR + "/" + f) as GDScript
		if script == null or not script.can_instantiate():
			failed.append("%s: no compila" % f)
			continue
		var tc := script.new() as TestCase
		if tc == null:
			failed.append("%s: no se pudo instanciar" % f)
			continue
		add_child(tc)
		await tc.run()
		total_checks += tc.checks
		for m in tc.failures:
			failed.append("%s: %s" % [f, m])
		tc.queue_free()
		await get_tree().process_frame

	print("\n========================================")
	print("Pruebas: %d comprobaciones, %d fallos, %d errores registrados" % [total_checks, failed.size(), Log.error_count])
	for m in failed:
		print("  FALLO: ", m)
	var code := 0 if (failed.is_empty() and Log.error_count == 0) else 1
	print("RESULTADO: ", "OK" if code == 0 else "NECESITA CORRECCIÓN")
	get_tree().quit(code)
