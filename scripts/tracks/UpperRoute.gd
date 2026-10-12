class_name UpperRoute
extends StaticBody2D
## Camino elevado tipo reja: se aterriza encima desde un salto y se atraviesa desde abajo.
## Es un segundo camino con monedas y nitro para quien se anime a la acrobacia.

const THICKNESS := 16.0
const POST_GAP := 220.0
const EXIT_RUN := 520.0       ## Largo horizontal de la rampa de salida.

var rope: bool = false   ## Puente de cuerdas y tablones (sin postes hasta el suelo).
var x0: float = 0.0
var x1: float = 0.0
var top_y: float = 0.0

var _ground: PackedVector2Array = PackedVector2Array()
var _exit_drop: float = 0.0


## `y`: altura de la superficie. `ground`: perfil del suelo, para dibujar los postes de apoyo.
func build(p_x0: float, p_x1: float, y: float, ground: PackedVector2Array, with_visual: bool) -> void:
	x0 = p_x0
	x1 = p_x1
	top_y = y
	_ground = ground
	collision_layer = PhysLayers.TERRAIN
	collision_mask = 0
	set_meta(&"terrain_id", &"rock")
	var mat := PhysicsMaterial.new()
	mat.friction = 1.0
	physics_material_override = mat
	position = Vector2((x0 + x1) * 0.5, y + THICKNESS * 0.5)
	var rect := RectangleShape2D.new()
	rect.size = Vector2(x1 - x0, THICKNESS)
	var cs := CollisionShape2D.new()
	cs.shape = rect
	cs.one_way_collision = true
	cs.one_way_collision_margin = 8.0
	add_child(cs)
	_add_exit_ramp()
	z_index = 2
	if not with_visual:
		set_process(false)


## Rampa de bajada al final de la reja, hasta el suelo: así el atajo vuelve a la pista sin caer en seco.
func _add_exit_ramp() -> void:
	var end_ground := TrackProfile.height_at(_ground, x1 + EXIT_RUN)
	_exit_drop = end_ground - top_y
	if _exit_drop < 40.0:
		return
	var ramp := RectangleShape2D.new()
	var length := Vector2(EXIT_RUN, _exit_drop).length()
	ramp.size = Vector2(length, THICKNESS)
	var cs := CollisionShape2D.new()
	cs.shape = ramp
	cs.one_way_collision = true
	cs.one_way_collision_margin = 8.0
	cs.position = Vector2((x1 - position.x) + EXIT_RUN * 0.5, -THICKNESS * 0.5 + _exit_drop * 0.5 + THICKNESS * 0.5)
	cs.rotation = atan2(_exit_drop, EXIT_RUN)
	add_child(cs)


func _draw_rope() -> void:
	var half := (x1 - x0) * 0.5
	var top := -THICKNESS * 0.5
	var edge := Color(0.1, 0.06, 0.03)
	var wood := Color(0.58, 0.4, 0.22)
	var rope_col := Color(0.72, 0.6, 0.38)
	var stone := Color(0.46, 0.44, 0.4)
	var tower_h := 170.0
	var sag := 118.0
	# Torres de madera sobre bloques de piedra, clavadas al terreno en cada orilla.
	for side: float in [-1.0, 1.0]:
		var tx: float = (half + 26.0) * side
		var gy := TrackProfile.height_at(_ground, position.x + tx) - position.y + 30.0
		for off in [-12.0, 12.0]:
			draw_line(Vector2(tx + off, gy), Vector2(tx + off, top - tower_h), edge, 11.0)
			draw_line(Vector2(tx + off, gy), Vector2(tx + off, top - tower_h), wood.darkened(0.1), 7.0)
		draw_line(Vector2(tx - 12.0, top - tower_h + 26.0), Vector2(tx + 12.0, top - 30.0), edge, 6.0)
		draw_line(Vector2(tx + 12.0, top - tower_h + 26.0), Vector2(tx - 12.0, top - 30.0), edge, 6.0)
		draw_rect(Rect2(tx - 22.0, top - tower_h - 6.0, 44.0, 12.0), wood.darkened(0.2))
		draw_rect(Rect2(tx - 22.0, top - tower_h - 6.0, 44.0, 12.0), edge, false, 2.0)
		draw_rect(Rect2(tx - 28.0, gy - 14.0, 56.0, 30.0), stone)
		draw_rect(Rect2(tx - 28.0, gy - 14.0, 56.0, 30.0), edge, false, 2.5)
		draw_line(Vector2(tx - 28.0, gy + 1.0), Vector2(tx + 28.0, gy + 1.0), edge, 1.5)
		# Tirante hacia atras, anclado en la roca.
		var ax := tx + 150.0 * side
		var ay := TrackProfile.height_at(_ground, position.x + ax) - position.y + 4.0
		draw_line(Vector2(tx, top - tower_h), Vector2(ax, ay), rope_col.darkened(0.25), 2.5)
		draw_circle(Vector2(ax, ay), 5.0, edge)
	# Cable principal: de torre a torre, baja hasta casi la cubierta en el centro.
	var cable := PackedVector2Array()
	var steps := 36
	for k in steps + 1:
		var u := float(k) / float(steps)
		var cx := lerpf(-half - 26.0, half + 26.0, u)
		var cy := (top - tower_h) + sag * 4.0 * u * (1.0 - u) * 1.0
		cable.append(Vector2(cx, cy))
	draw_polyline(cable, edge, 6.0)
	draw_polyline(cable, rope_col, 3.0)
	# Cuerdas verticales de la cubierta al cable.
	var hx := -half + 30.0
	while hx < half - 10.0:
		var u := (hx + half + 26.0) / (half * 2.0 + 52.0)
		var cy := (top - tower_h) + sag * 4.0 * u * (1.0 - u)
		draw_line(Vector2(hx, top), Vector2(hx, cy), rope_col.darkened(0.15), 1.8)
		hx += 54.0
	# Tablones con separacion y tono distinto.
	var px := -half
	var n := 0
	while px < half:
		var w := minf(24.0, half - px)
		draw_rect(Rect2(px, top, w - 3.0, THICKNESS), wood.lightened(0.06 * float(n % 3)))
		draw_rect(Rect2(px, top, w - 3.0, THICKNESS), edge, false, 2.0)
		px += 24.0
		n += 1
	# Baranda baja y cuerdas que cuelgan bajo el puente.
	draw_line(Vector2(-half, top - 34.0), Vector2(half, top - 34.0), rope_col.darkened(0.2), 2.0)
	var bx := -half + 60.0
	while bx < half:
		draw_line(Vector2(bx, top + THICKNESS), Vector2(bx + 6.0, top + THICKNESS + 34.0), rope_col.darkened(0.3), 2.0)
		bx += 90.0


func _draw() -> void:
	if rope:
		_draw_rope()
		return
	var half := (x1 - x0) * 0.5
	var top := -THICKNESS * 0.5
	var steel := Color(0.28, 0.3, 0.36)
	var edge := Color(0.07, 0.08, 0.12)
	# Postes y cruces hasta el suelo.
	var x := x0 + POST_GAP * 0.5
	while x < x1:
		var gy := TrackProfile.height_at(_ground, x)
		var lx := x - position.x
		var ly := gy - position.y
		draw_line(Vector2(lx, top + THICKNESS), Vector2(lx, ly), edge, 9.0)
		draw_line(Vector2(lx, top + THICKNESS), Vector2(lx, ly), steel, 5.0)
		if x + POST_GAP < x1:
			var gy2 := TrackProfile.height_at(_ground, x + POST_GAP)
			draw_line(Vector2(lx, top + THICKNESS + 6.0), Vector2(lx + POST_GAP, gy2 - position.y), Color(0.2, 0.22, 0.27), 3.0)
		x += POST_GAP
	# Pilares de hormigon en cada extremo, hundidos en el terreno.
	for side: float in [-1.0, 1.0]:
		var ex: float = (half - 14.0) * side
		var egy := TrackProfile.height_at(_ground, position.x + ex) - position.y + 24.0
		draw_rect(Rect2(ex - 16.0, top + THICKNESS, 32.0, egy - top - THICKNESS), Color(0.4, 0.41, 0.45))
		draw_rect(Rect2(ex - 16.0, top + THICKNESS, 32.0, egy - top - THICKNESS), edge, false, 2.5)
		draw_rect(Rect2(ex - 26.0, egy - 10.0, 52.0, 22.0), Color(0.34, 0.35, 0.38))
		draw_rect(Rect2(ex - 26.0, egy - 10.0, 52.0, 22.0), edge, false, 2.5)
	# Cubierta: franja oscura con rayas de aviso y rejilla.
	draw_rect(Rect2(-half, top, half * 2.0, THICKNESS), edge)
	draw_rect(Rect2(-half + 2.0, top + 2.0, half * 2.0 - 4.0, THICKNESS - 4.0), steel)
	var sx := -half + 2.0
	var flip := false
	while sx < half - 2.0:
		var w := minf(22.0, half - 2.0 - sx)
		draw_rect(Rect2(sx, top + 2.0, w, 5.0), Color(1.0, 0.78, 0.15) if flip else Color(0.12, 0.12, 0.15))
		flip = not flip
		sx += 22.0
	var gx := -half + 8.0
	while gx < half:
		draw_line(Vector2(gx, top + 8.0), Vector2(gx, top + THICKNESS - 2.0), Color(0.12, 0.13, 0.17), 2.0)
		gx += 14.0
	draw_line(Vector2(-half, top), Vector2(half, top), Color(0.75, 0.78, 0.85), 2.0)
	# Rampas de entrada y salida.
	draw_colored_polygon(PackedVector2Array([Vector2(-half, top), Vector2(-half - 36.0, top + THICKNESS), Vector2(-half, top + THICKNESS)]), edge)
	draw_colored_polygon(PackedVector2Array([Vector2(half, top), Vector2(half + 36.0, top + THICKNESS), Vector2(half, top + THICKNESS)]), edge)
	if _exit_drop >= 40.0:
		var a := Vector2(half, top)
		var b := Vector2(half + EXIT_RUN, top + _exit_drop)
		draw_line(a, b, edge, 18.0)
		draw_line(a, b, steel, 11.0)
		draw_line(a, b, Color(1.0, 0.78, 0.15), 3.0)
