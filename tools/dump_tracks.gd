extends SceneTree
## Vuelca el perfil y las estructuras de cada pista a JSON (para dibujar el trazado fuera del juego).
## Uso: godot --headless --path . --script tools/dump_tracks.gd -- <ruta_salida.json>


func _init() -> void:
	var out_path := "user://tracks_dump.json"
	for a in OS.get_cmdline_user_args():
		if not a.begins_with("--"):
			out_path = a
	var terrains := {}
	for t in ContentDefs.terrains():
		terrains[t.id] = t
	TrackData.active_level = 4
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lvl="):
			TrackData.active_level = int(a.substr(6))
	var all := []
	for td in ContentDefs.tracks():
		var pts := TrackProfile.build(td, terrains)
		var step := 6
		var line := []
		for i in range(0, pts.size(), step):
			line.append([snappedf(pts[i].x, 1.0), snappedf(pts[i].y, 1.0)])
		var segs := []
		var x := td.start_length
		for s in td.segments:
			segs.append({"k": TrackSegment.Kind.keys()[s.kind], "x0": x, "x1": x + s.length, "a": s.amount, "lvl": s.min_level})
			x += s.length
		var zones := []
		for z in td.zones:
			zones.append({"x": z.start_x, "t": String(z.terrain_id)})
		var geo := TrackGeometry.build(td, terrains)
		var nit := []
		for p in geo.nitros:
			nit.append([p.x, p.y])
		var cps := []
		for cx in geo.checkpoint_xs:
			cps.append(cx)
		var sc := []
		var i := 0
		while i + 3 < td.shortcuts.size():
			sc.append({"x0": td.shortcuts[i] + td.shortcut_gap, "len": td.shortcuts[i + 1], "drop": td.shortcuts[i + 2], "lvl": td.shortcuts[i + 3], "lip": td.shortcuts[i]})
			i += 4
		var tun := []
		i = 0
		while i + 2 < td.tunnels.size():
			tun.append({"x0": td.tunnels[i], "x1": td.tunnels[i + 1], "lvl": td.tunnels[i + 2]})
			i += 3
		var props := []
		i = 0
		while i + 5 < td.props.size():
			props.append({"k": int(td.props[i]), "x": td.props[i + 1], "lvl": td.props[i + 5]})
			i += 6
		all.append({
			"id": String(td.id), "name": td.display_name, "biome": String(td.biome), "order": td.order, "difficulty": td.difficulty,
			"sky_top": td.sky_top.to_html(false), "sky_bottom": td.sky_bottom.to_html(false),
			"start": td.start_length, "finish": td.finish_x(), "wind": td.wind, "fuel": td.fuel_drain, "gravity": td.gravity_scale,
			"line": line, "segs": segs, "zones": zones, "nitros": nit, "cps": cps, "shortcuts": sc, "tunnels": tun, "props": props,
			"desc": td.description, "cost": td.unlock_cost,
		})
	var f := FileAccess.open(out_path, FileAccess.WRITE)
	f.store_string(JSON.stringify(all))
	f.close()
	print("dump_tracks: %d pistas -> %s" % [all.size(), out_path])
	quit()
