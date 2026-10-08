class_name NetRig
extends Node
## Servidor y clientes REALES (ENet por loopback) dentro de un mismo proceso,
## cada uno con su propio SceneMultiplayer. Permite probar el multijugador de
## punta a punta, con el reloj simulado para que el tiempo acelerado sea coherente.

var server: NetworkNode
var clients: Array[NetworkNode] = []
var port: int = 0


static func create(parent: Node, config: Dictionary = {}) -> NetRig:
	NetClock.sim_mode = true
	var rig := NetRig.new()
	rig.name = "NetRig"
	parent.add_child(rig)
	rig.port = 31000 + randi() % 20000
	rig.server = rig._make_net("Server")
	var err := rig.server.start_server(rig.port, 64, config)
	assert(err == OK, "no se pudo abrir el servidor de pruebas")
	return rig


func _make_net(label: String) -> NetworkNode:
	var holder := Node.new()
	holder.name = label
	add_child(holder)
	get_tree().set_multiplayer(SceneMultiplayer.new(), holder.get_path())
	var net := NetworkNode.new()
	net.name = "NetworkManager"
	holder.add_child(net)
	return net


## Crea un cliente (sin conectar todavía).
func new_client(label: String) -> NetworkNode:
	var c := _make_net(label)
	clients.append(c)
	return c


func connect_client(c: NetworkNode, player_name: String = "Tester") -> Error:
	return c.connect_to_server("127.0.0.1", port, player_name, "id" + c.get_parent().name)


func shutdown() -> void:
	for c in clients:
		c.stop()
	server.stop()
	NetClock.sim_mode = false
	queue_free()
