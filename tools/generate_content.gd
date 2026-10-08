extends SceneTree
## Genera los .tres iniciales en data/ a partir de ContentDefs.
## Uso:  godot --headless --path . --script res://tools/generate_content.gd
## CUIDADO: sobrescribe los archivos existentes con los valores de ContentDefs.


func _init() -> void:
	var failures := 0
	for t in ContentDefs.terrains():
		failures += _save(t, "res://data/terrains/%s.tres" % t.id)
	for v in ContentDefs.vehicles():
		failures += _save(v, "res://data/vehicles/%s.tres" % v.id)
	for tr in ContentDefs.tracks():
		failures += _save(tr, "res://data/tracks/%s.tres" % tr.id)
	for u in ContentDefs.upgrades():
		failures += _save(u, "res://data/upgrades/%s.tres" % u.id)
	print("generate_content: terminado con %d errores" % failures)
	quit(failures)


func _save(res: Resource, path: String) -> int:
	var err := ResourceSaver.save(res, path)
	if err != OK:
		push_error("No se pudo guardar %s (error %d)" % [path, err])
		return 1
	print("  guardado ", path)
	return 0
