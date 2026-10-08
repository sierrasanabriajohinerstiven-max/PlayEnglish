class_name NetInterpolator
extends RefCounted
## Buffer de estados de los jugadores remotos e interpolación. Se dibuja un
## poco "en el pasado" (INTERP_DELAY_MS) para tener casi siempre dos muestras
## entre las que interpolar; si falta información se extrapola unos instantes
## con la velocidad y luego se mantiene la última pose.

const INTERP_DELAY_MS := 120
const MAX_EXTRAPOLATE_MS := 250
const KEEP_MS := 1500

## slot → Array de muestras { t, pos, rot, vel, rear_angle, front_angle, rear_comp, front_comp, lean, flags, rank, cp }
var _buffers: Dictionary = {}
var latest_ranks: Dictionary = {}   ## slot → puesto (de la última difusión)
var latest_t: int = -1


## Procesa un paquete de snapshot del servidor. Devuelve false si estaba dañado.
func add_packet(packet: PackedByteArray) -> bool:
	var snap := NetSnapshot.decode_snapshot(packet)
	if snap.is_empty():
		return false
	var t: int = snap.t
	latest_t = maxi(latest_t, t)
	for e: Dictionary in snap.entries:
		var slot: int = e.slot
		var buf: Array = _buffers.get(slot, [])
		if not buf.is_empty() and t <= buf[buf.size() - 1].t:
			continue  # muestra repetida o vieja
		var sample: Dictionary = e.duplicate()
		sample["t"] = t
		buf.append(sample)
		while buf.size() > 2 and t - int(buf[0].t) > KEEP_MS:
			buf.pop_front()
		_buffers[slot] = buf
		latest_ranks[slot] = e.rank
	return true


func has_slot(slot: int) -> bool:
	return _buffers.has(slot)


func clear() -> void:
	_buffers.clear()
	latest_ranks.clear()
	latest_t = -1


## Estado interpolado de `slot` en el instante de reloj de carrera `render_t`
## (normalmente: ahora − INTERP_DELAY_MS). {} si aún no hay datos.
func sample(slot: int, render_t: int) -> Dictionary:
	var buf: Array = _buffers.get(slot, [])
	if buf.is_empty():
		return {}
	var last: Dictionary = buf[buf.size() - 1]
	if render_t >= int(last.t):
		return _extrapolate(last, render_t)
	var first: Dictionary = buf[0]
	if render_t <= int(first.t):
		return first.duplicate()
	for i in range(buf.size() - 1):
		var a: Dictionary = buf[i]
		var b: Dictionary = buf[i + 1]
		if render_t >= int(a.t) and render_t <= int(b.t):
			return _blend(a, b, float(render_t - int(a.t)) / float(maxi(int(b.t) - int(a.t), 1)))
	return last.duplicate()


func _blend(a: Dictionary, b: Dictionary, f: float) -> Dictionary:
	var dt := float(int(b.t) - int(a.t)) / 1000.0
	var out := b.duplicate()
	out["pos"] = _hermite(a.pos, a.vel * dt, b.pos, b.vel * dt, f)
	out["rot"] = lerp_angle(a.rot, b.rot, f)
	out["vel"] = (a.vel as Vector2).lerp(b.vel, f)
	out["rear_angle"] = lerp_angle(a.rear_angle, b.rear_angle, f)
	out["front_angle"] = lerp_angle(a.front_angle, b.front_angle, f)
	out["rear_comp"] = lerpf(a.rear_comp, b.rear_comp, f)
	out["front_comp"] = lerpf(a.front_comp, b.front_comp, f)
	out["lean"] = lerpf(a.lean, b.lean, f)
	out["flags"] = b.flags if f > 0.5 else a.flags
	return out


## Hermite cúbico: usa las velocidades para trazar curvas suaves entre muestras.
static func _hermite(p0: Vector2, m0: Vector2, p1: Vector2, m1: Vector2, t: float) -> Vector2:
	var t2 := t * t
	var t3 := t2 * t
	return (2.0 * t3 - 3.0 * t2 + 1.0) * p0 + (t3 - 2.0 * t2 + t) * m0 + (-2.0 * t3 + 3.0 * t2) * p1 + (t3 - t2) * m1


func _extrapolate(last: Dictionary, render_t: int) -> Dictionary:
	var out: Dictionary = last.duplicate()
	var ahead_ms := mini(render_t - int(last.t), MAX_EXTRAPOLATE_MS)
	if ahead_ms > 0 and (int(last.flags) & NetSnapshot.FLAG_DISCONNECTED) == 0:
		out["pos"] = (last.pos as Vector2) + (last.vel as Vector2) * (float(ahead_ms) / 1000.0)
	return out
