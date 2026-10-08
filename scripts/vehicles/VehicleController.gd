class_name VehicleController
extends Node
## Convierte las acciones de entrada (teclado, mando, táctil) en un VehicleIntent.
## Para un jugador remoto simplemente no se instancia: su moto es una representación.

var intent: VehicleIntent = VehicleIntent.new()
var enabled: bool = true


func _physics_process(_delta: float) -> void:
	if not enabled:
		intent.clear()
		return
	intent.throttle = Input.get_action_strength(InputConfig.ACCELERATE)
	intent.brake = Input.get_action_strength(InputConfig.BRAKE)
	intent.lean = Input.get_action_strength(InputConfig.LEAN_FORWARD) - Input.get_action_strength(InputConfig.LEAN_BACK)
