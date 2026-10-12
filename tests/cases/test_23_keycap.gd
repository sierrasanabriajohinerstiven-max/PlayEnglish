extends TestCase
## Las teclas dibujadas se iluminan al pulsar su acción.


func run() -> void:
	var cap := KeyCap.make("W", InputConfig.ACCELERATE)
	add_child(cap)
	await steps(3)
	check(not cap.pressed, "la tecla empieza apagada")
	Input.action_press(InputConfig.ACCELERATE)
	await steps(3)
	check(cap.pressed, "se ilumina al pulsar la acción")
	Input.action_release(InputConfig.ACCELERATE)
	await steps(3)
	check(not cap.pressed, "se apaga al soltar")
	cap.queue_free()
