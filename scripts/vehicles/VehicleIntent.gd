class_name VehicleIntent
extends RefCounted
## Lo que el piloto quiere hacer este tick. Lo rellena quien controle la moto
## (teclado, táctil, red, IA) y lo consume VehiclePhysics: la física no sabe
## de dónde viene la entrada.

var throttle: float = 0.0   ## 0..1
var brake: float = 0.0      ## 0..1 (también marcha atrás cuando está parada)
var lean: float = 0.0       ## -1 = atrás (levanta la rueda delantera), +1 = adelante


func clear() -> void:
	throttle = 0.0
	brake = 0.0
	lean = 0.0
