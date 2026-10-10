extends Control
## Hoja de modelos (desarrollo): dibuja las 5 motos en fila para revisar sus
## siluetas. Uso: godot --path . res://scenes/dev/BikeSheet.tscn -- --shot=RUTA


func _ready() -> void:
	UITheme.full_rect(self)
	var path := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			path = a.substr(7)
	await get_tree().create_timer(0.6).timeout
	if path != "":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(path)
		get_tree().quit()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.22, 0.28, 0.36))
	draw_rect(Rect2(0, size.y * 0.78, size.x, size.y * 0.22), Color(0.4, 0.2, 0.14))
	var all := GameData.vehicle_list()
	var ids := PackedStringArray()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--bikes="):
			ids = a.substr(8).split(",")
	var list: Array[VehicleData] = []
	for v in all:
		if ids.is_empty() or String(v.id) in ids:
			list.append(v)
	var zoom := 1.35 if ids.is_empty() else 3.0
	var cond := BikeCondition.new()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--cond="):
			var v := a.substr(7).split(",")
			cond.hit(float(v[0]))
			cond.dirt = float(v[1])
			cond.blood = float(v[2])
	var cell := size.x / list.size()
	for i in list.size():
		var v := list[i]
		BikeArt.draw_static(self, v, Vector2(cell * (i + 0.5), size.y * 0.5), zoom, 0.3, true, cond.look())
		draw_string(UITheme.heading_font(), Vector2(cell * i, size.y * 0.9), v.display_name.to_upper(), HORIZONTAL_ALIGNMENT_CENTER, cell, 30, Color.WHITE)
