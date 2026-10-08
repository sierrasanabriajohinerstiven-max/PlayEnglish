extends TestCase
## Salas y lobby con servidor y clientes reales: crear, unirse con código, listo,
## anfitrión, salir, sala llena/ocupada, límite de mensajes.

var rig: NetRig
var lobbies: Array[LobbyManager] = []
var errors: Array = []   # [{ i: índice de cliente, code }]


func _client(player_name: String) -> LobbyManager:
	var net := rig.new_client("C%d" % lobbies.size())
	var lm := LobbyManager.new()
	add_child(lm)
	lm.setup(net)
	var idx := lobbies.size()
	lm.error_raised.connect(func(code: String, _m: String) -> void: errors.append({"i": idx, "code": code}))
	lobbies.append(lm)
	rig.connect_client(net, player_name)
	await wait_until(func() -> bool: return net.is_welcomed, 5.0)
	return lm


func _last_error(i: int) -> String:
	for k in range(errors.size() - 1, -1, -1):
		if errors[k].i == i:
			return errors[k].code
	return ""


func _count_players(lm: LobbyManager) -> int:
	return lm.players().size()


func run() -> void:
	rig = NetRig.create(self, {"min_players": 2})
	var host := await _client("Host")
	var guest := await _client("Guest")

	# --- Crear sala.
	host.create_room("storm", "valle_rojo")
	check(await wait_until(func() -> bool: return host.in_room, 3.0), "crear sala: el anfitrión recibe la sala")
	var code := host.code()
	check(NetProtocol.is_valid_room_code(code), "el código tiene el formato MX-12345 (%s)" % code)
	check(host.is_host() and _count_players(host) == 1, "el creador es el anfitrión y está solo")
	check(host.room.track == "valle_rojo" and host.my_entry().vehicle == "storm", "pista y moto del anfitrión")

	# --- Unirse con códigos mal escritos y con uno inexistente.
	guest.join_room("MX-ABCDE", "rookie")
	await wait_until(func() -> bool: return _last_error(1) != "", 3.0)
	check(_last_error(1) == NetProtocol.ERR_BAD_REQUEST, "código con formato inválido (%s)" % _last_error(1))
	errors.clear()
	guest.join_room("MX-00000", "rookie")
	await wait_until(func() -> bool: return _last_error(1) != "", 3.0)
	check(_last_error(1) == NetProtocol.ERR_ROOM_NOT_FOUND, "código inexistente (%s)" % _last_error(1))
	errors.clear()
	guest.join_room(code, "no_existe")
	await wait_until(func() -> bool: return _last_error(1) != "", 3.0)
	check(_last_error(1) == NetProtocol.ERR_BAD_REQUEST, "moto inexistente en la petición")
	errors.clear()

	# --- Unirse bien (admite minúsculas y espacios).
	guest.join_room("  " + code.to_lower() + " ", "rookie")
	check(await wait_until(func() -> bool: return guest.in_room and _count_players(host) == 2, 3.0), "unirse a la sala con el código")
	check(guest.code() == code and not guest.is_host(), "el invitado está en la misma sala sin ser anfitrión")
	check(host.players()[1].name == "Guest" and host.players()[1].vehicle == "rookie", "el anfitrión ve al invitado y su moto")

	# --- Ya está en una sala.
	guest.create_room("rookie", "valle_rojo")
	await wait_until(func() -> bool: return _last_error(1) != "", 3.0)
	check(_last_error(1) == NetProtocol.ERR_ALREADY_IN_ROOM, "no se puede crear/unirse estando en una sala")
	errors.clear()

	# --- Listo y cambio de moto.
	guest.set_vehicle("titan")
	guest.set_ready(true)
	await wait_until(func() -> bool: return host.players().size() == 2 and host.players()[1].ready, 3.0)
	check(host.players()[1].ready and host.players()[1].vehicle == "titan", "el anfitrión ve 'listo' y la nueva moto")
	check(host.can_start(), "con todos listos el anfitrión puede iniciar")

	# --- Aspecto (pintura y traje): llega a los demás y se acota si viene manipulado.
	guest.net.set_look(3, 5)
	await wait_until(func() -> bool: return int(host.players()[1].get("paint", 0)) == 3, 3.0)
	check(int(host.players()[1].get("paint", -1)) == 3 and int(host.players()[1].get("suit", -1)) == 5, "el anfitrión ve la pintura y el traje del invitado")
	guest.net.set_look(999, -7)
	await wait_until(func() -> bool: return int(host.players()[1].get("paint", 0)) == Customization.PAINTS.size() - 1, 3.0)
	check(int(host.players()[1].paint) == Customization.PAINTS.size() - 1 and int(host.players()[1].suit) == 0, "un aspecto fuera de rango se acota en el servidor")
	guest.net.set_look(3, 5)
	await wait_until(func() -> bool: return int(host.players()[1].get("paint", 0)) == 3, 3.0)

	# --- Reglas de inicio.
	guest.start_race()
	await wait_until(func() -> bool: return _last_error(1) != "", 3.0)
	check(_last_error(1) == NetProtocol.ERR_NOT_HOST, "solo el anfitrión puede iniciar")
	errors.clear()
	guest.set_ready(false)
	await wait_until(func() -> bool: return not host.players()[1].ready, 3.0)
	host.start_race()
	await wait_until(func() -> bool: return _last_error(0) != "", 3.0)
	check(_last_error(0) == NetProtocol.ERR_NOT_ALL_READY, "no se inicia si alguien no está listo")
	errors.clear()
	guest.set_ready(true)
	await wait_until(func() -> bool: return host.players()[1].ready, 3.0)

	# --- Sala con un único jugador no puede iniciar (mínimo 2).
	var solo := await _client("Solo")
	solo.create_room("rookie", "valle_rojo")
	await wait_until(func() -> bool: return solo.in_room, 3.0)
	solo.start_race()
	await wait_until(func() -> bool: return _last_error(2) != "", 3.0)
	check(_last_error(2) == NetProtocol.ERR_NOT_ENOUGH_PLAYERS, "un solo jugador no puede iniciar")
	errors.clear()
	solo.leave()
	await wait_until(func() -> bool: return not solo.in_room, 3.0)
	check(rig.server.server.rooms.rooms.size() == 1, "una sala vacía se elimina del servidor")

	# --- Salir y migración de anfitrión.
	guest.leave()
	check(await wait_until(func() -> bool: return not guest.in_room and _count_players(host) == 1, 3.0), "el invitado sale y el anfitrión lo ve")
	guest.join_room(code, "rookie")
	await wait_until(func() -> bool: return guest.in_room, 3.0)
	host.leave()
	check(await wait_until(func() -> bool: return not host.in_room and guest.is_host(), 3.0), "si sale el anfitrión, la sala pasa al otro jugador")
	check(_count_players(guest) == 1, "la sala continúa con el jugador restante")

	# --- Desconexión abrupta en el lobby.
	host.join_room(code, "falcon")
	await wait_until(func() -> bool: return host.in_room and _count_players(guest) == 2, 3.0)
	rig.clients[0].stop()
	check(await wait_until(func() -> bool: return _count_players(guest) == 1, 3.0), "un jugador desconectado desaparece del lobby")

	# --- Sala llena (8) y 9º rechazado.
	var extra: Array[LobbyManager] = []
	for i in range(7):
		var lm := await _client("P%d" % i)
		lm.join_room(code, "rookie")
		extra.append(lm)
	await wait_until(func() -> bool: return _count_players(guest) == 8, 5.0)
	check(_count_players(guest) == 8, "la sala admite 8 jugadores (%d)" % _count_players(guest))
	var ninth := await _client("Noveno")
	var ninth_idx := lobbies.size() - 1
	ninth.join_room(code, "rookie")
	await wait_until(func() -> bool: return _last_error(ninth_idx) != "", 3.0)
	check(_last_error(ninth_idx) == NetProtocol.ERR_ROOM_FULL, "el noveno jugador recibe 'sala llena'")
	errors.clear()

	# --- Límite de mensajes: ráfaga de spam.
	for i in 150:
		ninth.net.srv_ping.rpc_id(1, 0)
	await wait_sim(0.3)
	var limited := false
	for e in errors:
		if e.i == ninth_idx and e.code == NetProtocol.ERR_RATE_LIMIT:
			limited = true
	check(limited, "una ráfaga de mensajes activa el límite de ritmo")
	errors.clear()

	# --- Inicio de carrera y sala ocupada.
	for lm in extra:
		lm.set_ready(true)
	await wait_sim(0.3)
	var prepares: Array = []
	var slots := {}
	for lm in lobbies:
		if lm.in_room and lm.net.is_client_connected():
			lm.race_starting.connect(func(info: Dictionary) -> void:
				prepares.append(info)
				slots[info.your_slot] = true)
	guest.start_race()   # el anfitrión ahora es 'guest' (migración)
	check(await wait_until(func() -> bool: return prepares.size() >= 8, 3.0), "los 8 jugadores reciben la preparación de carrera (%d)" % prepares.size())
	check(slots.size() == 8, "cada jugador recibe un puesto de salida distinto")
	var starts := {}
	for p in prepares:
		starts[p.start_server_msec] = true
	check(starts.size() == 1, "todos comparten el mismo instante de salida")
	check(prepares[0].track == "valle_rojo", "pista de la carrera")
	ninth.join_room(code, "rookie")
	await wait_until(func() -> bool: return _last_error(ninth_idx) != "", 3.0)
	check(_last_error(ninth_idx) == NetProtocol.ERR_ROOM_BUSY or _last_error(ninth_idx) == NetProtocol.ERR_ROOM_FULL, "no se puede entrar a una sala en carrera (%s)" % _last_error(ninth_idx))

	rig.shutdown()
	for lm in lobbies:
		lm.queue_free()
	await get_tree().process_frame
