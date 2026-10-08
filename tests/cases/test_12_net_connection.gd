extends TestCase
## Multijugador base: servidor dedicado real, conexión, identificación, versión, desconexión.


func run() -> void:
	var rig := NetRig.create(self)

	# --- Conexión e identificación.
	var a := rig.new_client("ClientA")
	var welcome: Array = []
	a.welcomed.connect(func(info: Dictionary) -> void: welcome.append(info))
	check(rig.connect_client(a, "Johiner") == OK, "el cliente inicia la conexión")
	check(await wait_until(func() -> bool: return a.is_welcomed, 5.0), "el servidor da la bienvenida")
	check(welcome.size() == 1 and welcome[0].name == "Johiner", "la bienvenida lleva el nombre")
	check(welcome[0].protocol == NetProtocol.PROTOCOL_VERSION, "la bienvenida anuncia el protocolo")
	check(rig.server.server.players.size() == 1, "el servidor registra al jugador")
	check(a.my_peer_id > 1, "el cliente recibe su identificador de peer (%d)" % a.my_peer_id)
	await a.resync_clock(5)
	check(absi(a.clock_offset_ms) < 60, "sincronización de reloj (desfase %d ms, RTT %d ms)" % [a.clock_offset_ms, a.rtt_ms])

	# --- Nombre saneado (caracteres de control y longitud).
	var b := rig.new_client("ClientB")
	var wb: Array = []
	b.welcomed.connect(func(info: Dictionary) -> void: wb.append(info))
	rig.connect_client(b, "  Ev\u0001il\u0007Name_that_is_way_too_long  ")
	await wait_until(func() -> bool: return b.is_welcomed, 5.0)
	check(wb.size() == 1 and wb[0].name.length() <= NetProtocol.NAME_MAX and not wb[0].name.contains("\u0001"), "el nombre se sanea ('%s')" % wb[0].name)

	# --- Versión incompatible.
	var c := rig.new_client("ClientC")
	c.hello_protocol = 999
	var errors: Array = []
	var dropped: Array = []
	c.error_received.connect(func(code: String, _m: String) -> void: errors.append(code))
	c.disconnected.connect(func() -> void: dropped.append(true))
	rig.connect_client(c, "Viejo")
	await wait_until(func() -> bool: return errors.size() > 0, 5.0)
	check(errors.has(NetProtocol.ERR_VERSION), "versión incompatible: error '%s'" % str(errors))
	check(not c.is_welcomed, "versión incompatible: no se le da la bienvenida")
	await wait_until(func() -> bool: return dropped.size() > 0, 3.0)
	check(dropped.size() > 0, "versión incompatible: el servidor corta la conexión")

	# --- Sin identificarse no puede usar el servidor.
	var d := rig.new_client("ClientD")
	d.auto_hello = false
	var derr: Array = []
	d.error_received.connect(func(code: String, _m: String) -> void: derr.append(code))
	rig.connect_client(d, "Mudo")
	await wait_until(func() -> bool: return d.is_client_connected(), 3.0)
	d.create_room("rookie", "valle_rojo")
	await wait_until(func() -> bool: return derr.size() > 0, 3.0)
	check(derr.has(NetProtocol.ERR_NOT_HELLO), "sin identificarse: acciones rechazadas (%s)" % str(derr))
	check(rig.server.server.rooms.rooms.is_empty(), "sin identificarse: no se crea ninguna sala")
	# Y el servidor lo expulsa por no identificarse a tiempo.
	var gone: Array = []
	d.disconnected.connect(func() -> void: gone.append(true))
	await wait_sim(NetProtocol.HELLO_TIMEOUT + 2.0)
	check(gone.size() > 0, "sin identificarse: expulsado tras %.0f s" % NetProtocol.HELLO_TIMEOUT)

	# --- Desconexión limpia.
	var before := rig.server.server.players.size()
	a.stop()
	await wait_until(func() -> bool: return rig.server.server.players.size() < before, 3.0)
	check(rig.server.server.players.size() == before - 1, "el servidor detecta la desconexión (%d → %d jugadores)" % [before, rig.server.server.players.size()])

	# --- Reconexión posterior (mismo cliente vuelve a entrar).
	var e := rig.new_client("ClientE")
	rig.connect_client(e, "Vuelve")
	check(await wait_until(func() -> bool: return e.is_welcomed, 5.0), "un cliente nuevo puede conectar tras otra desconexión")
	rig.shutdown()
	await get_tree().process_frame
