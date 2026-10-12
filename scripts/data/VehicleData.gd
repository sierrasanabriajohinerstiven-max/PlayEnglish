class_name VehicleData
extends Resource
## Definición de una moto. Todo lo que la distingue vive aquí, no en la física:
## se puede editar desde el inspector sin tocar código.
## Unidades: px, segundos, masa arbitraria (gravedad 980 px/s²).

@export var id: StringName = &"rookie"
@export var display_name: String = "Rookie"
@export_multiline var description: String = ""
@export var price: int = 0
@export var unlocked_by_default: bool = false
## Moto que hay que tener antes de poder comprar esta ("" = ninguna). Se compran de una en una.
@export var requires_vehicle: StringName = &""
## Cilindrada en cc: decide contra qué rivales corres y cuánto pagan las carreras.
@export var displacement_cc: int = 125
## Podios acumulados que hacen falta para poder comprarla.
@export var podiums_needed: int = 0

@export_group("Biome traits")
## Cuánta gasolina gasta respecto a una moto normal (1 = igual, 0.6 = un 40 % menos).
@export_range(0.3, 1.5) var fuel_economy: float = 1.0
## 0..1. Cuánto del viento en contra no la afecta.
@export_range(0.0, 0.9) var wind_resist: float = 0.0
## Alcance del farol en mapas oscuros (1 = normal).
@export_range(0.5, 2.5) var light_power: float = 1.0

@export_group("Performance")

@export_group("Performance")
## Velocidad máxima de la rueda motriz en px/s.
@export var max_speed: float = 1000.0
## Torque pico en la rueda trasera (empuje en rampas y arranque).
@export var torque: float = 110000.0
## 0..1. Cuánto mantiene el torque a alta velocidad y qué tan rápido responde el acelerador.
@export_range(0.0, 1.0) var acceleration: float = 0.5
## Masa del chasis + piloto. Más peso = más inercia y estabilidad, menos salto.
@export var weight: float = 10.0
## Multiplicador de agarre del neumático (se multiplica por el agarre del terreno).
@export_range(0.3, 1.5) var grip: float = 1.0
## Torque de freno de las ruedas.
@export var brake_power: float = 90000.0

@export_group("Suspension")
## Rigidez del muelle (fuerza por px de compresión).
@export var susp_stiffness: float = 300.0
## Amortiguación al comprimirse (absorbe golpes).
@export var susp_compression: float = 55.0
## Amortiguación al extenderse (rebote).
@export var susp_rebound: float = 60.0
## Recorrido total en px.
@export var susp_travel: float = 48.0

@export_group("Stability and control")
## 0..1. Reduce el vuelco: centro de gravedad más bajo y amortiguación de giro.
@export_range(0.0, 1.0) var stability: float = 0.5
## Aceleración angular (rad/s²) que el piloto logra aplicar al inclinar en el aire.
@export var air_control: float = 13.0

@export_group("Geometry")
@export var wheel_radius: float = 30.0
@export var wheelbase: float = 130.0

@export_group("Visual")
@export var color_primary: Color = Color(0.85, 0.2, 0.15)
@export var color_secondary: Color = Color(0.1, 0.1, 0.12)
@export var color_rider: Color = Color(0.2, 0.45, 0.85)
