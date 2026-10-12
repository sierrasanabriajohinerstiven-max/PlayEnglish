class_name TerrainData
extends Resource
## Tipo de superficie. Cada parámetro modifica la física de conducción,
## no solo el aspecto: agarre, resistencia, pérdida de potencia y rugosidad.

@export var id: StringName = &"dirt"
@export var display_name: String = "Dirt"
## Coeficiente de fricción base (0..1). Se multiplica por el agarre del neumático.
@export_range(0.02, 1.0) var grip: float = 0.9
## Resistencia al avance (0..1): frena las ruedas y el chasis al rodar.
@export_range(0.0, 1.0) var rolling_resistance: float = 0.1
## Fracción de potencia del motor que llega al suelo (arena y barro "se comen" potencia).
@export_range(0.2, 1.0) var drive_efficiency: float = 1.0
## Rugosidad geométrica: amplitud en px de irregularidades del suelo.
@export var roughness: float = 0.0
## Rebote del suelo (0..1).
@export_range(0.0, 1.0) var bounce: float = 0.0

@export_group("Visual")
@export var color_top: Color = Color(0.78, 0.35, 0.2)
@export var color_fill: Color = Color(0.55, 0.22, 0.14)
@export var dust_color: Color = Color(0.85, 0.55, 0.38, 0.6)

@export_group("Spray")
## Cuántas partículas suelta la rueda (1 = polvo normal).
@export_range(0.2, 3.0) var spray_amount: float = 1.0
## Tamaño de cada partícula.
@export_range(0.3, 3.0) var spray_size: float = 1.0
## Gravedad extra de las partículas: positivo cae rápido (barro, nieve), negativo flota (arena).
@export var spray_weight: float = 0.0
## Fuerza con la que salen disparadas.
@export_range(0.3, 3.0) var spray_lift: float = 1.0
