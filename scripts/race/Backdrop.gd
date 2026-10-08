class_name Backdrop
extends CanvasLayer
## Fondo con degradado de cielo y dos capas de mesetas con parallax.
## Puramente decorativo y generado por código (sin assets externos).
## `paint()` es estático para reutilizarlo en el fondo de los menús.

var camera: Camera2D
var track: TrackData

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
	paint(_canvas, _canvas.size, camera.get_screen_center_position(), track)


static func paint(canvas: Control, size: Vector2, cam: Vector2, t: TrackData, with_sun: bool = true) -> void:
	var mid := t.sky_top.lerp(t.sky_bottom, 0.55)
	var quad_top := PackedVector2Array([Vector2(0, 0), Vector2(size.x, 0), Vector2(size.x, size.y * 0.5), Vector2(0, size.y * 0.5)])
	canvas.draw_polygon(quad_top, PackedColorArray([t.sky_top, t.sky_top, mid, mid]))
	var quad_bot := PackedVector2Array([Vector2(0, size.y * 0.5), Vector2(size.x, size.y * 0.5), Vector2(size.x, size.y), Vector2(0, size.y)])
	canvas.draw_polygon(quad_bot, PackedColorArray([mid, mid, t.sky_bottom, t.sky_bottom]))
	if with_sun:
		var sun := Vector2(size.x * 0.78, size.y * 0.2)
		for i in 5:  # halo de varios anillos suaves
			canvas.draw_circle(sun, size.y * (0.22 - i * 0.03), Color(1.0, 0.9, 0.62, 0.05 + i * 0.015))
		canvas.draw_circle(sun, size.y * 0.062, Color(1.0, 0.95, 0.75, 1.0))
	_clouds(canvas, size, cam, Time.get_ticks_msec() / 1000.0)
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
