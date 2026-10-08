class_name AudioSynth
extends RefCounted
## Síntesis de todos los sonidos y la música del juego por código: sin archivos
## externos, sin copyright y con peso casi nulo. Mono, 16 bits, 22050 Hz.
##
## Técnicas: pulsos de escape (motor), parciales inarmónicos (metal/campanas),
## ruido filtrado (tierra, agua, golpes), eco, saturación suave y una pista
## con batería, bajo, pads y arpegio.

const RATE := 22050


# --- Utilidades ----------------------------------------------------------------------

static func _to_stream(samples: PackedFloat32Array, loop: bool = false) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		bytes.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = bytes
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = samples.size()
	return w


static func _buf(seconds: float) -> PackedFloat32Array:
	var b := PackedFloat32Array()
	b.resize(int(seconds * RATE))
	return b


## `prime`: para bucles. Una pasada previa deja el filtro en el estado en que acaba
## el bucle, así el principio empalma con el final sin chasquido.
static func _lowpass(b: PackedFloat32Array, alpha: float, prime: bool = false) -> void:
	var y := 0.0
	if prime:
		for i in b.size():
			y += (b[i] - y) * alpha
	for i in b.size():
		y += (b[i] - y) * alpha
		b[i] = y


static func _highpass(b: PackedFloat32Array, alpha: float, prime: bool = false) -> void:
	var y := 0.0
	if prime:
		for i in b.size():
			y += (b[i] - y) * alpha
	for i in b.size():
		y += (b[i] - y) * alpha
		b[i] = b[i] - y


## Eco simple: copia retrasada con realimentación.
static func _echo(b: PackedFloat32Array, delay_s: float, feedback: float, mix: float) -> void:
	var d := int(delay_s * RATE)
	for i in range(d, b.size()):
		b[i] += b[i - d] * feedback * mix


static func _soft_clip(b: PackedFloat32Array, drive: float = 1.2) -> void:
	for i in b.size():
		b[i] = tanh(b[i] * drive)


static func _normalize(b: PackedFloat32Array, peak: float) -> void:
	var m := 0.0001
	for v in b:
		m = maxf(m, absf(v))
	for i in b.size():
		b[i] = b[i] / m * peak


## Tono con envolvente de decaimiento exponencial, sumado sobre `b` desde `start` s.
## shape: 0 seno · 1 cuadrada · 2 diente de sierra.
static func _tone(b: PackedFloat32Array, start: float, dur: float, freq: float, vol: float,
		decay: float = 6.0, shape: int = 0, slide: float = 0.0, attack: float = 0.0025) -> void:
	var s0 := int(start * RATE)
	var n := int(dur * RATE)
	var phase := 0.0
	for i in n:
		if s0 + i >= b.size():
			break
		var t := float(i) / RATE
		phase += (freq + slide * t) / RATE
		var x := 0.0
		match shape:
			0: x = sin(phase * TAU)
			1: x = 1.0 if fmod(phase, 1.0) < 0.5 else -1.0
			2: x = fmod(phase, 1.0) * 2.0 - 1.0
		b[s0 + i] += x * vol * exp(-decay * t) * minf(1.0, t / attack)


static func _noise(b: PackedFloat32Array, start: float, dur: float, vol: float, decay: float, lowpass: float, seed_v: int = 1234) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var s0 := int(start * RATE)
	var n := int(dur * RATE)
	var y := 0.0
	for i in n:
		if s0 + i >= b.size():
			break
		var t := float(i) / RATE
		y += (rng.randf_range(-1.0, 1.0) - y) * lowpass
		b[s0 + i] += y * vol * exp(-decay * t)


# --- Efectos ---------------------------------------------------------------------------------

static func make(sound: StringName) -> AudioStreamWAV:
	var b: PackedFloat32Array
	match sound:
		&"click":
			b = _buf(0.08)
			_noise(b, 0.0, 0.02, 0.5, 90.0, 0.6)
			_tone(b, 0.0, 0.06, 1250.0, 0.35, 60.0)
		&"coin":
			b = _buf(0.7)
			for p in [[1568.0, 9.0, 0.34], [2093.0, 13.0, 0.2], [3136.0, 20.0, 0.12], [4186.0, 28.0, 0.06]]:
				_tone(b, 0.0, 0.6, p[0], p[2], p[1])
				_tone(b, 0.075, 0.55, p[0] * 1.335, p[2] * 0.9, p[1])
			_echo(b, 0.11, 0.5, 0.6)
		&"checkpoint":
			b = _buf(0.9)
			_tone(b, 0.0, 0.25, 500.0, 0.2, 7.0, 0, 1400.0)
			for i in 3:
				_tone(b, 0.12 + i * 0.09, 0.6, [784.0, 988.0, 1319.0][i], 0.26, 5.0)
				_tone(b, 0.12 + i * 0.09, 0.4, [784.0, 988.0, 1319.0][i] * 2.0, 0.08, 9.0)
			_echo(b, 0.14, 0.45, 0.6)
		&"land":
			b = _buf(0.45)
			_tone(b, 0.0, 0.35, 85.0, 0.9, 13.0, 0, -140.0, 0.001)
			_noise(b, 0.0, 0.3, 0.7, 14.0, 0.18, 77)
			_noise(b, 0.0, 0.1, 0.3, 40.0, 0.5, 78)
			_lowpass(b, 0.5)
		&"crash":
			b = _buf(1.1)
			_noise(b, 0.0, 0.9, 0.9, 5.5, 0.33, 91)
			_tone(b, 0.0, 0.6, 60.0, 0.9, 7.0, 0, -35.0, 0.001)
			for p in [[196.0, 8.0], [311.0, 9.0], [523.0, 11.0], [817.0, 13.0], [1290.0, 17.0]]:
				_tone(b, 0.01, 0.8, p[0], 0.16, p[1], 1)
			_noise(b, 0.08, 0.5, 0.35, 9.0, 0.7, 92)
			_echo(b, 0.07, 0.35, 0.6)
		&"win":
			b = _buf(1.6)
			for i in 4:
				var f: float = [523.25, 659.25, 783.99, 1046.5][i]
				_tone(b, i * 0.13, 1.0, f, 0.18, 3.0, 2)
				_tone(b, i * 0.13, 1.0, f * 2.0, 0.07, 4.0, 0)
			for f in [523.25, 659.25, 783.99]:
				_tone(b, 0.52, 1.0, f, 0.12, 2.2, 2)
			_lowpass(b, 0.42)
			_echo(b, 0.16, 0.5, 0.6)
		&"lose":
			b = _buf(1.2)
			for i in 3:
				_tone(b, i * 0.24, 0.7, [392.0, 349.2, 261.6][i], 0.22, 4.0, 1)
			_lowpass(b, 0.2)
			_echo(b, 0.12, 0.4, 0.5)
		&"beep":
			b = _buf(0.22)
			_tone(b, 0.0, 0.2, 660.0, 0.4, 9.0)
			_tone(b, 0.0, 0.2, 1320.0, 0.12, 12.0)
		&"go":
			b = _buf(0.7)
			_tone(b, 0.0, 0.6, 990.0, 0.35, 4.0, 1)
			_tone(b, 0.0, 0.6, 1980.0, 0.14, 5.0)
			_lowpass(b, 0.5)
			_echo(b, 0.1, 0.4, 0.5)
		&"splash":
			b = _buf(0.7)
			_noise(b, 0.0, 0.6, 1.0, 6.0, 0.45, 55)
			_highpass(b, 0.12)
			var rng := RandomNumberGenerator.new()
			rng.seed = 5
			for i in 7:
				_tone(b, rng.randf_range(0.02, 0.35), 0.12, rng.randf_range(500.0, 1500.0), 0.12, 28.0, 0, rng.randf_range(300.0, 900.0))
		_:
			return null
	_soft_clip(b, 1.1)
	return _to_stream(b)


# --- Bucles continuos ------------------------------------------------------------------------

## Motor monocilíndrico: 50 pulsos de escape por segundo (periodo de 441 muestras →
## empalme perfecto). El tono final lo da pitch_scale.
static func engine_loop() -> AudioStreamWAV:
	var period := 441
	var b := PackedFloat32Array()
	b.resize(period * 50)
	var rng := RandomNumberGenerator.new()
	rng.seed = 321
	for k in 50:
		var strength := 1.0 if k % 2 == 0 else 0.72
		for i in period:
			var t := float(i) / RATE
			var v := sin(TAU * 92.0 * t) * exp(-t * 52.0) * 0.85
			v += sin(TAU * 184.0 * t) * exp(-t * 85.0) * 0.4
			v += (fmod(380.0 * t, 1.0) * 2.0 - 1.0) * exp(-t * 130.0) * 0.28
			v += rng.randf_range(-1.0, 1.0) * exp(-t * 230.0) * 0.22
			b[k * period + i] = v * strength
	_lowpass(b, 0.55, true)
	_normalize(b, 0.7)
	return _to_stream(b, true)


## Capa aguda del motor (vibración de alta rpm): se mezcla al subir de revoluciones.
static func engine_high_loop() -> AudioStreamWAV:
	var n := 22050
	var b := PackedFloat32Array()
	b.resize(n)
	for i in n:
		var saw := float(i % 147) / 147.0 * 2.0 - 1.0          # 150 Hz
		var saw2 := float(i % 98) / 98.0 * 2.0 - 1.0           # 225 Hz
		var am := 0.65 + 0.35 * sin(TAU * float(i % 441) / 441.0)  # 50 Hz
		b[i] = (saw * 0.6 + saw2 * 0.35) * am
	_lowpass(b, 0.3, true)
	_normalize(b, 0.55)
	return _to_stream(b, true)


## Rodadura sobre tierra: ruido granulado de banda media, empalmado con fundido cruzado.
static func dirt_loop() -> AudioStreamWAV:
	var n := int(1.6 * RATE)
	var fade := 2400
	var raw := _buf(1.6 + float(fade) / RATE)
	_noise(raw, 0.0, 1.6 + float(fade) / RATE, 1.0, 0.0, 0.5, 404)
	_highpass(raw, 0.06, true)
	var b := PackedFloat32Array()
	b.resize(n)
	for i in n:
		b[i] = raw[i]
	for i in fade:
		var k := float(i) / fade
		b[i] = raw[i] * k + raw[n + i] * (1.0 - k)
	_normalize(b, 0.6)
	return _to_stream(b, true)


## Viento / ambiente: ruido suave con empalme por fundido cruzado.
static func wind_loop() -> AudioStreamWAV:
	var n := int(2.0 * RATE)
	var fade := 3000
	var raw := _buf(2.0 + float(fade) / RATE)
	_noise(raw, 0.0, 2.0 + float(fade) / RATE, 1.0, 0.0, 0.07, 606)
	var b := PackedFloat32Array()
	b.resize(n)
	for i in n:
		b[i] = raw[i]
	for i in fade:
		var k := float(i) / fade
		b[i] = raw[i] * k + raw[n + i] * (1.0 - k)
	_normalize(b, 0.7)
	return _to_stream(b, true)


# --- Música ---------------------------------------------------------------------------------------

## 128 bpm, 4 compases (Am–F–C–G) = 7.5 s en bucle: batería, bajo, pad y arpegio.
static func music_loop() -> AudioStreamWAV:
	var beat := 60.0 / 128.0
	var bar := beat * 4.0
	var b := _buf(bar * 4.0)
	var roots := [110.0, 87.31, 130.81, 98.0]
	var chords := [[220.0, 261.63, 329.63], [174.61, 220.0, 261.63], [261.63, 329.63, 392.0], [196.0, 246.94, 293.66]]
	var arp := [0, 1, 2, 1, 2, 1, 0, 2]
	for c in 4:
		var t0 := c * bar
		# Batería.
		for k in 4:
			_tone(b, t0 + k * beat, 0.22, 150.0, 0.75, 20.0, 0, -520.0, 0.001)   # bombo
			if k == 1 or k == 3:
				_noise(b, t0 + k * beat, 0.18, 0.4, 20.0, 0.5, 11 + c * 4 + k)
				_tone(b, t0 + k * beat, 0.12, 190.0, 0.2, 25.0)                  # caja
		for e in 8:
			var open_hat := e % 2 == 1
			var hat := _buf(0.06)
			_noise(hat, 0.0, 0.06, 0.22 if open_hat else 0.12, 55.0 if open_hat else 90.0, 0.95, 31 + e)
			_highpass(hat, 0.5)
			var s0 := int((t0 + e * beat * 0.5) * RATE)
			for i in hat.size():
				if s0 + i < b.size():
					b[s0 + i] += hat[i]
		# Bajo en corcheas con salto de octava.
		for e in 8:
			var f: float = roots[c] * (2.0 if e % 4 == 3 else 1.0)
			_tone(b, t0 + e * beat * 0.5, beat * 0.45, f, 0.2, 7.0, 2, 0.0, 0.004)
		# Pad suave con tres sierras por acorde.
		for f in chords[c]:
			_tone(b, t0, bar - 0.05, f * 0.5, 0.045, 0.45, 2, 0.0, 0.25)
			_tone(b, t0, bar - 0.05, f * 0.503, 0.04, 0.45, 2, 0.0, 0.25)
		# Arpegio.
		for s in 8:
			var f2: float = chords[c][arp[s]] * (2.0 if s % 4 == 2 else 1.0)
			_tone(b, t0 + s * beat * 0.5, beat * 0.5, f2, 0.075, 8.0, 1)
	_lowpass(b, 0.45)
	_echo(b, beat * 0.75, 0.4, 0.5)
	_soft_clip(b, 1.3)
	_normalize(b, 0.85)
	# Evita un chasquido al empalmar el bucle.
	for i in 400:
		var k := float(i) / 400.0
		b[b.size() - 1 - i] *= k
	return _to_stream(b, true)
