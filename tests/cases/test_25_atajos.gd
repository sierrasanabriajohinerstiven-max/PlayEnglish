extends TestCase


func _ball(parent: Node, pos: Vector2) -> RigidBody2D:
	var b := RigidBody2D.new()
	b.collision_layer = PhysLayers.VEHICLES
	b.collision_mask = PhysLayers.TERRAIN
	var cs := CollisionShape2D.new()
	var sh := CircleShape2D.new()
	sh.radius = 12.0
	cs.shape = sh
	b.add_child(cs)
	parent.add_child(b)
	b.global_position = pos
	return b


func run() -> void:
	var td := GameData.track(&"frozen_peaks")
	check(td.shortcuts.size() >= 8, "Frozen Peaks tiene atajos (%d valores)" % td.shortcuts.size())
	var rig := PhysicsRig.create_on_track(self, td, &"rookie")
	var sc = rig.track.shortcuts[0]
	check(sc != null and sc.x1 > sc.x0, "la plataforma tiene largo")
	check(rig.track.bonus_coins.size() >= 3, "el atajo trae monedas (%d)" % rig.track.bonus_coins.size())
	var mid: float = (sc.x0 + sc.x1) * 0.5
	var above := _ball(rig, Vector2(mid, sc.top_y - 120.0))
	var below := _ball(rig, Vector2(mid + 60.0, sc.top_y + 140.0))
	await wait_sim(0.15)
	below.linear_velocity = Vector2(0.0, -900.0)
	await wait_sim(1.8)
	check(above.global_position.y < sc.top_y + 4.0 and above.global_position.y > sc.top_y - 30.0, "desde arriba se aterriza en la reja (y=%.0f, reja=%.0f)" % [above.global_position.y, sc.top_y])
	check(below.global_position.y < sc.top_y - 5.0 or below.global_position.y > sc.top_y + 20.0, "desde abajo se atraviesa (y=%.0f)" % below.global_position.y)
	rig.queue_free()
