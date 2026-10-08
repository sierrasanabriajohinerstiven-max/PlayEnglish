class_name NetClock
extends RefCounted
## Fuente de tiempo de la red en milisegundos. En modo normal es el reloj real;
## en pruebas aceleradas (--fixed-fps) puede usar el tiempo simulado para que
## servidor y clientes del mismo proceso coincidan con la física.

static var sim_mode: bool = false


static func now_msec() -> int:
	if sim_mode:
		return int(Engine.get_physics_frames() * 1000 / maxi(Engine.physics_ticks_per_second, 1))
	return Time.get_ticks_msec()
