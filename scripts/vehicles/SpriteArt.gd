class_name SpriteArt
extends RefCounted
## Arte ilustrado de la moto y el piloto (piezas generadas con IA). Se activa con `-- --sprites`.

const DIR := "res://assets/art/moto/"
const REAR := Vector2(75.0, 274.0)      ## Eje trasero en la textura del cuerpo.
const FRONT := Vector2(480.0, 274.0)    ## Eje delantero.
const EXHAUST := Vector2(64.0, 124.0)   ## Boca del escape.
const SWING_PIVOT := Vector2(220.0, 250.0)  ## Pivote de la tijera trasera.
const FORK_AXIS := Vector2(0.478, 0.879)    ## Dirección en la que suben y bajan las barras de la horquilla.
const SWING_MAX := 0.6                     ## rad que puede girar la tijera.
const FORK_TRAVEL := 70.0                   ## px que pueden entrar las barras.
const BODY_FOLLOW := 0.3                    ## s que tarda el cuerpo en acomodarse a la altura de las ruedas: más alto = más suave.
const VIS_TRAVEL := 12.0                    ## px (del chasis) de recorrido que se ve entre cuerpo y rueda.
const HIP := Vector2(152.0, 74.0)       ## Cadera del piloto sobre el asiento.
const WHEEL_C := Vector2(250.0, 250.0)
const WHEEL_D := 490.0
const BRAKE_HUB := Vector2(206.0, 190.0)  ## Centro del buje en la textura del freno.
const BRAKE_SCALE := 0.78                 ## Tamaño del disco respecto a la rueda.
const GRIP := Vector2(334.0, 20.0)        ## Puño del manubrio en la textura del cuerpo.
const TORSO_HAND := Vector2(440.0, 260.0) ## Guante en la textura del torso.
const TORSO_NECK := Vector2(205.0, 135.0) ## Base del cuello en la textura del torso (donde se une al hombro).
const KNEE_CUT := Vector2(244.0, 174.0)   ## Corte entre muslo y pantorrilla en la textura de las piernas.
const BOOT := Vector2(200.0, 380.0)       ## Centro de la bota en la textura de las piernas.
const HAND_REACH := 30.0                  ## Cuánto puede desplazarse el torso para que la mano llegue al puño.
const LEAN_TORSO := 0.45                  ## rad que se inclina el torso con la inclinación al máximo.
const LEAN_HIP := 16.0                    ## px que se mueve la cadera hacia atrás o adelante.
const LEGS_HIP := Vector2(45.0, 45.0)
const LEGS_SCALE := Vector2(0.52, 0.52)
const TORSO_HIP := Vector2(60.0, 380.0)
const TORSO_SCALE := Vector2(0.50, 0.50)

const TORSO_SPRING := 90.0
const TORSO_DAMP := 11.0
const BOB_SPRING := 140.0
const BOB_DAMP := 12.0
const GEAR_SPEED := 170.0     ## px/s por marcha: al cruzar cada umbral el piloto mete el cambio.
const SHIFT_TIME := 0.55

static var enabled: bool = not OS.get_cmdline_user_args().has("--classic")
## true mientras se dibuja la moto de un menú (reposo): rebote, humo del escape y cambios de pie por reloj.
static var in_menu: bool = false
static var _cache: Dictionary = {}
static var _motion: Dictionary = {}


## Moto que se está dibujando: cada una tiene sus piezas recoloreadas en assets/art/moto/<id>/.
static var current_id: StringName = &"rookie"


static func tex(name: String) -> Texture2D:
	var key := String(current_id) + "/" + name
	if not _cache.has(key):
		var own := DIR + String(current_id) + "/" + name + ".png"
		_cache[key] = load(own if current_id != &"rookie" and ResourceLoader.exists(own) else DIR + name + ".png")
	return _cache[key]


## Transform que lleva coordenadas de la textura del cuerpo (ya restado el punto medio) al mundo.
## La escala sale del largo real de la moto, no de la distancia viva entre ruedas: así no pulsa con la suspensión.
static func body_transform(cx: Transform2D, rear_pos: Vector2, front_pos: Vector2, wheelbase: float) -> Transform2D:
	var inv := cx.affine_inverse()
	var r := inv * rear_pos
	var f := inv * front_pos
	var s := wheelbase / (FRONT - REAR).length()
	# El cuerpo gira con la línea real de los ejes: la tijera y la horquilla siempre llegan a las ruedas.
	var level := (f - r).angle() - (FRONT - REAR).angle()
	return cx * Transform2D(level, Vector2(s, s), 0.0, (r + f) * 0.5)


## Boca del escape en el mundo (para soltar el humo ahí).
static func exhaust_world(cx: Transform2D, rear_pos: Vector2, front_pos: Vector2, wheelbase: float) -> Vector2:
	return body_transform(cx, rear_pos, front_pos, wheelbase) * (EXHAUST - (REAR + FRONT) * 0.5)


## Estado con inercia del piloto y la suspensión: torso, rebote, cambio de marcha y altura media del chasis.
static func _state(ci: CanvasItem, cx: Transform2D, target: float, rear_l: Vector2, front_l: Vector2, now: float) -> Dictionary:
	var id := ci.get_instance_id()
	var st: Dictionary = _motion.get(id, {})
	# Un salto de posición grande es un teletransporte (reaparición): se reinicia el movimiento del piloto.
	var jumped := not st.is_empty() and (cx.origin - Vector2(st.pos)).length() > 140.0
	if st.is_empty() or jumped or now - float(st.t) > 0.25:
		st = {"t": now, "pos": cx.origin, "vel": Vector2.ZERO, "ang": target, "w": 0.0, "bob": 0.0, "bv": 0.0,
			"rb": rear_l, "fb": front_l, "gear": 0, "shift": 0.0, "next": now + 1.5}
	var dt := minf(now - float(st.t), 0.05)
	if dt > 0.0005:
		var vel: Vector2 = (cx.origin - Vector2(st.pos)) / dt
		var acc: Vector2 = (vel - Vector2(st.vel)) / dt
		var forward := Vector2.RIGHT.rotated(cx.get_rotation())
		var lag := clampf(-acc.dot(forward) * 0.00012, -0.3, 0.3)
		var goal := target + lag - cx.get_rotation() * 0.4
		var ang := float(st.ang)
		var w: float = float(st.w) + ((goal - ang) * TORSO_SPRING - float(st.w) * TORSO_DAMP) * dt
		st.w = w
		st.ang = clampf(ang + w * dt, -0.5, 0.5)
		var bob := float(st.bob)
		var bv: float = float(st.bv) + ((-bob) * BOB_SPRING - float(st.bv) * BOB_DAMP - acc.y * 0.06) * dt
		st.bv = bv
		st.bob = clampf(bob + bv * dt, -16.0, 16.0)
		var k := minf(dt / BODY_FOLLOW, 1.0)
		var nrb := Vector2(st.rb).lerp(rear_l, k)
		var nfb := Vector2(st.fb).lerp(front_l, k)
		# El cuerpo nunca se queda más lejos de la rueda que el recorrido visible: así la rueda jamás se ve hundida.
		nrb.y = clampf(nrb.y, rear_l.y - VIS_TRAVEL, rear_l.y + VIS_TRAVEL)
		nfb.y = clampf(nfb.y, front_l.y - VIS_TRAVEL, front_l.y + VIS_TRAVEL)
		st.rb = nrb
		st.fb = nfb
		var shift := maxf(float(st.shift) - dt / SHIFT_TIME, 0.0)
		var gear := int(vel.length() / GEAR_SPEED)
		if gear != int(st.gear):
			st.gear = gear
			shift = 1.0
		elif (in_menu or vel.length() < 30.0) and now >= float(st.next):
			shift = 1.0
			st.next = now + 3.0 + fmod(now * 7.0, 2.0)
		st.shift = shift
		st.vel = vel
		st.pos = cx.origin
		st.t = now
	_motion[id] = st
	return st


static func draw(ci: CanvasItem, data: VehicleData, cx: Transform2D, rear_pos: Vector2, rear_rot: float,
		front_pos: Vector2, front_rot: float, radius: float, lean: float, shadow_y: float,
		shadow_angle: float, crouch: float, with_rider: bool) -> void:
	if absf(cx.determinant()) < 0.0001:
		return
	current_id = data.id
	if ci.texture_filter != CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS:
		ci.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if is_finite(shadow_y):
		BikeArt._shadow(ci, cx, rear_pos, front_pos, radius, shadow_y, shadow_angle)
	var now := Time.get_ticks_msec() / 1000.0
	var inv := cx.affine_inverse()
	var mid := (REAR + FRONT) * 0.5
	var rl := inv * rear_pos
	var fl := inv * front_pos
	var st := _state(ci, cx, lean * LEAN_TORSO, rl, fl, now)
	# El chasis se apoya en la posición media de las ruedas (lenta); la diferencia con la posición viva es el recorrido de la suspensión.
	var rb: Vector2 = st.rb
	var fb: Vector2 = st.fb
	var s := data.wheelbase / (FRONT - REAR).length()
	var body := cx * Transform2D((fb - rb).angle() - (FRONT - REAR).angle(), Vector2(s, s), 0.0, (rb + fb) * 0.5)
	var bounce := Vector2.ZERO
	if in_menu:
		bounce = Vector2(0.0, sin(now * 3.1) * 1.6 * s)
	var rumble := Vector2(sin(now * 47.0), cos(now * 53.0)) * (0.4 if in_menu else 0.0)
	body = body.translated(bounce + rumble * s)
	# Tijera: gira sobre su pivote hasta llegar a la rueda trasera. Barras: suben y bajan por el eje de la horquilla.
	var to_tex := body.affine_inverse()
	var r_t := to_tex * rear_pos + mid
	var f_t := to_tex * front_pos + mid
	var swing := clampf(wrapf((r_t - SWING_PIVOT).angle() - (REAR - SWING_PIVOT).angle(), -PI, PI), -SWING_MAX, SWING_MAX)
	var slide := clampf((f_t - FRONT).dot(FORK_AXIS), -FORK_TRAVEL, FORK_TRAVEL)
	# La tijera y la horquilla siguen siempre a la rueda real; la suavidad la da el cuerpo, que se mueve despacio.
	var rear_world := body * (SWING_PIVOT + (REAR - SWING_PIVOT).rotated(swing) - mid)
	var front_world := body * (FRONT + FORK_AXIS * slide - mid)
	var travel := ((rl.y + fl.y) - (rb.y + fb.y)) * 0.5
	var breath := sin(now * 2.3)
	var drop := crouch * 10.0 + float(st.bob) + breath * 0.9 + clampf(travel, -radius * 0.45, radius * 0.45) / maxf(s, 0.01) * 0.6
	var torso_rot := float(st.ang) + breath * 0.014
	var shift := float(st.shift)
	var foot := -0.11 * sin(PI * (1.0 - shift)) if shift > 0.0 else 0.0
	var wheel := tex("rueda")
	var wsc := radius * 2.0 / WHEEL_D

	if with_rider:
		ci.modulate = Color(0.55, 0.55, 0.6, 1.0)
		_piece(ci, body, mid, tex("piernas"), HIP + Vector2(-9.0 + lean * LEAN_HIP * 0.5, -4.0 + drop * 0.35), LEGS_HIP, LEGS_SCALE, foot * 0.6)
		ci.modulate = Color.WHITE
	var brake_rot := body.get_rotation()
	_wheel(ci, wheel, rear_world, rear_rot, wsc)
	_brake(ci, rear_world, brake_rot, wsc)
	_wheel(ci, wheel, front_world, front_rot, wsc)
	_brake(ci, front_world, brake_rot, wsc)
	ci.draw_set_transform_matrix(body)
	ci.draw_texture(tex("cuerpo"), -mid)
	_piece(ci, body, mid, tex("tijera"), SWING_PIVOT, SWING_PIVOT, Vector2.ONE, swing)
	ci.draw_set_transform_matrix(body * Transform2D(0.0, Vector2.ONE, 0.0, FORK_AXIS * slide))
	ci.draw_texture(tex("barras"), -mid)
	ci.draw_set_transform_matrix(body)
	if data.light_power > 1.2:
		_headlamp(ci, mid, data.light_power, now)
	if in_menu:
		_exhaust_puffs(ci, body, mid, now)
	if with_rider:
		_piece(ci, body, mid, tex("piernas"), HIP + Vector2(lean * LEAN_HIP * 0.5, drop * 0.35), LEGS_HIP, LEGS_SCALE, foot)
		# Las manos siempre sobre el puño: si el torso se mueve, se corrige la posición dentro de un margen.
		var at := HIP + Vector2(lean * LEAN_HIP, drop)
		var hand := at + ((TORSO_HAND - TORSO_HIP) * TORSO_SCALE).rotated(torso_rot)
		at += (GRIP - hand).limit_length(HAND_REACH)
		_piece(ci, body, mid, tex("torso"), at, TORSO_HIP, TORSO_SCALE, torso_rot)
	ci.draw_set_transform_matrix(Transform2D.IDENTITY)


## Farol de las motos de mapas oscuros: lente brillante en el frente, con halo que respira.
static func _headlamp(ci: CanvasItem, mid: Vector2, power: float, now: float) -> void:
	var p := Vector2(352.0, 46.0) - mid
	var pulse := 0.85 + 0.15 * sin(now * 5.0)
	for i in 4:
		ci.draw_circle(p, (9.0 + 9.0 * float(i)) * (0.6 + 0.4 * power), Color(1.0, 0.92, 0.6, 0.07 + 0.05 * float(3 - i) * pulse))
	ci.draw_circle(p, 6.5, Color(1.0, 0.98, 0.8))
	ci.draw_arc(p, 6.5, 0.0, TAU, 20, Color(0.15, 0.12, 0.1), 2.0)


## Humo del escape en reposo (en carrera lo suelta VehicleEffects, que sí deja estela en el mundo).
static func _exhaust_puffs(ci: CanvasItem, body: Transform2D, mid: Vector2, now: float) -> void:
	var smoke := VehicleEffects.smoke_texture()
	var half := Vector2(smoke.get_size()) * 0.5
	for k in 16:
		var u := fposmod(now * 0.42 + float(k) / 16.0, 1.0)
		var seed := float(k) * 2.399
		var p := EXHAUST + Vector2(-6.0 - 150.0 * u, -3.0 - 48.0 * u * u + sin(now * 1.9 + seed) * 7.0 * u)
		var size := (0.22 + 0.9 * u) * (0.8 + 0.4 * fposmod(seed, 1.0))
		var alpha := 0.55 * pow(1.0 - u, 1.5) * minf(u * 8.0, 1.0)
		ci.draw_set_transform_matrix(body * Transform2D(seed + u * 1.2, Vector2(size * 1.35, size), 0.0, p - mid))
		ci.draw_texture(smoke, -half, Color(0.82, 0.84, 0.9, alpha))


static func _wheel(ci: CanvasItem, t: Texture2D, pos: Vector2, rot: float, sc: float) -> void:
	ci.draw_set_transform_matrix(Transform2D(rot, Vector2(sc, sc), 0.0, pos))
	ci.draw_texture(t, -WHEEL_C)


## Disco, buje y pinza: no giran con la llanta, solo siguen la inclinación de la moto.
static func _brake(ci: CanvasItem, pos: Vector2, rot: float, sc: float) -> void:
	ci.draw_set_transform_matrix(Transform2D(rot, Vector2(sc * BRAKE_SCALE, sc * BRAKE_SCALE), 0.0, pos))
	ci.draw_texture(tex("freno"), -BRAKE_HUB)


## Dibuja una pieza girando alrededor de su punto de anclaje (`pivot` en la textura) puesto en `at` (coordenadas del cuerpo).
static func _piece(ci: CanvasItem, body: Transform2D, mid: Vector2, t: Texture2D, at: Vector2, pivot: Vector2, sc: Vector2, rot: float) -> void:
	ci.draw_set_transform_matrix(body * Transform2D(rot, sc, 0.0, at - mid))
	ci.draw_texture(t, -pivot)


## Dibuja `t` estirada entre dos puntos del mundo, a partir de dos puntos de la textura (muñeco con física).
static func limb(ci: CanvasItem, t: Texture2D, a: Vector2, b: Vector2, a_tex: Vector2, b_tex: Vector2) -> void:
	var wv := b - a
	var tv := b_tex - a_tex
	if wv.length() < 0.5 or tv.length() < 0.5:
		return
	var sc := wv.length() / tv.length()
	ci.draw_set_transform_matrix(Transform2D(wv.angle() - tv.angle(), Vector2(sc, sc), 0.0, a))
	ci.draw_texture(t, -a_tex)
	ci.draw_set_transform_matrix(Transform2D.IDENTITY)
