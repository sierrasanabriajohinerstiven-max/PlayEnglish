extends TestCase
## Las 5 motos terminan Valle Rojo con el piloto automático y se comportan distinto.

var _times := {}


func _run_vehicle(vid: StringName) -> Dictionary:
	var td := GameData.track(&"valle_rojo")
	var rig := PhysicsRig.create_on_track(self, td, vid)
	var moto := rig.moto
	var crashes := 0
	var t := 0.0
	var finish := td.finish_x()
	var last_cp := -1
	var crash_wait := 0.0
	var top_speed := 0.0
	while t < 260.0 and moto.chassis.global_position.x < finish:
		Autopilot.drive(moto, rig.track.points)
		await steps(2)
		var dt := 2.0 / Engine.physics_ticks_per_second
		t += dt
		top_speed = maxf(top_speed, moto.speed())
		for i in rig.track.checkpoints.size():
			if moto.chassis.global_position.x > rig.track.checkpoints[i].position.x:
				last_cp = maxi(last_cp, i)
		if moto.state == Motorcycle.State.CRASHED:
			crash_wait += dt
			if crash_wait >= 1.3:
				crash_wait = 0.0
				crashes += 1
				moto.recover(rig.track.respawn_transform(last_cp, moto.ride_height()))
	var out := {"finished": moto.chassis.global_position.x >= finish, "time": t, "crashes": crashes, "top": top_speed}
	rig.queue_free()
	await get_tree().physics_frame
	return out


func run() -> void:
	for vid in [&"rookie", &"storm", &"falcon", &"titan", &"ranger"]:
		var r: Dictionary = await _run_vehicle(vid)
		_times[vid] = r
		log_line("%-7s terminó=%s tiempo=%5.1f s caídas=%d vel.punta=%4.0f" % [vid, r.finished, r.time, r.crashes, r.top])
		check(r.finished, "%s completa Valle Rojo con el piloto automático" % vid)
		check(r.crashes <= 4, "%s: pocas caídas con el piloto (%d)" % [vid, r.crashes])
	check(_times[&"storm"].top > _times[&"titan"].top, "Storm alcanza más velocidad punta que Titan (%.0f vs %.0f)" % [_times[&"storm"].top, _times[&"titan"].top])
	check(_times[&"rookie"].time != _times[&"titan"].time, "las motos no son clones: tiempos distintos")
