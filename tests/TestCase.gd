class_name TestCase
extends Node
## Base de las pruebas. Cada archivo tests/cases/test_*.gd extiende TestCase
## y sobrescribe `run()` (puede usar await). Los fallos se acumulan y el
## TestRunner decide el código de salida.

var failures: Array[String] = []
var checks: int = 0


func run() -> void:
	pass


func check(cond: bool, msg: String) -> void:
	checks += 1
	if cond:
		print("    ok    ", msg)
	else:
		failures.append(msg)
		print("    FAIL  ", msg)


func check_between(value: float, lo: float, hi: float, msg: String) -> void:
	check(value >= lo and value <= hi, "%s (%.3f en [%.3f, %.3f])" % [msg, value, lo, hi])


## Avanza n ticks de física.
func steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


## Avanza `seconds` segundos de simulación.
func wait_sim(seconds: float) -> void:
	await steps(int(round(seconds * Engine.physics_ticks_per_second)))


## Avanza hasta que `cond` sea verdadera o pasen `max_seconds` de simulación. Devuelve si se cumplió.
func wait_until(cond: Callable, max_seconds: float = 5.0) -> bool:
	var n := int(max_seconds * Engine.physics_ticks_per_second)
	for i in n:
		if cond.call():
			return true
		await get_tree().physics_frame
	return cond.call()


func log_line(msg: String) -> void:
	print("    · ", msg)
