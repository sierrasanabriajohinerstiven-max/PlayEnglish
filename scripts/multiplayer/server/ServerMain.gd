extends Node
## Punto de entrada del servidor dedicado. Se ejecuta sin interfaz:
##   godot --headless --path . -- --server --port=24680 --max-rooms=100 --min-players=2
## Pensado para VPS / nube / máquina dedicada (ver server/README.md).

func _ready() -> void:
	var port := NetProtocol.DEFAULT_PORT
	var config := {}
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--port="):
			port = int(a.substr(7))
		elif a.begins_with("--max-rooms="):
			config["max_rooms"] = int(a.substr(12))
		elif a.begins_with("--min-players="):
			config["min_players"] = int(a.substr(14))
		elif a.begins_with("--max-connections="):
			config["max_connections"] = int(a.substr(18))
	# El servidor no necesita la cadencia de física del juego ni gráficos.
	Engine.physics_ticks_per_second = 30
	Engine.max_fps = 30
	var err := NetworkManager.start_server(port, int(config.get("max_connections", 256)) + 8, config)
	if err != OK:
		Log.error("El servidor no pudo arrancar (puerto %d). Saliendo." % port, "ServerMain")
		get_tree().quit(1)
		return
	Log.info("MotoStith dedicated server v%s (protocolo %d) listo en el puerto %d" % [
		NetProtocol.GAME_VERSION, NetProtocol.PROTOCOL_VERSION, port], "ServerMain")
