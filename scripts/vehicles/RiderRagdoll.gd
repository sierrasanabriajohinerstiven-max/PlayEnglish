class_name RiderRagdoll
extends Node2D
## Piloto con física: cuando la moto se cae, el piloto se separa y se convierte en un muñeco
## articulado (torso, cabeza, brazo y pierna) que rueda por el suelo con su inercia.
## Solo colisiona con el terreno. Rodilla, codo y cuello tienen límites para que las
## articulaciones no se doblen hacia donde no deben.

signal impact(position: Vector2, strength: float)   ## Golpe contra el suelo (para sangre y polvo).

const MIN_IMPACT := 220.0     ## Velocidad mínima (px/s) para avisar de un golpe.
const IMPACT_COOLDOWN := 0.18

var data: VehicleData
var condition: BikeCondition   ## Para pintar sangre y barro acumulados sobre el piloto.
var torso: RigidBody2D
var head: RigidBody2D
var arm_u: RigidBody2D
var arm_l: RigidBody2D
var leg_u: RigidBody2D
var leg_l: RigidBody2D

var _bodies: Array[RigidBody2D] = []
var _prev_v: Dictionary = {}     # RigidBody2D → velocidad del tick anterior
var _cooldown: Dictionary = {}   # RigidBody2D → s hasta el próximo aviso
## Límites: padre, hijo, mínimo y máximo del ángulo relativo respecto a la pose inicial.
var _limits: Array[Dictionary] = []


## Crea el muñeco con la pose actual de la moto. `cx` es el transform del chasis.
static func spawn(parent: Node, p_data: VehicleData, cx: Transform2D, lean: float, crouch: float,
		velocity: Vector2, angular_velocity: float, eject: Vector2) -> RiderRagdoll:
	var r := RiderRagdoll.new()
	r.name = "RiderRagdoll"
	r.data = p_data
	r.z_index = 11
	parent.add_child(r)
	r._build(cx, lean, crouch, velocity, angular_velocity, eject)
	return r


func _build(cx: Transform2D, lean: float, crouch: float, velocity: Vector2, angular_velocity: float, eject: Vector2) -> void:
	var pose := BikeArt._pose(cx, lean, crouch)
	var hip: Vector2 = cx * pose.hip
	var knee: Vector2 = cx * pose.knee
	var ankle: Vector2 = cx * pose.ankle
	var shoulder: Vector2 = cx * pose.shoulder
	var elbow: Vector2 = cx * pose.elbow
	var hand: Vector2 = cx * pose.hand
	var head_pos: Vector2 = cx * pose.head
	var center: Vector2 = cx.origin

	torso = _segment(hip, shoulder, 22.0, 5.5, center, velocity, angular_velocity, eject)
	head = _ball(head_pos, 11.0, 1.4, center, velocity, angular_velocity, eject)
	arm_u = _segment(shoulder, elbow, 11.0, 1.2, center, velocity, angular_velocity, eject)
	arm_l = _segment(elbow, hand, 10.0, 1.1, center, velocity, angular_velocity, eject)
	leg_u = _segment(hip, knee, 14.0, 2.6, center, velocity, angular_velocity, eject)
	leg_l = _segment(knee, ankle, 12.0, 2.2, center, velocity, angular_velocity, eject)

	_joint(torso, head, shoulder.lerp(head_pos, 0.75))      # cuello
	_joint(torso, arm_u, shoulder)                          # hombro
	_joint(arm_u, arm_l, elbow)                             # codo
	_joint(torso, leg_u, hip)                               # cadera
	_joint(leg_u, leg_l, knee)                              # rodilla
	_limits = [
		_limit(torso, head, -0.9, 0.9),
		_limit(torso, arm_u, -2.6, 2.6),
		_limit(arm_u, arm_l, -2.4, 0.15),     # el codo se flexiona hacia delante
		_limit(torso, leg_u, -1.9, 1.9),
		_limit(leg_u, leg_l, -0.15, 2.5),     # la rodilla se flexiona hacia atrás
	]


func _segment(a: Vector2, b: Vector2, width: float, mass_kg: float, center: Vector2, v: Vector2, w: float, eject: Vector2) -> RigidBody2D:
	var body := _new_body((a + b) * 0.5, (b - a).angle() - PI * 0.5, mass_kg, center, v, w, eject)
	var seg_len := a.distance_to(b)
	var shape := CapsuleShape2D.new()
	shape.radius = width * 0.4
	shape.height = maxf(seg_len + width * 0.8, width)
	var cs := CollisionShape2D.new()
	cs.shape = shape
	body.add_child(cs)
	body.set_meta(&"len", seg_len)
	body.inertia = mass_kg * (seg_len * seg_len / 12.0 + width * width / 16.0) + 1.0
	return body


func _ball(p: Vector2, radius: float, mass_kg: float, center: Vector2, v: Vector2, w: float, eject: Vector2) -> RigidBody2D:
	var body := _new_body(p, 0.0, mass_kg, center, v, w, eject)
	var shape := CircleShape2D.new()
	shape.radius = radius
	var cs := CollisionShape2D.new()
	cs.shape = shape
	body.add_child(cs)
	body.inertia = mass_kg * radius * radius * 0.5 + 1.0
	return body


func _new_body(pos: Vector2, rot: float, mass_kg: float, center: Vector2, v: Vector2, w: float, eject: Vector2) -> RigidBody2D:
	var body := RigidBody2D.new()
	body.mass = mass_kg
	body.collision_layer = PhysLayers.RAGDOLL
	body.collision_mask = PhysLayers.TERRAIN
	body.continuous_cd = RigidBody2D.CCD_MODE_CAST_RAY
	body.linear_damp = 0.04
	body.angular_damp = 2.4
	body.contact_monitor = true
	body.max_contacts_reported = 3
	var mat := PhysicsMaterial.new()
	mat.friction = 0.9
	mat.bounce = 0.12
	body.physics_material_override = mat
	add_child(body)
	body.global_position = pos
	body.global_rotation = rot
	# Velocidad de ese punto del chasis (traslación + giro) más el empujón de salida.
	var r := pos - center
	body.linear_velocity = v + Vector2(-r.y, r.x) * clampf(w, -5.0, 5.0) + eject
	body.angular_velocity = clampf(w, -5.0, 5.0) + randf_range(-1.2, 1.2)
	body.body_entered.connect(_on_body_entered.bind(body))
	_bodies.append(body)
	return body


func _joint(a: RigidBody2D, b: RigidBody2D, anchor: Vector2) -> void:
	var j := PinJoint2D.new()
	add_child(j)
	j.global_position = anchor
	j.node_a = j.get_path_to(a)
	j.node_b = j.get_path_to(b)
	j.softness = 0.0
	j.disable_collision = true


func _limit(parent: RigidBody2D, child: RigidBody2D, lo: float, hi: float) -> Dictionary:
	return {"p": parent, "c": child, "lo": lo, "hi": hi, "r0": wrapf(child.rotation - parent.rotation, -PI, PI)}


func _physics_process(delta: float) -> void:
	for lim: Dictionary in _limits:
		var p: RigidBody2D = lim.p
		var c: RigidBody2D = lim.c
		var rel := wrapf(c.rotation - p.rotation - float(lim.r0), -PI, PI)
		var over := 0.0
		if rel < float(lim.lo):
			over = float(lim.lo) - rel
		elif rel > float(lim.hi):
			over = float(lim.hi) - rel
		if over != 0.0:
			# Muelle-amortiguador que devuelve la articulación a su rango (par igual y opuesto).
			var scale := minf(c.inertia, 400.0) / 400.0
			var t := clampf(over * 90000.0 - (c.angular_velocity - p.angular_velocity) * 2600.0, -400000.0, 400000.0) * scale
			c.apply_torque(t)
			p.apply_torque(-t * 0.5)
	for b in _bodies:
		_prev_v[b] = b.linear_velocity
		if _cooldown.has(b):
			_cooldown[b] = float(_cooldown[b]) - delta


func _on_body_entered(_other: Node, body: RigidBody2D) -> void:
	var speed: float = (_prev_v.get(body, Vector2.ZERO) as Vector2).length()
	if speed < MIN_IMPACT or float(_cooldown.get(body, 0.0)) > 0.0:
		return
	_cooldown[body] = IMPACT_COOLDOWN
	impact.emit(body.global_position, speed)


## Posición del torso (los efectos la usan como "dónde está el piloto").
func center() -> Vector2:
	return torso.global_position if torso != null else global_position


func _segment_ends(body: RigidBody2D) -> Array[Vector2]:
	var half := float(body.get_meta(&"len", 0.0)) * 0.5
	var xf := body.global_transform
	return [xf * Vector2(0.0, -half), xf * Vector2(0.0, half)]


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if torso == null or data == null:
		return
	if SpriteArt.enabled:
		_draw_sprites()
		return
	var id := Transform2D.IDENTITY
	var t := _segment_ends(torso)
	var au := _segment_ends(arm_u)
	var al := _segment_ends(arm_l)
	var lu := _segment_ends(leg_u)
	var ll := _segment_ends(leg_l)
	# Extremidades lejanas (copia desplazada y más oscura), luego pierna, torso, brazo y casco.
	var off := Vector2(-3.0, 1.5)
	BikeArt._leg(self, id, lu[0] + off, lu[1] + off, ll[1] + off, data.color_secondary.darkened(0.38), data.color_primary, true)
	BikeArt._arm(self, id, au[0] + Vector2(3, 1), au[1] + Vector2(3, 1), al[1] + Vector2(2, 0), data.color_rider.darkened(0.32), data.color_primary, true)
	BikeArt._leg(self, id, lu[0], lu[1], ll[1], data.color_secondary, data.color_primary, false)
	BikeArt._torso(self, id, t[0], t[1], data.color_rider, data.color_primary)
	BikeArt._arm(self, id, au[0], au[1], al[1], data.color_rider.lightened(0.1), data.color_primary, false)
	BikeArt._helmet(self, Transform2D(head.global_rotation, head.global_position), Vector2.ZERO, data)
	_draw_stains(t, au, al, lu, ll)


## El mismo piloto de la moto, partido en torso con casco, muslo y pantorrilla.
func _draw_sprites() -> void:
	if texture_filter != CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS:
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	SpriteArt.current_id = data.id
	var t := _segment_ends(torso)
	var lu := _segment_ends(leg_u)
	var ll := _segment_ends(leg_l)
	SpriteArt.limb(self, SpriteArt.tex("piernas_muslo"), lu[0], lu[1], SpriteArt.LEGS_HIP, SpriteArt.KNEE_CUT)
	SpriteArt.limb(self, SpriteArt.tex("piernas_pantorrilla"), ll[0], ll[1], SpriteArt.KNEE_CUT, SpriteArt.BOOT)
	SpriteArt.limb(self, SpriteArt.tex("torso"), t[0], t[1], SpriteArt.TORSO_HIP, SpriteArt.TORSO_NECK)
	_draw_stains(t, _segment_ends(arm_u), _segment_ends(arm_l), lu, ll)


## Sangre y barro acumulados, repartidos sobre las piezas del muñeco.
func _draw_stains(t: Array[Vector2], au: Array[Vector2], al: Array[Vector2], lu: Array[Vector2], ll: Array[Vector2]) -> void:
	if condition == null:
		return
	var id := Transform2D.IDENTITY
	if condition.dirt > 0.02:
		var spots: Array[Vector2] = [ll[0].lerp(ll[1], 0.5), ll[1], lu[0].lerp(lu[1], 0.6), t[0].lerp(t[1], 0.25), au[1], ll[0].lerp(ll[1], 0.2)]
		var n := mini(spots.size(), int(ceil(condition.dirt * spots.size())))
		for i in n:
			BikeArt._splat(self, id, &"mud", i, spots[i], 9.0 + float(i % 3) * 3.0, 0.85)
	if condition.blood > 0.02:
		var spots: Array[Vector2] = [t[1].lerp(t[0], 0.3), t[0].lerp(t[1], 0.5), al[0].lerp(al[1], 0.5), lu[0].lerp(lu[1], 0.5), head.global_position + Vector2(5, 3), au[0].lerp(au[1], 0.6), ll[0].lerp(ll[1], 0.4)]
		var n := mini(spots.size(), int(ceil(condition.blood * spots.size())))
		for i in n:
			BikeArt._splat(self, id, &"blood", i, spots[i], 10.0 + float(i % 3) * 3.0, 0.92)
