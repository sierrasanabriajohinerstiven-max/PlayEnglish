class_name FXTextures
extends RefCounted
## Texturas orgánicas generadas por código (sin assets): salpicaduras de barro y sangre,
## terrones y rocas redondeadas. Se crean una sola vez con bordes suaves (antialias por
## distancia), así se dibujan en lote y nunca tienen esquinas cuadradas.

static var _cache: Dictionary = {}


## Mancha irregular con gotas satélite. kind: &"mud" o &"blood". variant: 0..3.
static func splat(kind: StringName, variant: int) -> ImageTexture:
	var key := "%s_splat_%d" % [kind, variant % 4]
	if _cache.has(key):
		return _cache[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key)
	var n := 56
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var base: Color = Color(0.3, 0.19, 0.1) if kind == &"mud" else Color(0.62, 0.04, 0.07)
	var p1 := rng.randf() * TAU
	var p2 := rng.randf() * TAU
	var p3 := rng.randf() * TAU
	var drops: Array[Vector3] = []
	for i in 4:
		var a := rng.randf() * TAU
		drops.append(Vector3(0.5 + cos(a) * rng.randf_range(0.34, 0.42), 0.5 + sin(a) * rng.randf_range(0.34, 0.42), rng.randf_range(0.025, 0.045)))
	for y in n:
		for x in n:
			var u := Vector2((x + 0.5) / n - 0.5, (y + 0.5) / n - 0.5)
			var d := u.length()
			var ang := u.angle()
			var r := 0.25 + 0.035 * sin(3.0 * ang + p1) + 0.025 * sin(5.0 * ang + p2) + 0.012 * sin(8.0 * ang + p3)
			var cov := smoothstep(r + 0.025, r - 0.025, d)
			for dr in drops:
				cov = maxf(cov, smoothstep(dr.z + 0.02, dr.z - 0.01, Vector2(x + 0.5, y + 0.5).distance_to(Vector2(dr.x, dr.y) * n) / n))
			var shade := clampf(d / maxf(r, 0.01), 0.0, 1.0)
			var c := base.lightened(0.18 * (1.0 - shade)).darkened(0.25 * shade)
			# Brillo húmedo arriba a la izquierda.
			var hl := smoothstep(0.07, 0.0, (u - Vector2(-0.07, -0.07)).length())
			c = c.lerp(Color(1, 1, 1), hl * (0.35 if kind == &"blood" else 0.18))
			img.set_pixel(x, y, Color(c.r, c.g, c.b, cov * 0.92))
	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


## Roca redondeada con luz desde arriba a la derecha. variant: 0..5. tint: color base.
static func rock(variant: int, tint: Color = Color(0.5, 0.46, 0.44)) -> ImageTexture:
	var key := "rock_%d_%s" % [variant % 6, tint.to_html(false)]
	if _cache.has(key):
		return _cache[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key)
	var w := 72
	var h := 56
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var squash := rng.randf_range(0.62, 0.9)
	var ph: Array[float] = []
	for i in 4:
		ph.append(rng.randf() * TAU)
	var light := Vector2(0.55, -0.83)
	for y in h:
		for x in w:
			var u := Vector2((x + 0.5) / w - 0.5, ((y + 0.5) / h - 0.62) / squash)
			var d := u.length() * 2.0   # 1.0 = borde nominal
			var ang := u.angle()
			var r := 0.86 + 0.07 * sin(2.0 * ang + ph[0]) + 0.05 * sin(3.0 * ang + ph[1]) + 0.03 * sin(6.0 * ang + ph[2])
			# Base plana: la roca es una cúpula achatada que se apoya en el suelo.
			var below := float(y) / h > 0.88
			var cov := smoothstep(r + 0.04, r - 0.04, d)
			if below:
				cov *= smoothstep(1.0, 0.9, float(y) / h)
			if cov <= 0.0:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
				continue
			var z := sqrt(maxf(0.0, 1.0 - clampf(d / r, 0.0, 1.0) * clampf(d / r, 0.0, 1.0)))
			var nrm := Vector3(u.x * 1.6, u.y * 1.6, z).normalized()
			var lit := clampf(nrm.dot(Vector3(light.x, light.y, 0.7).normalized()), 0.0, 1.0)
			var grain := 0.06 * sin(x * 1.7 + ph[3]) * sin(y * 2.1 + ph[1])
			var c := tint.darkened(0.45).lerp(tint.lightened(0.28), lit) + Color(grain, grain, grain, 0.0)
			# Fisuras suaves.
			var crack := smoothstep(0.03, 0.0, absf(sin((u.x * 5.0 + u.y * 3.0) + ph[2]) * 0.5 + 0.2 - u.y))
			c = c.darkened(0.22 * crack)
			img.set_pixel(x, y, Color(c.r, c.g, c.b, cov))
	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


## Terrón de tierra pequeño y blando (sin aristas).
static func clod(variant: int, tint: Color) -> ImageTexture:
	var key := "clod_%d_%s" % [variant % 4, tint.to_html(false)]
	if _cache.has(key):
		return _cache[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key)
	var n := 24
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var p := rng.randf() * TAU
	for y in n:
		for x in n:
			var u := Vector2((x + 0.5) / n - 0.5, (y + 0.5) / n - 0.5)
			var r := 0.36 + 0.05 * sin(3.0 * u.angle() + p)
			var cov := smoothstep(r + 0.05, r - 0.05, u.length())
			var lit := clampf(0.5 + (u.x * 0.55 - u.y * 0.83) * -1.2, 0.0, 1.0)
			var c := tint.darkened(0.3).lerp(tint.lightened(0.2), lit)
			img.set_pixel(x, y, Color(c.r, c.g, c.b, cov))
	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex
