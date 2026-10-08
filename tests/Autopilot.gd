class_name Autopilot
extends RefCounted
## Piloto automático de pruebas: acelera, y nivela la moto con la pendiente del
## suelo (anticipando el aterrizaje en el aire). Escribe sobre `moto.intent`.


static func drive(moto: Motorcycle, points: PackedVector2Array) -> void:
	if moto.state != Motorcycle.State.ACTIVE:
		moto.intent.clear()
		return
	var x := moto.chassis.global_position.x
	var vx := moto.chassis.linear_velocity.x
	var airborne := moto.physics.airborne
	var look := x + clampf(vx, 0.0, 900.0) * (0.3 if airborne else 0.05)
	var target := TrackProfile.slope_angle_at(points, look)
	var err := wrapf(target - moto.chassis.rotation, -PI, PI)
	moto.intent.lean = clampf(err * 3.0 - moto.chassis.angular_velocity * 0.7, -1.0, 1.0)
	moto.intent.throttle = 0.0 if airborne else 1.0
	moto.intent.brake = 0.0
