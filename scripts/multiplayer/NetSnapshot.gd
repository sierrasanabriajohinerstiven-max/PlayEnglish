class_name NetSnapshot
extends RefCounted
## Formato binario compacto de los estados de moto (no se envía toda la física,
## solo lo necesario para dibujar la moto y para que el servidor valide).
##
##  Cliente → servidor (CLIENT_STATE_SIZE bytes):
##    t_ms u32 · seq u16 · flags u8 · x,y,rot,vx,vy f32 · ruedas/suspensión 4×u8 · lean i8
##  Servidor → clientes:
##    t_ms i32 (reloj de carrera del servidor) · n u8 · n × entrada (ENTRY_SIZE bytes)

const FLAG_CRASHED := 1
const FLAG_AIRBORNE := 2
const FLAG_FINISHED := 4
const FLAG_DISCONNECTED := 8

const CLIENT_STATE_SIZE := 32
const ENTRY_SIZE := 32


static func _q_angle(a: float) -> int:
	return int(fposmod(a, TAU) / TAU * 255.0) & 0xFF


static func dq_angle(q: int) -> float:
	return float(q) / 255.0 * TAU


static func _q_unit(v: float) -> int:
	return int(clampf(v, 0.0, 1.0) * 255.0)


static func dq_unit(q: int) -> float:
	return float(q) / 255.0


## Reporte de estado del cliente local.
static func encode_client_state(t_ms: int, seq: int, pos: Vector2, rot: float, vel: Vector2, flags: int,
		rear_angle: float, front_angle: float, rear_compression: float, front_compression: float, lean: float) -> PackedByteArray:
	var b := StreamPeerBuffer.new()
	b.put_u32(t_ms & 0xFFFFFFFF)
	b.put_u16(seq & 0xFFFF)
	b.put_u8(flags & 0xFF)
	b.put_float(pos.x)
	b.put_float(pos.y)
	b.put_float(rot)
	b.put_float(vel.x)
	b.put_float(vel.y)
	b.put_u8(_q_angle(rear_angle))
	b.put_u8(_q_angle(front_angle))
	b.put_u8(_q_unit(rear_compression))
	b.put_u8(_q_unit(front_compression))
	b.put_8(clampi(int(round(lean * 127.0)), -127, 127))
	return b.data_array


## Devuelve {} si el paquete es inválido (tamaño incorrecto o valores no finitos).
static func decode_client_state(bytes: PackedByteArray) -> Dictionary:
	if bytes.size() != CLIENT_STATE_SIZE:
		return {}
	var b := StreamPeerBuffer.new()
	b.data_array = bytes
	var d := {}
	d["t"] = b.get_u32()
	d["seq"] = b.get_u16()
	d["flags"] = b.get_u8()
	var x := b.get_float()
	var y := b.get_float()
	d["rot"] = b.get_float()
	var vx := b.get_float()
	var vy := b.get_float()
	d["rear_angle"] = dq_angle(b.get_u8())
	d["front_angle"] = dq_angle(b.get_u8())
	d["rear_comp"] = dq_unit(b.get_u8())
	d["front_comp"] = dq_unit(b.get_u8())
	d["lean"] = float(b.get_8()) / 127.0
	if not (is_finite(x) and is_finite(y) and is_finite(vx) and is_finite(vy) and is_finite(d["rot"])):
		return {}
	d["pos"] = Vector2(x, y)
	d["vel"] = Vector2(vx, vy)
	return d


## entries: Array de { slot, flags, rank, cp, pos, rot, vel, rear_angle, front_angle, rear_comp, front_comp, lean }
static func encode_snapshot(t_ms: int, entries: Array) -> PackedByteArray:
	var b := StreamPeerBuffer.new()
	b.put_32(t_ms)
	b.put_u8(entries.size())
	for e: Dictionary in entries:
		b.put_u8(e.slot)
		b.put_u8(e.flags)
		b.put_u8(e.rank)
		b.put_8(clampi(e.cp, -1, 126))
		var pos: Vector2 = e.pos
		var vel: Vector2 = e.vel
		b.put_float(pos.x)
		b.put_float(pos.y)
		b.put_float(e.rot)
		b.put_float(vel.x)
		b.put_float(vel.y)
		b.put_u8(_q_angle(e.rear_angle))
		b.put_u8(_q_angle(e.front_angle))
		b.put_u8(_q_unit(e.rear_comp))
		b.put_u8(_q_unit(e.front_comp))
		b.put_8(clampi(int(round(float(e.lean) * 127.0)), -127, 127))
		b.put_u8(0)
		b.put_u8(0)
		b.put_u8(0)  # relleno: entrada de tamaño fijo
	return b.data_array


## Devuelve { t, entries } o {} si el paquete está dañado.
static func decode_snapshot(bytes: PackedByteArray) -> Dictionary:
	if bytes.size() < 5:
		return {}
	var b := StreamPeerBuffer.new()
	b.data_array = bytes
	var t := b.get_32()
	var n := b.get_u8()
	if bytes.size() != 5 + n * ENTRY_SIZE:
		return {}
	var entries: Array = []
	for i in n:
		var e := {}
		e["slot"] = b.get_u8()
		e["flags"] = b.get_u8()
		e["rank"] = b.get_u8()
		e["cp"] = b.get_8()
		var x := b.get_float()
		var y := b.get_float()
		e["rot"] = b.get_float()
		var vx := b.get_float()
		var vy := b.get_float()
		e["rear_angle"] = dq_angle(b.get_u8())
		e["front_angle"] = dq_angle(b.get_u8())
		e["rear_comp"] = dq_unit(b.get_u8())
		e["front_comp"] = dq_unit(b.get_u8())
		e["lean"] = float(b.get_8()) / 127.0
		b.get_u8()
		b.get_u8()
		b.get_u8()
		e["pos"] = Vector2(x, y)
		e["vel"] = Vector2(vx, vy)
		entries.append(e)
	return {"t": t, "entries": entries}
