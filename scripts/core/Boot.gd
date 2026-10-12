extends Node
## Escena de arranque. Verifica que el contenido carga y salta al menú principal.
## Con el argumento de usuario --race entra directo a una carrera (desarrollo).


func _ready() -> void:
	if GameData.vehicles().is_empty() or GameData.tracks().is_empty():
		Log.error("There is no content in res://data. Run tools/generate_content.gd", "Boot")
		return
	await get_tree().process_frame
	if OS.is_debug_build():
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--give-coins="):
				SaveManager.data.coins += maxi(0, int(a.substr(13)))
				SaveManager.commit()
				Log.info("[DEV] Coins added. Total: %d" % SaveManager.data.coins, "Boot")
		if OS.get_cmdline_user_args().has("--exit"):
			get_tree().quit()
			return
	if GameManager.is_server:
		get_tree().change_scene_to_file("res://scenes/server/ServerMain.tscn")
		return
	if OS.is_debug_build() and not OS.get_cmdline_user_args().is_empty():
		get_tree().root.add_child(DevCommands.new())
	if OS.is_debug_build() and OS.get_cmdline_user_args().has("--race"):
		var req := RaceRequest.new()
		req.vehicle_id = StringName(SaveManager.data.selected_vehicle)
		req.track_id = StringName(SaveManager.data.selected_track)
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--track="):
				req.track_id = StringName(a.substr(8))
			if a.begins_with("--bike="):
				req.vehicle_id = StringName(a.substr(7))
		GameManager.start_offline_race(req)
	else:
		SceneManager.goto_scene("res://scenes/main/MainMenu.tscn")
