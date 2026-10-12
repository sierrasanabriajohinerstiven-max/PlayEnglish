class_name PhysicsRig
extends Node2D
## Montaje mínimo para pruebas: una pista + una moto sin escena de carrera,
## HUD ni cámara. La moto no lee el teclado: el test rellena `moto.intent`.

var track: TrackManager
var moto: Motorcycle
var vehicle_id: StringName


## `segments` y `zones` definen una pista de pruebas; por defecto un llano largo.
static func create(parent: Node, p_segments: Array[TrackSegment] = [], p_zones: Array[SurfaceZone] = [],
		p_vehicle: StringName = &"rookie", mods: Dictionary = {}) -> PhysicsRig:
	var rig := PhysicsRig.new()
	rig.vehicle_id = p_vehicle
	parent.add_child(rig)

	var td := TrackData.new()
	td.id = &"test"
	td.start_length = 1000.0
	td.end_length = 600.0
	td.checkpoint_spacing = 100000.0
	var segs: Array[TrackSegment] = p_segments.duplicate()
	if segs.is_empty():
		segs.append(TrackSegment.make(TrackSegment.Kind.FLAT, 20000.0))
	td.segments = segs
	var zones: Array[SurfaceZone] = p_zones.duplicate()
	if zones.is_empty():
		zones.append(SurfaceZone.make(0.0, &"dirt"))
	td.zones = zones

	rig.track = TrackManager.new()
	rig.add_child(rig.track)
	rig.track.build(td, GameData.terrains(), false)

	var data := GameData.vehicle(p_vehicle)
	var stats := VehicleStats.from_data(data, mods)
	rig.moto = Motorcycle.new()
	rig.add_child(rig.moto)
	rig.moto.build(data, stats, GameData.terrains(), Transform2D.IDENTITY, false, false)
	rig.moto.rig.surface_query = rig.track.surface_at
	rig.moto.recover(rig.track.ground_transform_at(TrackManager.SPAWN_X, rig.moto.ride_height()))
	return rig


## Igual que create() pero sobre una pista ya definida (p. ej. la pista real).
static func create_on_track(parent: Node, td: TrackData, p_vehicle: StringName = &"rookie", mods: Dictionary = {}, adds: Dictionary = {}) -> PhysicsRig:
	var rig := PhysicsRig.new()
	rig.vehicle_id = p_vehicle
	parent.add_child(rig)
	rig.track = TrackManager.new()
	rig.add_child(rig.track)
	rig.track.build(td, GameData.terrains(), false)
	var data := GameData.vehicle(p_vehicle)
	var stats := VehicleStats.from_data(data, mods, adds)
	rig.moto = Motorcycle.new()
	rig.add_child(rig.moto)
	rig.moto.build(data, stats, GameData.terrains(), Transform2D.IDENTITY, false, false)
	rig.moto.rig.surface_query = rig.track.surface_at
	rig.moto.physics.water_query = func(pos: Vector2, r: float) -> float: return rig.track.geometry.water_submerge(pos, r)
	rig.moto.recover(rig.track.ground_transform_at(TrackManager.SPAWN_X, rig.moto.ride_height()))
	return rig


func intent() -> VehicleIntent:
	return moto.intent
