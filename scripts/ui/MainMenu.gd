extends Control
## Menú principal y navegación entre pantallas. Funciona con ratón, teclado,
## mando y pantalla táctil (botones grandes y navegación por foco).

const GAME_TITLE := "MOTOSTITH"

var _home: Control
var _screens: Dictionary = {}
var _current: Control
var _current_id: StringName = &"home"
var _nav: Array[StringName] = []
var _bg: Control
var _bg_time: float = 0.0
var _bg_track: TrackData
var _coins_label: Label
var _decor: HomeDecor
var _vignette_tex: GradientTexture2D
var _play: PlayScreen
var _home_box: Control
var _level_btn: Button


func _ready() -> void:
	UITheme.full_rect(self)
	_bg_track = GameData.track(&"valle_rojo")
	_bg = Control.new()
	UITheme.full_rect(_bg)
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bg.draw.connect(_draw_bg)
	add_child(_bg)

	AudioManager.play_music()
	_build_home()
	_play = PlayScreen.new()
	_register(&"play", _play)
	var garage := VehicleScreen.new()
	_register(&"vehicles", garage)
	garage.upgrade_requested.connect(func() -> void: _show(&"upgrades"))
	_register(&"upgrades", UpgradeScreen.new())
	_register(&"tracks", TrackScreen.new())
	_register(&"settings", SettingsScreen.new())
	var level_screen := LevelScreen.new()
	_register(&"level", level_screen)
	level_screen.tutorial_requested.connect(_start_tutorial)
	var mp_screen := MultiplayerScreen.new()
	var lobby_screen := LobbyScreen.new()
	_register(&"multiplayer", mp_screen)
	_register(&"lobby", lobby_screen)
	mp_screen.entered_room.connect(func() -> void: _open(&"lobby"))
	lobby_screen.room_left.connect(func() -> void: _open(&"multiplayer"))
	# NetworkManager y GameManager son autoloads: la conexión sobrevive al menú y se repetiría al volver a él.
	if not NetworkManager.lobby.race_starting.is_connected(GameManager.start_online_race):
		NetworkManager.lobby.race_starting.connect(GameManager.start_online_race)

	_play.start_requested.connect(_start_race)
	_play.change_vehicle_requested.connect(func() -> void: _show(&"vehicles"))
	_play.change_track_requested.connect(func() -> void: _show(&"tracks"))
	SaveManager.changed.connect(_refresh_coins)
	_show_home()
	if not bool(SaveManager.data.settings.get("tutorial_done", false)):
		_offer_tutorial.call_deferred()
	# Al volver de una carrera online se regresa directamente al lobby de la sala.
	if NetworkManager.is_client_connected() and NetworkManager.lobby.in_room:
		_open(&"lobby")


func _process(delta: float) -> void:
	_bg_time += delta
	_bg.queue_redraw()


func _draw_bg() -> void:
	var sz := _bg.size
	if _bg_track != null:
		Backdrop.paint(_bg, sz, Vector2(_bg_time * 120.0, 0.0), _bg_track, false)
	# Velo oscuro azulado + líneas de velocidad + viñeta: ambiente "videojuego moderno".
	_bg.draw_rect(Rect2(Vector2.ZERO, sz), Color(0.03, 0.03, 0.04, 0.34))
	for i in 14:
		var ph := fmod(_bg_time * (0.25 + (i % 5) * 0.08) + i * 0.173, 1.0)
		var y := sz.y * (0.1 + 0.8 * fmod(i * 0.381, 1.0))
		var x := sz.x * (1.2 - ph * 1.6)
		_bg.draw_line(Vector2(x, y), Vector2(x + 90.0 + (i % 4) * 60.0, y), Color(1.0, 1.0, 1.0, 0.07 * sin(ph * PI)), 2.0)
	_bg.draw_texture_rect(_vignette(), Rect2(Vector2.ZERO, sz), false)


## Viñeta radial suave (centro transparente, bordes oscuros).
func _vignette() -> GradientTexture2D:
	if _vignette_tex == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
		g.colors = PackedColorArray([Color(0, 0, 0, 0), Color(0, 0, 0, 0), Color(0, 0, 0, 0.72)])
		_vignette_tex = GradientTexture2D.new()
		_vignette_tex.gradient = g
		_vignette_tex.fill = GradientTexture2D.FILL_RADIAL
		_vignette_tex.fill_from = Vector2(0.5, 0.5)
		_vignette_tex.fill_to = Vector2(1.0, 0.5)
		_vignette_tex.width = 256
		_vignette_tex.height = 256
	return _vignette_tex


func _build_home() -> void:
	_home = Control.new()
	UITheme.full_rect(_home)
	add_child(_home)

	_decor = HomeDecor.new()
	_home.add_child(_decor)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	box.position = Vector2(86, 200)
	box.custom_minimum_size = Vector2(420, 0)
	_home.add_child(box)
	box.add_child(_hb("PLAY", func() -> void: _show(&"play"), true, 36))
	box.add_child(_hb("MULTIPLAYER", func() -> void: _show(&"multiplayer"), false, 30))
	box.add_child(_hb("GARAGE", func() -> void: _show(&"vehicles"), false, 30))
	box.add_child(_hb("TRACKS", func() -> void: _show(&"tracks"), false, 30))
	_level_btn = _hb("", func() -> void: _show(&"level"), false, 30)
	box.add_child(_level_btn)
	box.add_child(_hb("SETTINGS", func() -> void: _show(&"settings"), false, 30))
	if not GameManager.is_mobile and not OS.has_feature("web"):   # en el navegador salir no hace nada
		box.add_child(_hb("QUIT", func() -> void: get_tree().quit(), false, 26))
	_home_box = box

	var badge := UITheme.panel(UITheme.PANEL)
	badge.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	badge.position = Vector2(-300, 22)
	badge.custom_minimum_size = Vector2(270, 56)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 12)
	badge.add_child(hb)
	var icon := CoinIcon.new()
	icon.custom_minimum_size = Vector2(32, 32)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(icon)
	_coins_label = UITheme.title("", 30, UITheme.GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	_coins_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(_coins_label)
	_home.add_child(badge)
	_refresh_coins()


## Botón del menú principal: algo más bajo para que quepan todos en 720 px.
func _hb(text: String, on_press: Callable, accent: bool, font_size: int) -> Button:
	var b := UITheme.button(text, on_press, accent, font_size)
	b.custom_minimum_size.y = 62
	return b


func _refresh_coins() -> void:
	_coins_label.text = "%d" % SaveManager.data.coins
	if _level_btn != null:
		_level_btn.text = "LEVEL  " + EnglishData.level()
		_level_btn.queue_redraw()
	if _decor != null:
		_decor.vehicle = Customization.apply(SaveManager.data, GameData.vehicle(StringName(SaveManager.data.selected_vehicle)))


func _register(id: StringName, screen: MenuScreen) -> void:
	screen.visible = false
	screen.back_requested.connect(_on_back)
	add_child(screen)
	_screens[id] = screen


## Abre una pantalla apilando la actual para que ATRÁS vuelva donde estabas.
func _show(id: StringName) -> void:
	if _current_id != &"home":
		_nav.append(_current_id)
	_open(id)


func _open(id: StringName) -> void:
	var s: MenuScreen = _screens[id]
	if _current != null:
		_current.visible = false
	_home.visible = false
	s.visible = true
	_current = s
	_current_id = id
	s.on_shown()
	_transition_in(s)


func _show_home() -> void:
	if NetworkManager.role == NetworkNode.Role.CLIENT and not NetworkManager.lobby.in_room:
		NetworkManager.stop()  # no se deja una conexión inactiva abierta
	_nav.clear()
	_current_id = &"home"
	if _current != null:
		_current.visible = false
	_current = _home
	_home.visible = true
	_transition_in(_home)
	_stagger_home()
	_refresh_coins()
	for b in _find_buttons(_home):
		if not b.disabled:
			b.grab_focus()
			break


## Transición: la pantalla entra con fundido y un breve deslizamiento lateral.
func _transition_in(c: Control) -> void:
	c.modulate.a = 0.0
	c.position.x = 36.0
	var tw := create_tween().set_parallel(true)
	tw.tween_property(c, "modulate:a", 1.0, 0.22)
	tw.tween_property(c, "position:x", 0.0, 0.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


## Los botones del inicio aparecen en cascada.
func _stagger_home() -> void:
	if _home_box == null:
		return
	var i := 0
	for b in _home_box.get_children():
		var c := b as Control
		c.modulate.a = 0.0
		var tw := create_tween()
		tw.tween_interval(0.05 * i)
		tw.tween_property(c, "modulate:a", 1.0, 0.25)
		i += 1


func _find_buttons(node: Node) -> Array[Button]:
	var out: Array[Button] = []
	for c in node.get_children():
		if c is Button:
			out.append(c)
		out.append_array(_find_buttons(c))
	return out


func _on_back() -> void:
	if _current is LobbyScreen:
		return  # el lobby pide salir de la sala; al confirmarlo el servidor se vuelve a MULTIJUGADOR
	if _current is MultiplayerScreen:
		(_current as MultiplayerScreen).disconnect_if_idle()
	if _current is SettingsScreen:
		(_current as SettingsScreen).back_pressed_commit()  # guarda al salir
	if _nav.is_empty():
		_show_home()
	else:
		_open(_nav.pop_back())


func make_request(mode: StringName) -> RaceRequest:
	var p := SaveManager.data
	var req := RaceRequest.new()
	req.vehicle_id = StringName(p.selected_vehicle)
	req.track_id = StringName(p.selected_track)
	req.mode = mode
	req.upgrade_levels = ProgressionManager.upgrade_levels(p, req.vehicle_id)
	return req


func _start_race(mode: StringName) -> void:
	GameManager.start_offline_race(make_request(mode))


func _start_tutorial() -> void:
	var req := make_request(&"tutorial")
	req.track_id = &"practica"
	GameManager.start_offline_race(req)


## La primera vez se ofrece el tutorial apenas se abre el menú.
func _offer_tutorial() -> void:
	var story := TutorialStory.new()
	add_child(story)
	story.accepted.connect(_start_tutorial)
	story.skipped.connect(func() -> void:
		SaveManager.data.settings["tutorial_done"] = true
		SaveManager.commit()
		story.queue_free())
