extends TestCase
## Red de seguridad: todos los scripts y escenas del proyecto deben cargar sin errores.


func _collect(dir: String, ext: String, out: Array[String]) -> void:
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(ext):
			out.append(dir.path_join(f))
	for d in DirAccess.get_directories_at(dir):
		if not d.begins_with("."):
			_collect(dir.path_join(d), ext, out)


func run() -> void:
	var scripts: Array[String] = []
	_collect("res://scripts", ".gd", scripts)
	_collect("res://tools", ".gd", scripts)
	var bad: Array[String] = []
	for path in scripts:
		var s := load(path) as GDScript
		if s == null or not (s.can_instantiate() or s.get_instance_base_type() == &"SceneTree"):
			bad.append(path)
	check(bad.is_empty(), "%d scripts cargan sin errores%s" % [scripts.size(), "" if bad.is_empty() else " — fallan: " + str(bad)])

	var scenes: Array[String] = []
	_collect("res://scenes", ".tscn", scenes)
	var bad_scenes: Array[String] = []
	for path in scenes:
		if load(path) == null:
			bad_scenes.append(path)
	check(bad_scenes.is_empty(), "%d escenas cargan sin errores%s" % [scenes.size(), "" if bad_scenes.is_empty() else " — fallan: " + str(bad_scenes)])

	var resources: Array[String] = []
	_collect("res://data", ".tres", resources)
	var bad_res: Array[String] = []
	for path in resources:
		if load(path) == null:
			bad_res.append(path)
	check(bad_res.is_empty(), "%d recursos de datos cargan%s" % [resources.size(), "" if bad_res.is_empty() else " — fallan: " + str(bad_res)])
