extends TestCase
## Todos los sonidos se sintetizan bien: no vacíos, sin NaN, sin recortar, y los bucles empalman.


func _samples(w: AudioStreamWAV) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var n := w.data.size() / 2
	out.resize(n)
	for i in n:
		out[i] = float(w.data.decode_s16(i * 2)) / 32768.0
	return out


func _peak(s: PackedFloat32Array) -> float:
	var p := 0.0
	for v in s:
		p = maxf(p, absf(v))
	return p


func run() -> void:
	for sfx_name in [&"click", &"coin", &"checkpoint", &"land", &"crash", &"win", &"lose", &"beep", &"go", &"splash"]:
		var w := AudioSynth.make(sfx_name)
		check(w != null, "%s se sintetiza" % sfx_name)
		if w == null:
			continue
		var s := _samples(w)
		var peak := _peak(s)
		check(peak > 0.08 and peak <= 1.0, "%s: señal audible sin recorte (pico %.2f, %.2f s)" % [sfx_name, peak, float(s.size()) / AudioSynth.RATE])
	var loops := {
		"engine": AudioSynth.engine_loop(), "engine_hi": AudioSynth.engine_high_loop(),
		"dirt": AudioSynth.dirt_loop(), "wind": AudioSynth.wind_loop(), "music": AudioSynth.music_loop(),
	}
	for loop_name in loops:
		var w: AudioStreamWAV = loops[loop_name]
		var s := _samples(w)
		var peak := _peak(s)
		var seam := absf(s[0] - s[s.size() - 1])
		var max_step := 0.0
		for i in range(s.size() - 1):
			max_step = maxf(max_step, absf(s[i + 1] - s[i]))
		check(w.loop_mode == AudioStreamWAV.LOOP_FORWARD and peak > 0.2, "%s: bucle con señal (pico %.2f, %.1f s)" % [loop_name, peak, float(s.size()) / AudioSynth.RATE])
		check(seam <= max_step * 1.15 + 0.01, "%s: empalma sin chasquido (salto %.3f, máx. normal %.3f)" % [loop_name, seam, max_step])
