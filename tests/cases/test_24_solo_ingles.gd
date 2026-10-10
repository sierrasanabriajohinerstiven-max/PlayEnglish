extends TestCase
## Todo el texto que ve el jugador está en inglés: menús, datos del juego y mensajes.

const ACCENTS := "áéíóúñÁÉÍÓÚÑ¿¡"
const WORDS := [
	"jugar", "multijugador", "pistas", "pista", "ajustes", "salir", "atras", "carrera", "entrenar", "entrenamiento",
	"monedas", "mejoras", "mejorar", "comprar", "seleccionar", "seleccionada", "bloqueada", "bloqueado", "desbloquear",
	"disponible", "volver", "continuar", "reiniciar", "pausa", "meta", "tiempo", "puesto", "resultados", "piloto",
	"jugador", "nombre", "sonido", "musica", "volumen", "nivel", "sala", "crear", "unirse", "conectar", "listo",
	"confirmar", "borrar", "palabra", "letras", "personalizar", "pintura", "traje", "precio", "recompensa", "dificultad",
	"para", "con", "los", "las", "una", "tus", "como", "moto", "motos", "terreno", "agarre", "velocidad", "tierra",
	"barro", "arena", "piedra", "hielo", "motor", "chasis", "fisicas", "anfitrion", "esperando", "desconectado",
]


func _is_spanish(text: String) -> bool:
	for ch in text:
		if ACCENTS.contains(ch):
			return true
	var lower := text.to_lower()
	var token := ""
	var tokens: Array[String] = []
	for ch in lower + " ":
		if (ch >= "a" and ch <= "z"):
			token += ch
		else:
			if token != "":
				tokens.append(token)
			token = ""
	for t in tokens:
		if WORDS.has(t):
			return true
	return false


func _collect(node: Node, out: Array[String]) -> void:
	if node is Label:
		out.append((node as Label).text)
	elif node is Button:
		out.append((node as Button).text)
	elif node is LineEdit:
		out.append((node as LineEdit).placeholder_text)
	for c in node.get_children():
		_collect(c, out)


func run() -> void:
	check(_is_spanish("JUGAR") and _is_spanish("Récord") and not _is_spanish("PLAY RACE"), "el detector distingue español de inglés")

	for v in GameData.vehicle_list():
		check(not _is_spanish(v.display_name + " " + v.description), "moto '%s' en inglés" % v.id)
	for t in GameData.track_list():
		check(not _is_spanish(t.display_name + " " + t.description), "pista '%s' en inglés" % t.id)
	for u: UpgradeData in GameData.upgrades().values():
		check(not _is_spanish(u.display_name + " " + u.description), "mejora '%s' en inglés" % u.id)
	for tr: TerrainData in GameData.terrains().values():
		check(not _is_spanish(tr.display_name), "terreno '%s' en inglés" % tr.id)
	for lvl in EnglishData.LEVELS:
		check(not _is_spanish(str(EnglishData.NAMES[lvl])), "nivel %s en inglés" % lvl)
		for w: Array in EnglishData.WORDS[lvl]:
			check(not _is_spanish(str(w[1])), "definición de '%s' en inglés" % w[0])
	for p: Dictionary in Customization.PAINTS + Customization.SUITS:
		check(not _is_spanish(str(p.name)), "color '%s' en inglés" % p.name)
	for code in [NetProtocol.ERR_VERSION, NetProtocol.ERR_NOT_HELLO, NetProtocol.ERR_BAD_REQUEST, NetProtocol.ERR_ROOM_NOT_FOUND,
			NetProtocol.ERR_ROOM_FULL, NetProtocol.ERR_ROOM_BUSY, NetProtocol.ERR_NOT_HOST, NetProtocol.ERR_NOT_ALL_READY,
			NetProtocol.ERR_NOT_ENOUGH_PLAYERS, NetProtocol.ERR_ALREADY_IN_ROOM, NetProtocol.ERR_RATE_LIMIT, NetProtocol.ERR_SERVER_FULL]:
		check(not _is_spanish(NetProtocol.error_text(code)), "error de red '%s' en inglés" % code)

	SaveManager.reset_directory("user://_test_save_english")
	SaveManager.data.coins = 99999
	var menu := (load("res://scenes/main/MainMenu.tscn") as PackedScene).instantiate()
	add_child(menu)
	await steps(3)
	var seen := 0
	for id in [&"home", &"play", &"vehicles", &"upgrades", &"tracks", &"settings", &"level", &"multiplayer", &"lobby"]:
		if id == &"home":
			menu._show_home()
		else:
			menu._show(id)
		await steps(3)
		var texts: Array[String] = []
		_collect(menu, texts)
		for t in texts:
			if t.strip_edges() == "":
				continue
			seen += 1
			check(not _is_spanish(t), "pantalla '%s': \"%s\" en inglés" % [id, t])
	check(seen > 80, "se revisaron los textos de todas las pantallas (%d)" % seen)
	menu.queue_free()
