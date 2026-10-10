class_name TrickDetector
extends RefCounted
## Cuenta giros completos en el aire. Solo valen si la moto aterriza sin caerse.

signal trick_done(flips: int, backward: bool)

const MIN_AIR_TIME := 0.35
const CONFIRM_TIME := 0.4
const FLIP_FRACTION := 0.85

var _was_air := false
var _air_time := 0.0
var _total := 0.0
var _last_rot := 0.0
var _confirm := 0.0
var _pending_flips := 0
var _pending_back := false


func reset(rotation: float = 0.0) -> void:
	_was_air = false
	_air_time = 0.0
	_total = 0.0
	_confirm = 0.0
	_pending_flips = 0
	_last_rot = rotation


func update(delta: float, rot: float, airborne: bool, active: bool) -> void:
	var air := airborne and active
	if air:
		if not _was_air:
			_total = 0.0
			_air_time = 0.0
		_total += angle_difference(_last_rot, rot)
		_air_time += delta
	elif _was_air and active and _air_time >= MIN_AIR_TIME:
		var flips := int((absf(_total) + TAU * (1.0 - FLIP_FRACTION)) / TAU)
		if flips > 0:
			_pending_flips = flips
			_pending_back = _total < 0.0
			_confirm = CONFIRM_TIME
	_was_air = air
	_last_rot = rot
	if _confirm > 0.0:
		if not active:
			_confirm = 0.0
		else:
			_confirm -= delta
			if _confirm <= 0.0:
				trick_done.emit(_pending_flips, _pending_back)
