class_name NetBot
extends Node
## Cliente automático para pruebas: hace lo mismo que OnlineRace (moto física
## local + reporte de estado + interpolación de los demás) pero sin interfaz.
## `cheat` simula clientes tramposos.

var net: NetworkNode
var lobby_model: LobbyManager
var rig: PhysicsRig
var sender: OnlineStateSender = OnlineStateSender.new()
var interp: NetInterpolator = NetInterpolator.new()

var info: Dictionary = {}
var my_slot: int = -1
var start_ms: int = 0
var events: Array = []          ## [{kind, data}]
var results: Dictionary = {}
var confirmed_cp: int = -1
var finished_locally: bool = false
var corrections: int = 0
var go_time_ms: int = -1

## "" honesto · "teleport" (salta adelante cada 1 s) · "turbo" (moto con stats ×3)
var cheat: String = ""
var drive_enabled: bool = false
var stop_after_ms: int = -1     ## Si ≥0, se desconecta pasado ese tiempo de carrera.

var _crash_wait: float = 0.0
var _cheat_accum: float = 0.0
var _sample_log: Array = []     ## Para medir la suavidad de los fantasmas.


func attach(p_net: NetworkNode) -> void:
	net = p_net
	lobby_model = net.lobby
	lobby_model.race_starting.connect(_on_prepare)
	net.snapshot_received.connect(func(p: PackedByteArray) -> void: interp.add_packet(p))
	net.event_received.connect(_on_event)
	net.results_received.connect(func(r: Dictionary) -> void: results = r)


func _on_prepare(p_info: Dictionary) -> void:
	info = p_info
	my_slot = int(info.your_slot)
	start_ms = int(info.start_server_msec)
	var vehicle_id := ""
	for p: Dictionary in info.players:
		if int(p.slot) == my_slot:
			vehicle_id = str(p.vehicle)
	var mods := {}
	if cheat == "turbo":
		mods = {&"max_speed": 3.0, &"engine_torque": 2.5}
	rig = PhysicsRig.create_on_track(self, GameData.track(StringName(str(info.track))), StringName(vehicle_id), mods)
	rig.moto.set_drive_enabled(false)
	sender.setup(net, rig.moto, start_ms)


func _on_event(kind: String, data: Dictionary) -> void:
	events.append({"kind": kind, "data": data})
	match kind:
		"checkpoint":
			confirmed_cp = maxi(confirmed_cp, int(data.index))
		"correction":
			corrections += 1
			rig.moto.teleport(Transform2D(float(data.rot), Vector2(float(data.x), float(data.y))))
		"disqualified":
			drive_enabled = false


func count_events(kind: String) -> int:
	var n := 0
	for e in events:
		if e.kind == kind:
			n += 1
	return n


func _physics_process(delta: float) -> void:
	if rig == null or net == null or not net.is_client_connected():
		return
	var now := net.server_now_msec()
	var moto := rig.moto
	if not drive_enabled and now >= start_ms and results.is_empty() and not finished_locally and cheat != "disqualified":
		drive_enabled = true
		go_time_ms = now
		moto.set_drive_enabled(true)
	if stop_after_ms >= 0 and now - start_ms >= stop_after_ms:
		net.stop()
		return
	if drive_enabled:
		Autopilot.drive(moto, rig.track.points)
	sender.tick(delta)
	# Crash → reaparición (igual que OnlineRace).
	if moto.state == Motorcycle.State.CRASHED:
		_crash_wait += delta
		if _crash_wait >= RaceScene.CRASH_RESPAWN_DELAY:
			_crash_wait = 0.0
			moto.recover(rig.track.respawn_transform(confirmed_cp, moto.ride_height()))
			moto.set_drive_enabled(true)
			net.report_respawn(confirmed_cp)
	# Meta local.
	if not finished_locally and moto.chassis.global_position.x >= rig.track.finish_x():
		finished_locally = true
		sender.finished_locally = true
		moto.set_drive_enabled(false)
		moto.intent.clear()
	# Trampas.
	if cheat == "teleport" and drive_enabled:
		_cheat_accum += delta
		if _cheat_accum >= 1.0:
			_cheat_accum = 0.0
			var p := moto.chassis.global_position
			moto.teleport(rig.track.ground_transform_at(p.x + 3500.0, moto.ride_height()))
	# Muestreo de fantasmas para medir suavidad.
	var render_t := now - start_ms - NetInterpolator.INTERP_DELAY_MS
	for slot in range(8):
		if slot != my_slot and interp.has_slot(slot):
			var s := interp.sample(slot, render_t)
			if not s.is_empty():
				_sample_log.append({"slot": slot, "t": render_t, "pos": s.pos})


## Salto máximo entre muestras consecutivas de un fantasma (px por muestra).
func max_ghost_step(slot: int) -> float:
	var last := Vector2.INF
	var worst := 0.0
	for s in _sample_log:
		if s.slot != slot:
			continue
		if last != Vector2.INF:
			worst = maxf(worst, (s.pos as Vector2).distance_to(last))
		last = s.pos
	return worst
