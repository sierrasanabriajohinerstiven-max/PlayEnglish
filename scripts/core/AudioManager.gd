extends Node
## Autoload. Gestiona los buses de audio (Music, SFX, Engine, UI, Environment),
## sus efectos (reverb, compresor), los volúmenes del jugador y la reproducción
## de los sonidos sintetizados. Sin dispositivo de audio (servidor / pruebas
## headless) todo es un no-op.

const BUSES: Array[StringName] = [&"Music", &"SFX", &"Engine", &"UI", &"Environment"]
const SETTING_KEYS := {
	&"Master": "vol_master", &"Music": "vol_music", &"SFX": "vol_sfx",
	&"Engine": "vol_engine", &"UI": "vol_ui", &"Environment": "vol_env",
}
const SFX_POOL := 8
const SFX_NAMES: Array[StringName] = [&"click", &"coin", &"checkpoint", &"land", &"crash", &"win", &"lose", &"beep", &"go", &"splash"]

var enabled: bool = false

var _streams: Dictionary = {}
var _sfx_players: Array[AudioStreamPlayer] = []
var _sfx_next: int = 0
var _ui_player: AudioStreamPlayer
const MUSIC_ENABLED := false   ## La música sintética no gustó: apagada hasta tener pistas reales.
var _music_player: AudioStreamPlayer
var _music_wanted: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_buses()
	SaveManager.profile_loaded.connect(apply_settings)
	apply_settings()
	enabled = DisplayServer.get_name() != "headless" and not GameManager.is_server
	if not enabled:
		return
	for n in SFX_NAMES:
		_streams[n] = AudioSynth.make(n)
	_streams[&"engine"] = AudioSynth.engine_loop()
	_streams[&"engine_hi"] = AudioSynth.engine_high_loop()
	_streams[&"dirt"] = AudioSynth.dirt_loop()
	_streams[&"wind"] = AudioSynth.wind_loop()
	for i in SFX_POOL:
		_sfx_players.append(_make_player(&"SFX"))
	_ui_player = _make_player(&"UI")
	_music_player = _make_player(&"Music")
	_music_player.volume_db = -9.0
	# La pista musical es larga de sintetizar: se genera en un hilo y entra cuando está lista.
	if MUSIC_ENABLED:
		WorkerThreadPool.add_task(_generate_music)


func _generate_music() -> void:
	var stream := AudioSynth.music_loop()
	_on_music_ready.call_deferred(stream)


func _on_music_ready(stream: AudioStreamWAV) -> void:
	_streams[&"music"] = stream
	_music_player.stream = stream
	if _music_wanted:
		_music_player.play()


func _make_player(bus: StringName) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = bus
	add_child(p)
	return p


func _ensure_buses() -> void:
	for bus_name in BUSES:
		if AudioServer.get_bus_index(bus_name) == -1:
			AudioServer.add_bus()
			var idx := AudioServer.bus_count - 1
			AudioServer.set_bus_name(idx, bus_name)
			AudioServer.set_bus_send(idx, &"Master")
	_add_effects_once()


## Reverb en música y efectos, compresor + limitador en la salida general.
func _add_effects_once() -> void:
	var music := AudioServer.get_bus_index(&"Music")
	var sfx := AudioServer.get_bus_index(&"SFX")
	var master := AudioServer.get_bus_index(&"Master")
	if AudioServer.get_bus_effect_count(music) == 0:
		var rv := AudioEffectReverb.new()
		rv.room_size = 0.5
		rv.wet = 0.16
		rv.dry = 0.95
		AudioServer.add_bus_effect(music, rv)
	if AudioServer.get_bus_effect_count(sfx) == 0:
		var rv2 := AudioEffectReverb.new()
		rv2.room_size = 0.35
		rv2.wet = 0.12
		AudioServer.add_bus_effect(sfx, rv2)
	if AudioServer.get_bus_effect_count(master) == 0:
		var comp := AudioEffectCompressor.new()
		comp.threshold = -12.0
		comp.ratio = 3.0
		AudioServer.add_bus_effect(master, comp)
		AudioServer.add_bus_effect(master, AudioEffectLimiter.new())


## Lee los volúmenes del perfil y los aplica a cada bus.
func apply_settings() -> void:
	var s: Dictionary = SaveManager.data.settings
	for bus_name: StringName in SETTING_KEYS:
		set_bus_volume(bus_name, float(s.get(SETTING_KEYS[bus_name], 1.0)))


## `linear` 0..1.
func set_bus_volume(bus_name: StringName, linear: float) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx == -1:
		Log.error("Audio bus does not exist: %s" % bus_name, "AudioManager")
		return
	AudioServer.set_bus_volume_db(idx, linear_to_db(clampf(linear, 0.0, 1.0)))
	AudioServer.set_bus_mute(idx, linear <= 0.001)


func play_sfx(sound: StringName, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	if not enabled or not _streams.has(sound):
		return
	var p := _sfx_players[_sfx_next]
	_sfx_next = (_sfx_next + 1) % SFX_POOL
	p.stream = _streams[sound]
	p.volume_db = volume_db
	p.pitch_scale = pitch
	p.play()


func play_ui(sound: StringName = &"click") -> void:
	if not enabled or not _streams.has(sound):
		return
	_ui_player.stream = _streams[sound]
	_ui_player.play()


func play_music() -> void:
	_music_wanted = true
	if enabled and _music_player.stream != null and not _music_player.playing:
		_music_player.play()


func stop_music() -> void:
	_music_wanted = false
	if enabled:
		_music_player.stop()


## Reproductor en bucle propio (motor, viento) para que lo controle quien lo crea.
func make_loop_player(sound: StringName, bus: StringName) -> AudioStreamPlayer:
	if not enabled or not _streams.has(sound):
		return null
	var p := _make_player(bus)
	p.stream = _streams[sound]
	return p
