class_name VehicleAudio
extends Node
## Sonido de la moto local: motor en dos capas (grave de escape + vibración
## aguda según revoluciones), ruido de tierra al rodar, viento y efectos
## puntuales (aterrizaje, caída, salpicadura). Solo LEE la moto.

var moto: Motorcycle
var _engine: AudioStreamPlayer
var _engine_hi: AudioStreamPlayer
var _dirt: AudioStreamPlayer
var _wind: AudioStreamPlayer


func setup(p_moto: Motorcycle) -> void:
	moto = p_moto
	_engine = _start(&"engine", &"Engine")
	_engine_hi = _start(&"engine_hi", &"Engine")
	_dirt = _start(&"dirt", &"Environment")
	_wind = _start(&"wind", &"Environment")
	moto.touched_down.connect(func(impact: float) -> void:
		if impact > 120.0:
			AudioManager.play_sfx(&"land", clampf(-14.0 + impact / 90.0, -14.0, 2.0), randf_range(0.92, 1.08)))
	moto.crashed.connect(func(_r: StringName) -> void: AudioManager.play_sfx(&"crash", 0.0))
	moto.physics.entered_water.connect(func(speed: float) -> void:
		AudioManager.play_sfx(&"splash", clampf(-12.0 + speed / 80.0, -12.0, 0.0), randf_range(0.9, 1.1)))


func _start(sound: StringName, bus: StringName) -> AudioStreamPlayer:
	var p := AudioManager.make_loop_player(sound, bus)
	if p != null:
		p.volume_db = -40.0
		p.play()
	return p


func _process(delta: float) -> void:
	if moto == null or _engine == null:
		return
	var alive := moto.state == Motorcycle.State.ACTIVE and moto.physics.drive_enabled
	var ratio := clampf(absf(moto.rear_wheel.angular_velocity) / maxf(moto.stats.max_wheel_omega(), 1.0), 0.0, 1.0)
	var throttle := moto.intent.throttle
	var k := minf(1.0, 8.0 * delta)
	# Grave: sube de tono con las revoluciones; el acelerador lo hace rugir.
	_engine.pitch_scale = lerpf(_engine.pitch_scale, lerpf(0.7, 2.4, ratio) + throttle * 0.18, k)
	_engine.volume_db = lerpf(_engine.volume_db, (lerpf(-20.0, -6.0, maxf(throttle, ratio * 0.6)) if alive else -40.0), k)
	# Agudo: solo se oye a medio-alto régimen.
	_engine_hi.pitch_scale = lerpf(_engine_hi.pitch_scale, lerpf(0.8, 2.0, ratio), k)
	_engine_hi.volume_db = lerpf(_engine_hi.volume_db, (lerpf(-40.0, -11.0, clampf((ratio - 0.15) / 0.7, 0.0, 1.0)) if alive else -40.0), k)
	# Tierra: solo con alguna rueda en el suelo y movimiento.
	var rolling := (moto.rear_wheel.grounded or moto.front_wheel.grounded) and moto.state == Motorcycle.State.ACTIVE
	var sp := clampf(moto.speed() / 900.0, 0.0, 1.0)
	_dirt.volume_db = lerpf(_dirt.volume_db, (lerpf(-34.0, -13.0, sp) if rolling else -40.0), minf(1.0, 6.0 * delta))
	_dirt.pitch_scale = lerpf(0.8, 1.35, sp)
	var wind_db := lerpf(-40.0, -10.0, clampf(moto.speed() / 1400.0, 0.0, 1.0))
	_wind.volume_db = lerpf(_wind.volume_db, wind_db, minf(1.0, 4.0 * delta))
	_wind.pitch_scale = lerpf(0.8, 1.4, clampf(moto.speed() / 1400.0, 0.0, 1.0))


func _exit_tree() -> void:
	for p in [_engine, _engine_hi, _dirt, _wind]:
		if p != null:
			p.stop()
			p.queue_free()
