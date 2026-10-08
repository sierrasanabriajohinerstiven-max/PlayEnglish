extends RaceScene
## Carrera online. Misma base que OfflineRace (pista, moto, cámara, HUD, caídas),
## pero las reglas las decide el servidor:
##  - La salida llega con un instante del reloj del servidor (todos arrancan a la vez).
##  - La moto local se simula aquí (control inmediato) y se reporta a 20 Hz.
##  - Los demás jugadores son fantasmas interpolados a partir de snapshots.
##  - Checkpoints, meta, posiciones, monedas y recompensas los valida el servidor.

const STANDINGS_EVERY := 0.25

## Para pruebas: permiten inyectar la red y los datos en vez de usar los globales.
var net_override: NetworkNode = null
var info_override: Dictionary = {}

var net: NetworkNode
var info: Dictionary = {}
var my_slot: int = 0
var start_ms: int = 0
var confirmed_checkpoint: int = -1   ## Último checkpoint confirmado por el servidor.
var results_data: Dictionary = {}

var interp: NetInterpolator = NetInterpolator.new()
var sender: OnlineStateSender = OnlineStateSender.new()
var remotes: Dictionary = {}         ## slot → RemoteBike

var _names: Dictionary = {}          ## slot → nombre
var _standings_accum: float = 0.0
var _last_manual_respawn_ms: int = -100000
var _closing: bool = false


func _ready() -> void:
	net = net_override if net_override != null else NetworkManager
	info = info_override if not info_override.is_empty() else GameManager.online_info
	if info.is_empty() or not net.is_client_connected():
		Log.error("Carrera online sin datos o sin conexión; volviendo al menú", "OnlineRace")
		exit_to_menu()
		return
	my_slot = int(info.your_slot)
	start_ms = int(info.start_server_msec)
	var mine := _player_entry(my_slot)
	var vehicle := GameData.vehicle(StringName(str(mine.vehicle)))
	var track_def := GameData.track(StringName(str(info.track)))
	if vehicle == null or track_def == null:
		Log.error("Carrera online: datos desconocidos (%s / %s)" % [mine.get("vehicle"), info.get("track")], "OnlineRace")
		exit_to_menu()
		return
	# Online todos corren con la moto base (sin mejoras): es justo y no depende de datos locales.
	build_race_world(vehicle, track_def, VehicleStats.from_data(vehicle), "ONLINE")
	pause_menu.set_online_mode()
	results.online = true
	pause_menu.quit_requested.connect(_abandon)
	results.replay_requested.connect(func() -> void: _return_to_lobby(true))
	results.back_requested.connect(func() -> void: _return_to_lobby(false))

	for p: Dictionary in info.players:
		_names[int(p.slot)] = str(p.name)
		if int(p.slot) == my_slot:
			continue
		var rb := RemoteBike.new()
		rb.name = "Remote%d" % int(p.slot)
		add_child(rb)
		rb.setup(int(p.slot), str(p.name), Customization.with_indices(GameData.vehicle(StringName(str(p.vehicle))), int(p.get("paint", 0)), int(p.get("suit", 0))))
		remotes[int(p.slot)] = rb

	sender.setup(net, moto, start_ms)
	race.race_started.connect(func() -> void: moto.set_drive_enabled(true))
	race.race_finished.connect(_on_local_finish)
	track.finish_crossed.connect(func(_ch: Chassis) -> void: race.register_finish(track_data.id, vehicle_data.id))
	net.snapshot_received.connect(_on_snapshot)
	net.event_received.connect(_on_event)
	net.results_received.connect(_on_results)
	net.disconnected.connect(_on_connection_lost)

	race.reset()
	moto.recover(track.spawn_transform(moto.ride_height()))
	moto.set_drive_enabled(false)
	camera.snap_to_target()
	race.begin_at(start_ms, net.server_now_msec)


func _player_entry(slot: int) -> Dictionary:
	for p: Dictionary in info.players:
		if int(p.slot) == slot:
			return p
	return {}


# --- Bucle de red -----------------------------------------------------------

func _physics_process(delta: float) -> void:
	if net == null or _closing:
		return
	sender.tick(delta)
	var render_t := net.server_now_msec() - start_ms - NetInterpolator.INTERP_DELAY_MS
	var fractions: Array = []
	for slot: int in remotes:
		var s := interp.sample(slot, render_t)
		(remotes[slot] as RemoteBike).apply(s)
		if not s.is_empty() and (int(s.flags) & NetSnapshot.FLAG_DISCONNECTED) == 0:
			fractions.append(track.progress_at((s.pos as Vector2).x))
	hud.set_remote_markers(fractions)
	_standings_accum += delta
	if _standings_accum >= STANDINGS_EVERY:
		_standings_accum = 0.0
		_update_standings()


func _update_standings() -> void:
	if interp.latest_ranks.is_empty():
		return
	var entries: Array = []
	for slot: int in interp.latest_ranks:
		entries.append({"name": _names.get(slot, "Jugador"), "position": interp.latest_ranks[slot], "is_local": slot == my_slot})
	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.position < b.position)
	hud.set_standings(entries)


func _on_snapshot(packet: PackedByteArray) -> void:
	interp.add_packet(packet)


func _on_event(kind: String, data: Dictionary) -> void:
	match kind:
		"checkpoint":
			confirmed_checkpoint = maxi(confirmed_checkpoint, int(data.index))
		"player_finished":
			if int(data.slot) != my_slot:
				hud.show_banner("%s terminó en %d°" % [data.name, int(data.rank)], UITheme.ACCENT, 2.5)
		"player_left":
			if int(data.slot) != my_slot:
				hud.show_banner("Jugador desconectado: %s" % data.name, UITheme.BAD, 3.0)
		"correction":
			# El servidor no dio por válido el estado: volvemos al último punto aceptado.
			Log.warn("Corrección del servidor (%s)" % data.get("reason", "?"), "OnlineRace")
			moto.teleport(Transform2D(float(data.rot), Vector2(float(data.x), float(data.y))))
			camera.snap_to_target()
		"disqualified":
			moto.set_drive_enabled(false)
			hud.show_banner("Descalificado: %s" % data.get("reason", ""), UITheme.BAD, 5.0)


# --- Reglas locales que dependen del servidor --------------------------------

func respawn_checkpoint() -> int:
	return confirmed_checkpoint


func after_respawn() -> void:
	net.report_respawn(confirmed_checkpoint)


func on_restart_pressed() -> void:
	# Online R = volver al último checkpoint (la carrera no se reinicia).
	var now := Time.get_ticks_msec()
	if race.is_racing() and not sender.finished_locally and now - _last_manual_respawn_ms > 1200:
		_last_manual_respawn_ms = now
		respawn()


func _on_local_finish(_result: RaceResult) -> void:
	sender.finished_locally = true
	moto.set_drive_enabled(false)
	moto.intent.clear()
	hud.show_banner("¡META! Esperando al resto de jugadores…", UITheme.GOOD, 6.0)


func _on_results(res: Dictionary) -> void:
	if _closing or not results_data.is_empty():
		return
	results_data = res
	var mine: Dictionary = {}
	var standings: Array = []
	for p: Dictionary in res.players:
		var is_me := int(p.slot) == my_slot
		if is_me:
			mine = p
		standings.append({
			"name": p.name, "position": p.position, "time": float(p.time_ms) / 1000.0,
			"finished": p.finished, "is_local": is_me,
		})
	var rr := RaceResult.new()
	rr.track_id = track_data.id
	rr.vehicle_id = vehicle_data.id
	rr.finished = bool(mine.get("finished", false))
	rr.time = float(mine.get("time_ms", 0)) / 1000.0
	rr.position = int(mine.get("position", 1))
	rr.players = int(res.count)
	rr.coins_collected = int(mine.get("coins", 0))
	rr.crashes = int(mine.get("crashes", 0))
	rr.reward_coins = ProgressionManager.apply_online_result(SaveManager.data, mine, rr.players)
	SaveManager.commit()
	pause_menu.enabled = false
	touch.release_all()
	moto.set_drive_enabled(false)
	await get_tree().create_timer(1.2, false).timeout
	if _closing:
		return
	results.show_result(rr, mine.get("reward", {}), standings, track_data.display_name)


func _return_to_lobby(rematch: bool) -> void:
	_closing = true
	if net.is_client_connected():
		net.back_to_lobby()
		if rematch:
			net.set_ready(true)
	exit_to_menu()


func _abandon() -> void:
	_closing = true
	if net.is_client_connected():
		net.leave_room()
	exit_to_menu()


func _on_connection_lost() -> void:
	if _closing:
		return
	_closing = true
	hud.show_banner("Conexión perdida con el servidor", UITheme.BAD, 3.0)
	moto.set_drive_enabled(false)
	await get_tree().create_timer(2.5, false).timeout
	exit_to_menu()
