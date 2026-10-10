class_name BikeDebris
extends RigidBody2D
## Pieza suelta de la moto (guardabarros, placa, escape...): rebota por el suelo y se
## desvanece pasados unos segundos. Es solo decoración física (no afecta a la moto).

const LIFETIME := 7.0
const FADE_TIME := 1.6
const MAX_ALIVE := 14

static var _alive: int = 0

var kind: StringName = &""
var data: VehicleData
var _age: float = 0.0


static func spawn(parent: Node, p_kind: StringName, p_data: VehicleData, xf: Transform2D, velocity: Vector2, spin: float) -> void:
	if _alive >= MAX_ALIVE:
		return
	var d := BikeDebris.new()
	d.kind = p_kind
	d.data = p_data
	d.z_index = 9
	parent.add_child(d)
	d.global_transform = xf
	d.linear_velocity = velocity
	d.angular_velocity = spin


func _ready() -> void:
	_alive += 1
	mass = 0.7
	collision_layer = PhysLayers.RAGDOLL
	collision_mask = PhysLayers.TERRAIN
	continuous_cd = RigidBody2D.CCD_MODE_CAST_RAY
	angular_damp = 0.6
	var mat := PhysicsMaterial.new()
	mat.friction = 0.8
	mat.bounce = 0.35
	physics_material_override = mat
	var shape := CircleShape2D.new()
	shape.radius = 8.0 if kind != &"exhaust" else 10.0
	var cs := CollisionShape2D.new()
	cs.shape = shape
	add_child(cs)


func _exit_tree() -> void:
	_alive = maxi(0, _alive - 1)


func _process(delta: float) -> void:
	_age += delta
	if _age >= LIFETIME:
		queue_free()
		return
	modulate.a = clampf((LIFETIME - _age) / FADE_TIME, 0.0, 1.0)
	queue_redraw()


func _draw() -> void:
	BikeArt.draw_debris(self, kind, data)
