class_name RoomManager
extends RefCounted
## Crea, busca y limpia salas. Los códigos tienen la forma MX-48291.

var rooms: Dictionary = {}   ## code → Room
var max_rooms: int = 100

var _rng := RandomNumberGenerator.new()


func _init() -> void:
	_rng.randomize()


func create_room(host: NetPlayer, track_id: String) -> Room:
	if rooms.size() >= max_rooms:
		return null
	var room := Room.new()
	room.code = _unique_code()
	room.track_id = track_id
	room.created_ms = NetClock.now_msec()
	room.add_player(host)
	rooms[room.code] = room
	return room


func find(code: String) -> Room:
	return rooms.get(code)


func remove(room: Room) -> void:
	rooms.erase(room.code)


func _unique_code() -> String:
	for i in 50:
		var c := NetProtocol.make_room_code(_rng)
		if not rooms.has(c):
			return c
	# Espacio de códigos casi lleno: improbable con límites razonables de salas.
	return NetProtocol.make_room_code(_rng)
