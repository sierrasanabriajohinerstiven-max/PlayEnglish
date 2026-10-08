class_name OnlineStateSender
extends RefCounted
## Envía al servidor, a 20 Hz, el estado compacto de la moto local. La física
## local no espera al servidor (control inmediato); el servidor valida lo que
## recibe y manda correcciones si el estado no es plausible.

var net: NetworkNode
var moto: Motorcycle
var start_server_msec: int = 0
var finished_locally: bool = false

var _seq: int = 0
var _accum: float = 0.0


func setup(p_net: NetworkNode, p_moto: Motorcycle, p_start_server_msec: int) -> void:
	net = p_net
	moto = p_moto
	start_server_msec = p_start_server_msec


func tick(delta: float) -> void:
	_accum += delta
	var interval := 1.0 / float(NetProtocol.STATE_SEND_HZ)
	if _accum >= interval:
		_accum = fmod(_accum, interval)
		send_now()


func send_now() -> void:
	if moto == null or moto.chassis == null:
		return
	var rel := maxi(0, net.server_now_msec() - start_server_msec)
	var flags := 0
	if moto.state == Motorcycle.State.CRASHED:
		flags |= NetSnapshot.FLAG_CRASHED
	if moto.physics.airborne:
		flags |= NetSnapshot.FLAG_AIRBORNE
	if finished_locally:
		flags |= NetSnapshot.FLAG_FINISHED
	_seq = (_seq + 1) & 0xFFFF
	var c := moto.chassis
	net.send_state(NetSnapshot.encode_client_state(
		rel, _seq, c.global_position, c.rotation, c.linear_velocity, flags,
		moto.rear_wheel.rotation, moto.front_wheel.rotation,
		moto.rear_susp.compression, moto.front_susp.compression, moto.intent.lean))
