extends TestCase
## Los menús construyen todas sus pantallas, reaccionan al perfil y generan la solicitud de carrera correcta.


func run() -> void:
	SaveManager.reset_directory("user://_test_save_menu")
	# Perfil "rico": todas las motos y mejoras, para probar las pantallas llenas.
	var p := SaveManager.data
	p.coins = 99999
	for v in GameData.vehicle_list():
		if not p.unlocked_vehicles.has(String(v.id)):
			p.unlocked_vehicles.append(String(v.id))
	p.upgrades = {"rookie": {"engine": 3, "tires": 5}}
	p.records["valle_rojo"] = {"time": 83.21, "vehicle": "rookie", "date": "2026-10-07"}

	var menu := (load("res://scenes/main/MainMenu.tscn") as PackedScene).instantiate()
	add_child(menu)
	await steps(3)
	check(menu._current_id == &"home", "arranca en el menú principal")
	for id in [&"play", &"vehicles", &"upgrades", &"tracks", &"settings"]:
		menu._show(id)
		await steps(3)
		check(menu._current.visible and menu._current_id == id, "pantalla '%s' se abre" % id)
	menu._on_back()
	await steps(2)
	check(menu._current_id == &"settings" or menu._current_id == &"tracks", "ATRÁS vuelve a la pantalla anterior (%s)" % menu._current_id)
	menu._show_home()
	await steps(2)
	check(menu._current_id == &"home", "se puede volver al inicio")

	# Solicitud de carrera coherente con el perfil.
	p.selected_vehicle = "rookie"
	var req: RaceRequest = menu.make_request(&"training")
	check(req.vehicle_id == &"rookie" and req.track_id == &"valle_rojo" and req.mode == &"training", "solicitud de carrera usa moto, pista y modo elegidos")
	check(req.upgrade_levels.get("engine", 0) == 3, "la solicitud lleva las mejoras de la moto")

	# Comprar desde la pantalla de motos refleja el cambio y se persiste.
	p.coins = 5000
	p.stats["podiums"] = 99
	p.unlocked_vehicles = ["rookie"]
	var vs: VehicleScreen = menu._screens[&"vehicles"]
	menu._show(&"vehicles")
	await steps(2)
	vs._viewed = &"falcon"
	vs.refresh()
	vs._on_action()
	check(ProgressionManager.owns_vehicle(p, &"falcon") and p.selected_vehicle == "falcon", "comprar en pantalla de motos desbloquea y selecciona")
	check(p.coins == 5000 - GameData.vehicle(&"falcon").price, "se descuentan las monedas")
	SaveManager.data = PlayerData.new()
	SaveManager.load_game()
	check(SaveManager.data.unlocked_vehicles.has("falcon"), "la compra sobrevive a recargar el guardado")

	# Compra de mejora desde la pantalla de mejoras.
	var us: UpgradeScreen = menu._screens[&"upgrades"]
	menu._show(&"upgrades")
	await steps(2)
	var eng := GameData.upgrades()[&"engine"] as UpgradeData
	var before := ProgressionManager.upgrade_level(SaveManager.data, &"falcon", &"engine")
	us._buy(eng)
	check(ProgressionManager.upgrade_level(SaveManager.data, &"falcon", &"engine") == before + 1, "comprar mejora en pantalla sube el nivel")
	# Personalización: aplica colores, se guarda y no altera el original.
	var pc := SaveManager.data
	var base_v := GameData.vehicle(&"falcon")
	check(Customization.apply(pc, base_v) == base_v, "sin personalizar se usa la moto original")
	Customization.set_choice(pc, &"falcon", 3, 5)
	var skin := Customization.apply(pc, base_v)
	check(skin != base_v and skin.color_primary == Customization.PAINTS[3].color and skin.color_rider == Customization.SUITS[5].color, "la pintura y el traje elegidos se aplican")
	check(base_v.color_primary != skin.color_primary and skin.id == base_v.id, "el recurso original no se modifica")
	var round_trip := PlayerData.from_dict(JSON.parse_string(JSON.stringify(pc.to_dict())))
	check(Customization.choice(round_trip, &"falcon").paint == 3 and Customization.choice(round_trip, &"falcon").suit == 5, "la personalización sobrevive al guardado")
	var dirty := PlayerData.from_dict({"customization": {"falcon": {"paint": 999, "suit": -4}, "x": 5}})
	check(Customization.choice(dirty, &"falcon").paint == Customization.PAINTS.size() - 1 and Customization.choice(dirty, &"falcon").suit == 0, "índices manipulados se acotan")
	vs._viewed = &"falcon"
	vs._on_customize()
	check(vs._customizing and vs._custom_panel.visible and not vs._stats_panel.visible, "PERSONALIZAR abre el panel de colores")
	vs._pick(true, 2)
	check(Customization.choice(SaveManager.data, &"falcon").paint == 2, "elegir una muestra cambia la pintura")
	vs._on_customize()
	check(not vs._customizing, "LISTO cierra el panel")
	var delta_text: String = us._delta_text(eng, GameData.vehicle(&"falcon"), 1)
	check(delta_text.contains("→"), "la mejora muestra 'antes → después' (%s)" % delta_text)
	var lobby_screen := LobbyScreen.new()
	var row: Control = lobby_screen._player_row({"id": 1, "name": "Ana", "vehicle": "storm", "host": true, "ready": true, "connected": true})
	check(row != null and row.get_child_count() > 0, "el lobby dibuja la tarjeta de jugador con su moto")
	row.free()
	lobby_screen.free()
	menu.queue_free()
