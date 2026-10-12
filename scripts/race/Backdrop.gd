class_name Backdrop
extends CanvasLayer
## Fondo con degradado de cielo y dos capas de mesetas con parallax.
## Puramente decorativo y generado por código (sin assets externos).
## `paint()` es estático para reutilizarlo en el fondo de los menús.

var camera: Camera2D
var track: TrackData
var x_offset: float = 0.0   ## Suma de los saltos de vuelta: el paisaje lejano sigue sin cortes.

var _canvas: Control


func _ready() -> void:
	layer = -10
	_canvas = Control.new()
	UITheme.full_rect(_canvas)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.draw.connect(_on_draw)
	add_child(_canvas)


func _process(_delta: float) -> void:
	_canvas.queue_redraw()


func _on_draw() -> void:
	if track == null or camera == null:
		return
	paint(_canvas, _canvas.size, camera.get_screen_center_position() + Vector2(x_offset, 0.0), track)


static func paint(canvas: Control, size: Vector2, cam: Vector2, t: TrackData, with_sun: bool = true) -> void:
	var mid := t.sky_top.lerp(t.sky_bottom, 0.55)
	var quad_top := PackedVector2Array([Vector2(0, 0), Vector2(size.x, 0), Vector2(size.x, size.y * 0.5), Vector2(0, size.y * 0.5)])
	canvas.draw_polygon(quad_top, PackedColorArray([t.sky_top, t.sky_top, mid, mid]))
	var quad_bot := PackedVector2Array([Vector2(0, size.y * 0.5), Vector2(size.x, size.y * 0.5), Vector2(size.x, size.y), Vector2(0, size.y)])
	canvas.draw_polygon(quad_bot, PackedColorArray([mid, mid, t.sky_bottom, t.sky_bottom]))
	if with_sun and (t.biome == &"noche" or t.biome == &"halloween" or t.biome == &"navidad" or t.biome == &"luna" or t.biome == &"ciudad"):
		_night_sky(canvas, size, cam, t.biome)
	elif with_sun and not (t.biome == &"cavernas" or t.biome == &"fabrica" or t.biome == &"oceano" or t.biome == &"volcan"):
		var sun := Vector2(size.x * 0.78, size.y * 0.2)
		for i in 5:  # halo de varios anillos suaves
			canvas.draw_circle(sun, size.y * (0.22 - i * 0.03), Color(1.0, 0.9, 0.62, 0.05 + i * 0.015))
		canvas.draw_circle(sun, size.y * 0.062, Color(1.0, 0.95, 0.75, 1.0))
	if not (t.biome == &"oceano" or t.biome == &"cavernas" or t.biome == &"fabrica" or t.biome == &"volcan"):
		_clouds(canvas, size, cam, Time.get_ticks_msec() / 1000.0)
	_sky_life(canvas, size, cam, t.biome)
	if SpriteArt.enabled and TexturedBackdrop.has_layers(t):
		TexturedBackdrop.paint(canvas, size, cam, t)
		_front_life(canvas, size, cam, t.biome)
		return
	var haze := Color(t.sky_bottom.r, t.sky_bottom.g, t.sky_bottom.b, 0.55)
	# De lejos a cerca: montañas azuladas, mesetas rojizas, colinas con bosque, arbolado cercano.
	var mount := t.sky_bottom.lerp(Color(0.38, 0.44, 0.70), 0.75)
	var mesa := t.sky_bottom.lerp(t.far_color.darkened(0.18), 0.85)
	var forest := t.sky_bottom.lerp(Color(0.24, 0.34, 0.30), 0.78)
	var trees := Color(0.17, 0.25, 0.2).lerp(t.near_color.darkened(0.35), 0.35)
	_ridge(canvas, size, cam, 0.025, 0.02, 0.60, 300.0, mount, 0.0013, 0.6, 0, 36.0, Color(haze.r, haze.g, haze.b, 0.4))
	_ridge(canvas, size, cam, 0.05, 0.035, 0.665, 210.0, mesa, 0.0021, 2.0, 1, 30.0, Color(haze.r, haze.g, haze.b, 0.22))
	_ridge(canvas, size, cam, 0.10, 0.06, 0.69, 150.0, forest, 0.0034, 4.1, 2, 12.0, Color(haze.r, haze.g, haze.b, 0.12))
	_ridge(canvas, size, cam, 0.20, 0.09, 0.715, 100.0, trees, 0.0052, 1.3, 3, 10.0, Color(haze.r, haze.g, haze.b, 0.04))


## Cielo nocturno: estrellas que titilan y una luna con cráteres.
static func _night_sky(canvas: Control, size: Vector2, cam: Vector2, biome: StringName = &"noche") -> void:
	var time := Time.get_ticks_msec() / 1000.0
	for i in 90:
		var x := fposmod(float(i) * 97.3 - cam.x * 0.01, size.x)
		var y := fposmod(float(i) * 53.7, size.y * 0.58)
		var tw := 0.45 + 0.55 * sin(time * (0.8 + fmod(float(i) * 0.37, 1.4)) + float(i))
		canvas.draw_circle(Vector2(x, y), 1.0 + fmod(float(i) * 0.13, 1.3), Color(0.9, 0.95, 1.0, 0.25 + 0.6 * tw))
	if biome == &"navidad":
		# Aurora boreal: cintas verdes y violetas que ondulan.
		for band in 3:
			var pts := PackedVector2Array()
			for k in 25:
				var u := float(k) / 24.0
				pts.append(Vector2(size.x * u, size.y * (0.16 + 0.07 * band) + sin(u * 5.0 + time * 0.4 + float(band)) * size.y * 0.05))
			var col := Color(0.25, 0.95, 0.6, 0.16) if band != 1 else Color(0.6, 0.4, 0.95, 0.14)
			canvas.draw_polyline(pts, col, size.y * 0.09)
	if biome == &"luna":
		# La Tierra, grande, con mares y nubes.
		var earth := Vector2(size.x * 0.74, size.y * 0.24)
		canvas.draw_circle(earth, size.y * 0.2, Color(0.4, 0.6, 1.0, 0.1))
		canvas.draw_circle(earth, size.y * 0.15, Color(0.12, 0.3, 0.7))
		for c in [Vector2(-0.05, -0.03), Vector2(0.04, 0.02), Vector2(-0.01, 0.07)]:
			canvas.draw_circle(earth + c * size.y, size.y * 0.045, Color(0.25, 0.55, 0.3))
		canvas.draw_circle(earth + Vector2(0.03, -0.06) * size.y, size.y * 0.03, Color(1, 1, 1, 0.55))
		return
	var moon := Vector2(size.x * 0.78, size.y * 0.2)
	var halo := Color(1.0, 0.6, 0.2) if biome == &"halloween" else Color(0.7, 0.8, 1.0)
	var disc := Color(1.0, 0.62, 0.22) if biome == &"halloween" else Color(0.93, 0.95, 1.0)
	var radius := 0.09 if biome == &"halloween" else 0.062
	for i in 3:
		canvas.draw_circle(moon, size.y * (radius * 1.9 - i * 0.03), Color(halo.r, halo.g, halo.b, 0.05 + i * 0.03))
	canvas.draw_circle(moon, size.y * radius, disc)
	for c in [Vector2(-0.02, -0.01), Vector2(0.025, 0.012), Vector2(-0.005, 0.03)]:
		canvas.draw_circle(moon + c * size.y, size.y * 0.011, Color(0.74, 0.78, 0.9, 0.7))


## Perfil de una capa de fondo (0..1): 0 montañas con picos, 1 mesetas, 2 colinas con copas, 3 pinos.
static func _ridge_height(wx: float, freq: float, phase: float, kind: int) -> float:
	match kind:
		0:
			var a := 1.0 - absf(sin(wx * freq + phase))
			var b := 1.0 - absf(sin(wx * freq * 2.3 + phase * 1.7))
			return clampf(a * 0.62 + b * 0.28 + 0.1, 0.0, 1.0)
		1:
			var v := sin(wx * freq + phase) * 0.6 + sin(wx * freq * 2.9 + phase * 2.0) * 0.4
			return smoothstep(-0.25, 0.25, v) * 0.82 + 0.08 + sin(wx * 0.05) * 0.02
		2:
			var v := sin(wx * freq + phase) * 0.5 + sin(wx * freq * 2.4 + phase * 1.3) * 0.22 + 0.55
			var canopy := absf(sin(wx * 0.11 + phase)) * 0.07 + absf(sin(wx * 0.23)) * 0.04
			return clampf(v * 0.8 + canopy, 0.0, 1.0)
		_:
			var v := sin(wx * freq + phase) * 0.4 + 0.5
			var tri := 1.0 - absf(fposmod(wx, 52.0) / 26.0 - 1.0)  # dientes de sierra = pinos
			return clampf(v * 0.6 + tri * 0.4 * (0.6 + 0.4 * sin(wx * 0.013)), 0.0, 1.0)


static func _ridge(canvas: Control, size: Vector2, cam: Vector2, px: float, py: float, base_frac: float,
		amp: float, color: Color, freq: float, phase: float, kind: int, step: float, haze: Color) -> void:
	var origin := cam.x * px
	var base_y := size.y * base_frac - cam.y * py
	var first := floorf(origin / step) * step
	var n := int(size.x / step) + 3
	var top_pts := PackedVector2Array()
	for i in n:
		var wx := first + i * step
		top_pts.append(Vector2(wx - origin, base_y - _ridge_height(wx, freq, phase, kind) * amp))
	var poly := PackedVector2Array(top_pts)
	var cols := PackedColorArray()
	for p in top_pts:
		cols.append(color.lightened(0.1))
	poly.append(Vector2(top_pts[n - 1].x, size.y + 300.0))
	poly.append(Vector2(top_pts[0].x, size.y + 300.0))
	cols.append(color.darkened(0.14))
	cols.append(color.darkened(0.14))
	canvas.draw_polygon(poly, cols)
	# Bruma: el borde superior se funde con el cielo y la base se aclara.
	var hz := PackedVector2Array(top_pts)
	var hc := PackedColorArray()
	for p in top_pts:
		hc.append(Color(haze.r, haze.g, haze.b, haze.a * 0.35))
	for i in range(n - 1, -1, -1):
		hz.append(top_pts[i] + Vector2(0.0, amp * 0.9))
		hc.append(Color(haze.r, haze.g, haze.b, haze.a))
	canvas.draw_polygon(hz, hc)


## Vida en el cielo, detrás de las montañas: aves, murciélagos, luces voladoras.
static func _sky_life(canvas: Control, size: Vector2, cam: Vector2, biome: StringName) -> void:
	var time := Time.get_ticks_msec() / 1000.0
	match biome:
		&"valle", &"desierto", &"parque", &"playa", &"estadio", &"selva", &"cielo", &"piramide", &"sakura", &"otono", &"sabana":
			# Bandadas lejanas: aparecen de vez en cuando por arriba, cruzan pequeñas y despacio y desaparecen.
			# Se mueven con el tiempo y casi nada con la cámara, como si estuvieran en el horizonte.
			for f in 2:
				var period := 38.0 + float(f) * 17.0
				var life := 15.0
				var t := fposmod(time + float(f) * 21.0, period)
				if t > life:
					continue
				var u := t / life
				var fade := smoothstep(0.0, 0.12, u) * (1.0 - smoothstep(0.88, 1.0, u))
				var lead_x := size.x * (-0.08 + 1.16 * u) - cam.x * 0.01
				var lead_y := size.y * (0.07 + 0.07 * float(f)) + sin(time * 0.5 + float(f)) * 4.0 - u * size.y * 0.03
				var n := 5 if f == 0 else 3
				for k in n:
					var side := 1.0 if k % 2 == 0 else -1.0
					var rank := float((k + 1) / 2)
					var pos := Vector2(lead_x - rank * 20.0, lead_y + side * rank * 8.0 + sin(time * 1.1 + float(k)) * 1.2)
					_bird(canvas, pos, 8.5 - rank * 0.8, time * (4.6 + float(k) * 0.3) + float(k) * 1.3, Color(0.2, 0.2, 0.3, 0.7 * fade))
		&"halloween":
			for i in 7:
				var span := size.x + 300.0
				var x := fposmod(float(i) * 283.0 - time * (40.0 + float(i) * 7.0) - cam.x * 0.04, span) - 150.0
				var y := size.y * (0.1 + 0.28 * fmod(float(i) * 0.43, 1.0)) + sin(time * 2.1 + float(i) * 2.0) * 22.0
				_bat(canvas, Vector2(x, y), 14.0, time * 11.0 + float(i))
		&"ciudad":
			for i in 5:
				var span := size.x + 400.0
				var x := fposmod(float(i) * 397.0 + time * (60.0 + float(i) * 15.0) - cam.x * 0.02, span) - 200.0
				var y := size.y * (0.12 + 0.25 * fmod(float(i) * 0.41, 1.0))
				canvas.draw_rect(Rect2(x - 14.0, y - 3.0, 28.0, 6.0), Color(0.9, 0.9, 1.0, 0.9))
				canvas.draw_circle(Vector2(x - 16.0, y), 3.0, Color(1.0, 0.4, 0.4, 0.5 + 0.5 * sin(time * 4.0 + float(i))))
				canvas.draw_line(Vector2(x - 16.0, y), Vector2(x - 70.0, y), Color(1.0, 0.5, 0.6, 0.18), 3.0)
		&"luna":
			var u := fposmod(time * 0.25, 1.0)
			if u < 0.2:
				var p := Vector2(size.x * (0.9 - u * 3.5), size.y * (0.08 + u * 1.8))
				canvas.draw_line(p, p + Vector2(60.0, -34.0), Color(1, 1, 1, 0.8 * (1.0 - u * 5.0)), 2.0)


static func _bird(canvas: Control, p: Vector2, s: float, phase: float, col: Color) -> void:
	var flap := sin(phase)
	var belly := col.lightened(0.18)
	# Ala lejana (más oscura), detrás del cuerpo.
	_wing(canvas, p + Vector2(s * 0.05, -s * 0.02), s, flap * 0.85 + 0.1, col.darkened(0.25), -1.0)
	# Cola en abanico.
	canvas.draw_colored_polygon(PackedVector2Array([p + Vector2(-s * 0.55, -s * 0.04), p + Vector2(-s * 1.05, -s * 0.16), p + Vector2(-s * 1.0, s * 0.12), p + Vector2(-s * 0.5, s * 0.1)]), col)
	# Cuerpo y cabeza.
	canvas.draw_colored_polygon(PackedVector2Array([p + Vector2(-s * 0.6, 0.0), p + Vector2(-s * 0.25, -s * 0.2), p + Vector2(s * 0.3, -s * 0.18), p + Vector2(s * 0.52, -s * 0.05), p + Vector2(s * 0.2, s * 0.17), p + Vector2(-s * 0.3, s * 0.15)]), col)
	canvas.draw_colored_polygon(PackedVector2Array([p + Vector2(-s * 0.2, s * 0.05), p + Vector2(s * 0.3, s * 0.0), p + Vector2(s * 0.2, s * 0.16), p + Vector2(-s * 0.25, s * 0.14)]), belly)
	canvas.draw_circle(p + Vector2(s * 0.5, -s * 0.1), s * 0.17, col)
	canvas.draw_colored_polygon(PackedVector2Array([p + Vector2(s * 0.62, -s * 0.15), p + Vector2(s * 0.86, -s * 0.07), p + Vector2(s * 0.62, -s * 0.04)]), Color(0.95, 0.7, 0.2, col.a))
	canvas.draw_circle(p + Vector2(s * 0.55, -s * 0.13), maxf(s * 0.035, 0.8), Color(1, 1, 1, col.a))
	# Ala cercana, delante.
	_wing(canvas, p + Vector2(s * 0.1, -s * 0.05), s, flap, col, 1.0)


## Ala rellena: borde de ataque curvo y borde de salida con plumas. `flap` va de -1 (abajo) a 1 (arriba).
static func _wing(canvas: Control, root: Vector2, s: float, flap: float, col: Color, depth: float) -> void:
	var tip := root + Vector2(-s * 0.75 * (1.0 - 0.25 * absf(flap)), -flap * s * 1.15)
	var lead := root + Vector2(-s * 0.1, -flap * s * 0.55 - s * 0.16)
	var trail := root + Vector2(-s * 0.5, -flap * s * 0.42 + s * 0.1)
	var feather1 := tip + Vector2(s * 0.12, s * 0.05 + flap * s * 0.1)
	var feather2 := trail + Vector2(s * 0.0, s * 0.16 - flap * s * 0.05)
	var base := root + Vector2(s * 0.12, 0.0)
	var back := root + Vector2(-s * 0.3, s * 0.1)
	for tri in [[base, lead, tip], [base, tip, feather1], [base, feather1, trail], [base, trail, feather2], [base, feather2, back]]:
		canvas.draw_primitive(PackedVector2Array(tri), PackedColorArray([col, col, col]), PackedVector2Array())


static func _bat(canvas: Control, p: Vector2, s: float, phase: float) -> void:
	var flap := sin(phase) * s * 0.55
	var col := Color(0.04, 0.02, 0.08, 0.95)
	for side in [-1.0, 1.0]:
		var tip := p + Vector2(side * s * 1.3, -flap)
		var low := p + Vector2(side * s * 0.9, s * 0.3)
		var inner := p + Vector2(side * s * 0.4, 0.0)
		for tri in [[p, tip, low], [p, low, inner]]:
			canvas.draw_primitive(PackedVector2Array(tri), PackedColorArray([col, col, col]), PackedVector2Array())
	canvas.draw_circle(p, s * 0.28, col)


## Vida por delante de las montañas: nieve que cae, niebla que se mueve, luciérnagas.
## Fondo marino: rayos de luz, bancos de peces, tortuga y mantarraya lejanas, burbujas de todos los tamaños y plancton.
static func _underwater(canvas: Control, size: Vector2, cam: Vector2, time: float) -> void:
	# Oscurece hacia el fondo, como el agua profunda.
	canvas.draw_polygon(PackedVector2Array([Vector2(0, size.y * 0.35), Vector2(size.x, size.y * 0.35), Vector2(size.x, size.y), Vector2(0, size.y)]),
		PackedColorArray([Color(0.0, 0.2, 0.28, 0.0), Color(0.0, 0.2, 0.28, 0.0), Color(0.0, 0.15, 0.22, 0.5), Color(0.0, 0.15, 0.22, 0.5)]))
	# Rayos de luz que bajan de la superficie y se mecen.
	for i in 6:
		var x0 := size.x * (0.05 + 0.18 * float(i)) + sin(time * 0.25 + float(i) * 1.9) * 60.0 - cam.x * 0.01
		var w := 50.0 + 40.0 * fmod(float(i) * 0.37, 1.0)
		var lean := 160.0 + 40.0 * sin(time * 0.2 + float(i))
		canvas.draw_polygon(PackedVector2Array([Vector2(x0, 0), Vector2(x0 + w, 0), Vector2(x0 + w + lean + 90.0, size.y * 0.85), Vector2(x0 + lean - 40.0, size.y * 0.85)]),
			PackedColorArray([Color(0.8, 1.0, 1.0, 0.15), Color(0.8, 1.0, 1.0, 0.15), Color(0.8, 1.0, 1.0, 0.0), Color(0.8, 1.0, 1.0, 0.0)]))
	# Bancos de peces a distintas profundidades, cada uno con su rumbo y velocidad.
	for s in 4:
		var dir := 1.0 if s % 2 == 0 else -1.0
		var span := size.x + 600.0
		var lead := fposmod(float(s) * 517.0 + time * dir * (24.0 + float(s) * 9.0) - cam.x * (0.03 + float(s) * 0.015), span) - 300.0
		var base_y := size.y * (0.16 + 0.17 * float(s)) + sin(time * 0.4 + float(s)) * 18.0
		var col: Color = [Color(0.95, 0.8, 0.3), Color(0.5, 0.85, 0.9), Color(0.95, 0.5, 0.4), Color(0.7, 0.8, 1.0)][s]
		for k in 9 + s * 2:
			var fx := lead - dir * (float(k) * 17.0 + fmod(float(k * 7), 5.0) * 6.0)
			var fy := base_y + sin(float(k) * 2.3 + time * 0.8) * 22.0 + fmod(float(k) * 13.0, 30.0) - 15.0
			_fish(canvas, Vector2(fx, fy), 6.0 + float(s) * 1.6, dir, time * 7.0 + float(k), Color(col.r, col.g, col.b, 0.55))
	# Tortuga y mantarraya que cruzan despacio por el fondo.
	var tu := fposmod(time * 0.016 + 0.2, 1.0)
	_turtle(canvas, Vector2(size.x * (1.1 - 1.3 * tu), size.y * 0.3 + sin(time * 0.5) * 14.0), 34.0, time)
	var mu := fposmod(time * 0.011 + 0.65, 1.0)
	_manta(canvas, Vector2(size.x * (-0.2 + 1.4 * mu), size.y * 0.5 + sin(time * 0.35) * 22.0), 54.0, time)
	# Plancton a la deriva.
	for i in 55:
		var px := fposmod(float(i) * 97.0 + time * (5.0 + fmod(float(i), 7.0)) - cam.x * 0.06, size.x)
		var py := fposmod(float(i) * 61.0 - time * (3.0 + fmod(float(i), 5.0)) + sin(time * 0.6 + float(i)) * 8.0, size.y)
		canvas.draw_circle(Vector2(px, py), 1.2 + fmod(float(i), 3.0) * 0.5, Color(0.9, 1.0, 1.0, 0.18 + 0.12 * sin(time + float(i))))
	# Burbujas: chorros desde el fondo (crecen al subir) y alguna suelta, de tamaños distintos.
	for v in 5:
		var vx := fposmod(float(v) * 311.0 + 90.0 - cam.x * 0.14, size.x + 200.0) - 100.0
		for k in 9:
			var rate := 0.16 + fmod(float(v * 9 + k) * 0.071, 0.14)
			var u := fposmod(time * rate + float(k) * 0.37 + float(v) * 0.21, 1.0)
			var r := 1.5 + u * (3.5 + fmod(float(k * 3 + v), 4.0))
			var bx := vx + sin(time * 1.3 + float(k) * 1.7 + u * 6.0) * (6.0 + u * 22.0)
			_bubble(canvas, Vector2(bx, size.y * (1.02 - u * 1.05)), r, 0.5 * (1.0 - u * 0.5))
	for i in 12:
		var u2 := fposmod(time * (0.05 + fmod(float(i) * 0.013, 0.05)) + float(i) * 0.31, 1.0)
		var bx2 := fposmod(float(i) * 173.0 - cam.x * 0.1, size.x) + sin(time + float(i)) * 12.0
		_bubble(canvas, Vector2(bx2, size.y * (1.0 - u2)), 2.0 + fmod(float(i) * 1.3, 6.0), 0.4)


static func _bubble(canvas: Control, p: Vector2, r: float, a: float) -> void:
	canvas.draw_circle(p, r, Color(0.8, 1.0, 1.0, a * 0.12))
	canvas.draw_arc(p, r, 0.0, TAU, 12, Color(0.9, 1.0, 1.0, a), 1.2)
	canvas.draw_circle(p + Vector2(-r * 0.35, -r * 0.35), maxf(r * 0.22, 0.6), Color(1, 1, 1, a))


static func _fish(canvas: Control, p: Vector2, s: float, dir: float, phase: float, col: Color) -> void:
	var wag := sin(phase) * s * 0.35
	var body := PackedVector2Array()
	for k in 10:
		var a := TAU * float(k) / 10.0
		body.append(p + Vector2(cos(a) * s * dir, sin(a) * s * 0.45))
	canvas.draw_colored_polygon(body, col)
	canvas.draw_colored_polygon(PackedVector2Array([p + Vector2(-s * 0.8 * dir, 0.0), p + Vector2(-s * 1.5 * dir, -s * 0.5 + wag), p + Vector2(-s * 1.5 * dir, s * 0.5 + wag)]), col.darkened(0.15))
	canvas.draw_circle(p + Vector2(s * 0.55 * dir, -s * 0.1), maxf(s * 0.1, 0.8), Color(0.05, 0.1, 0.12, col.a))


static func _turtle(canvas: Control, p: Vector2, s: float, time: float) -> void:
	var shell := Color(0.25, 0.4, 0.3, 0.7)
	var skin := Color(0.45, 0.6, 0.4, 0.7)
	var flap := sin(time * 1.4) * s * 0.35
	canvas.draw_colored_polygon(PackedVector2Array([p + Vector2(-s * 0.2, -s * 0.2), p + Vector2(-s * 1.0, -s * 0.9 + flap), p + Vector2(-s * 0.5, -s * 0.1)]), skin)
	canvas.draw_colored_polygon(PackedVector2Array([p + Vector2(s * 0.3, s * 0.3), p + Vector2(s * 0.9, s * 0.9 - flap), p + Vector2(s * 0.5, s * 0.2)]), skin)
	var sh := PackedVector2Array()
	for k in 14:
		var a := TAU * float(k) / 14.0
		sh.append(p + Vector2(cos(a) * s * 1.1, sin(a) * s * 0.7))
	canvas.draw_colored_polygon(sh, shell)
	canvas.draw_circle(p + Vector2(s * 1.25, -s * 0.15), s * 0.28, skin)
	canvas.draw_circle(p + Vector2(s * 1.33, -s * 0.2), 1.6, Color(0.05, 0.08, 0.08, 0.8))
	canvas.draw_colored_polygon(PackedVector2Array([p + Vector2(-s * 1.0, 0.0), p + Vector2(-s * 1.5, s * 0.15), p + Vector2(-s * 1.0, s * 0.2)]), skin)
	for k in 3:
		canvas.draw_line(p + Vector2(-s * 0.6 + float(k) * s * 0.55, -s * 0.5), p + Vector2(-s * 0.6 + float(k) * s * 0.55, s * 0.5), Color(0.1, 0.2, 0.15, 0.5), 1.5)


static func _manta(canvas: Control, p: Vector2, s: float, time: float) -> void:
	var col := Color(0.2, 0.3, 0.42, 0.62)
	var flap := sin(time * 1.1) * s * 0.4
	var body := PackedVector2Array([p + Vector2(s * 1.0, 0.0), p + Vector2(s * 0.3, -s * 0.25), p + Vector2(-s * 0.1, -s * 0.9 + flap), p + Vector2(-s * 0.5, -s * 0.2),
		p + Vector2(-s * 1.4, s * 0.05), p + Vector2(-s * 0.5, s * 0.25), p + Vector2(-s * 0.1, s * 0.9 - flap), p + Vector2(s * 0.3, s * 0.25)])
	canvas.draw_colored_polygon(body, col)
	canvas.draw_line(p + Vector2(-s * 1.4, s * 0.05), p + Vector2(-s * 2.3, s * 0.15 + sin(time * 2.0) * 6.0), col, 3.0)


static func _front_life(canvas: Control, size: Vector2, cam: Vector2, biome: StringName) -> void:
	var time := Time.get_ticks_msec() / 1000.0
	match biome:
		&"oceano":
			_underwater(canvas, size, cam, time)
			_fog(canvas, size, time, Color(0.3, 0.8, 0.9), 0.22)
		&"volcan":
			_fog(canvas, size, time, Color(0.9, 0.3, 0.1), 0.22)
			for i in 50:
				var x := fposmod(float(i) * 83.0 + sin(time * 0.7 + float(i)) * 26.0 - cam.x * 0.14, size.x)
				var rise := fposmod(time * (40.0 + fmod(float(i) * 7.0, 60.0)) + float(i) * 47.0, size.y)
				var y := size.y - rise
				var a := (1.0 - rise / size.y) * 0.9
				canvas.draw_circle(Vector2(x, y), 1.6 + fmod(float(i), 3.0), Color(1.0, 0.55 + 0.3 * fmod(float(i) * 0.3, 1.0), 0.15, a))
			for i in 30:
				var x2 := fposmod(float(i) * 127.0 - time * (14.0 + fmod(float(i), 9.0)) - cam.x * 0.1, size.x)
				var y2 := fposmod(float(i) * 61.0 + time * (24.0 + fmod(float(i), 11.0)), size.y)
				canvas.draw_circle(Vector2(x2, y2), 1.4, Color(0.55, 0.5, 0.5, 0.45))
		&"otono":
			_fog(canvas, size, time, Color(0.95, 0.75, 0.5), 0.2)
			for i in 28:
				var x := fposmod(float(i) * 91.0 + sin(time * 0.9 + float(i)) * 40.0 + time * 18.0 - cam.x * 0.2, size.x)
				var y := fposmod(float(i) * 53.0 + time * (36.0 + fmod(float(i) * 3.0, 24.0)), size.y)
				var rot := time * 1.4 + float(i)
				var c := Color(0.9, 0.38 + 0.3 * fmod(float(i) * 0.37, 1.0), 0.08, 0.9)
				canvas.draw_colored_polygon(PackedVector2Array([Vector2(x, y) + Vector2(cos(rot), sin(rot)) * 7.0, Vector2(x, y) + Vector2(cos(rot + 2.2), sin(rot + 2.2)) * 4.0, Vector2(x, y) + Vector2(cos(rot + 4.2), sin(rot + 4.2)) * 4.0]), c)
		&"sakura":
			_fog(canvas, size, time, Color(1.0, 0.85, 0.92), 0.14)
			for i in 40:
				var x := fposmod(float(i) * 77.0 + sin(time * 0.8 + float(i)) * 50.0 + time * 22.0 - cam.x * 0.2, size.x)
				var y := fposmod(float(i) * 49.0 + time * (28.0 + fmod(float(i) * 2.0, 20.0)), size.y)
				var rot := time * 1.1 + float(i)
				canvas.draw_colored_polygon(PackedVector2Array([Vector2(x, y) + Vector2(cos(rot), sin(rot)) * 6.0, Vector2(x, y) + Vector2(cos(rot + 2.4), sin(rot + 2.4)) * 3.5, Vector2(x, y) + Vector2(cos(rot + 4.0), sin(rot + 4.0)) * 3.5]), Color(1.0, 0.7, 0.82, 0.9))
		&"sabana":
			_fog(canvas, size, time, Color(1.0, 0.88, 0.55), 0.16)
			for i in 26:
				var x := fposmod(float(i) * 139.0 + time * (10.0 + fmod(float(i), 8.0)) - cam.x * 0.14, size.x)
				var y := size.y * (0.5 + 0.4 * fmod(float(i) * 0.31, 1.0)) + sin(time * 0.8 + float(i)) * 10.0
				canvas.draw_circle(Vector2(x, y), 1.5, Color(1.0, 0.9, 0.6, 0.35 + 0.25 * sin(time + float(i))))
		&"selva", &"cavernas":
			_fog(canvas, size, time, Color(0.75, 1.0, 0.85) if biome == &"selva" else Color(0.5, 0.7, 1.0), 0.18)
			for i in 30:
				var x := fposmod(float(i) * 131.0 + sin(time * 0.5 + float(i)) * 50.0 - cam.x * 0.1, size.x)
				var y := size.y * (0.35 + 0.45 * fmod(float(i) * 0.33, 1.0)) + cos(time * 0.7 + float(i)) * 22.0
				var a := 0.3 + 0.7 * (0.5 + 0.5 * sin(time * 2.0 + float(i) * 1.7))
				var glow := Color(0.9, 1.0, 0.5) if biome == &"selva" else Color(0.7, 0.9, 1.0)
				canvas.draw_circle(Vector2(x, y), 5.0, Color(glow.r, glow.g, glow.b, 0.12 * a))
				canvas.draw_circle(Vector2(x, y), 1.8, Color(glow.r, glow.g, glow.b, a))
		&"fabrica":
			_fog(canvas, size, time, Color(0.85, 0.8, 0.75), 0.16)
			for i in 24:
				var x := fposmod(float(i) * 151.0 - cam.x * 0.1, size.x)
				var y := size.y - fposmod(float(i) * 83.0 + time * (40.0 + fmod(float(i) * 5.0, 50.0)), size.y)
				canvas.draw_circle(Vector2(x, y), 1.6, Color(1.0, 0.7, 0.2, 0.7))
		&"nieve", &"navidad":
			_fog(canvas, size, time, Color(0.9, 0.95, 1.0), 0.22)
			for i in 110:
				var fall := 40.0 + fmod(float(i) * 7.3, 60.0)
				var x := fposmod(float(i) * 53.7 + sin(time * 0.8 + float(i)) * 24.0 - cam.x * 0.15, size.x + 40.0) - 20.0
				var y := fposmod(float(i) * 91.1 + time * fall, size.y + 20.0) - 10.0
				canvas.draw_circle(Vector2(x, y), 1.3 + fmod(float(i) * 0.37, 2.0), Color(1, 1, 1, 0.55 + 0.4 * fmod(float(i) * 0.19, 1.0)))
		&"halloween", &"noche":
			_fog(canvas, size, time, Color(0.55, 0.45, 0.8) if biome == &"halloween" else Color(0.5, 0.6, 0.9), 0.2)
			for i in 26:
				var x := fposmod(float(i) * 137.0 + sin(time * 0.5 + float(i)) * 50.0 - cam.x * 0.1, size.x)
				var y := size.y * (0.45 + 0.35 * fmod(float(i) * 0.31, 1.0)) + cos(time * 0.7 + float(i)) * 20.0
				var a := 0.3 + 0.7 * (0.5 + 0.5 * sin(time * 2.0 + float(i) * 1.7))
				canvas.draw_circle(Vector2(x, y), 5.0, Color(0.9, 1.0, 0.5, 0.12 * a))
				canvas.draw_circle(Vector2(x, y), 1.8, Color(0.95, 1.0, 0.6, a))
		&"valle", &"desierto", &"parque":
			_fog(canvas, size, time, Color(1.0, 0.85, 0.7), 0.08)
		&"playa":
			_fog(canvas, size, time, Color(1.0, 0.95, 0.85), 0.1)
		&"luna":
			for i in 20:
				var x := fposmod(float(i) * 97.0 - time * 8.0 - cam.x * 0.1, size.x)
				var y := size.y * (0.55 + 0.35 * fmod(float(i) * 0.29, 1.0)) + sin(time + float(i)) * 6.0
				canvas.draw_circle(Vector2(x, y), 1.5, Color(0.85, 0.9, 1.0, 0.4))


## Bandas de niebla que se desplazan despacio, más densas abajo.
static func _fog(canvas: Control, size: Vector2, time: float, col: Color, strength: float) -> void:
	for i in 4:
		var y := size.y * (0.52 + 0.08 * float(i))
		var h := size.y * 0.16
		var off := sin(time * 0.15 + float(i) * 1.7) * size.x * 0.08
		var a := strength * (0.5 + 0.12 * float(i))
		var x0 := -size.x * 0.2 + off
		var x1 := size.x * 1.2 + off
		var clear := Color(col.r, col.g, col.b, 0.0)
		var dense := Color(col.r, col.g, col.b, a)
		canvas.draw_polygon(PackedVector2Array([Vector2(x0, y), Vector2(x1, y), Vector2(x1, y + h * 0.5), Vector2(x0, y + h * 0.5)]), PackedColorArray([clear, clear, dense, dense]))
		canvas.draw_polygon(PackedVector2Array([Vector2(x0, y + h * 0.5), Vector2(x1, y + h * 0.5), Vector2(x1, y + h), Vector2(x0, y + h)]), PackedColorArray([dense, dense, clear, clear]))


static var _cloud_tex: ImageTexture = null


## Nube pre-generada (racimo de círculos suaves con la base algo más gris).
static func _cloud_texture() -> ImageTexture:
	if _cloud_tex == null:
		var w := 220
		var h := 110
		var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
		var blobs := [[56.0, 68.0, 34.0], [100.0, 54.0, 44.0], [150.0, 66.0, 34.0], [184.0, 76.0, 22.0], [30.0, 80.0, 20.0]]
		for y in h:
			for x in w:
				var cov := 0.0
				for b in blobs:
					cov = maxf(cov, clampf((b[2] - Vector2(x, y).distance_to(Vector2(b[0], b[1]))) / 4.0, 0.0, 1.0))
				var shade := clampf(float(y - 40) / 60.0, 0.0, 1.0)
				img.set_pixel(x, y, Color(1.0 - 0.18 * shade, 1.0 - 0.14 * shade, 1.0 - 0.06 * shade, cov * 0.88))
		_cloud_tex = ImageTexture.create_from_image(img)
	return _cloud_tex


## Nubes que derivan despacio (6 dibujos con textura).
static func _clouds(canvas: Control, size: Vector2, cam: Vector2, time: float) -> void:
	var tex := _cloud_texture()
	for i in 6:
		var spread := size.x * 1.6
		var cx := fposmod(i * 410.0 - cam.x * 0.02 + time * (6.0 + i * 1.5), spread) - 160.0
		var cy := size.y * (0.04 + 0.09 * fmod(i * 0.61, 1.0)) - cam.y * 0.01
		var s := 0.8 + 0.6 * fmod(i * 0.37, 1.0)
		canvas.draw_texture_rect(tex, Rect2(cx, cy, 220.0 * s, 110.0 * s), false)
