class_name TrackSegment
extends Resource
## Pieza del perfil de una pista. Se encadenan de izquierda a derecha;
## cada una empieza donde terminó la anterior.

enum Kind {
	FLAT,     ## Plano.
	SLOPE,    ## Cuesta de pendiente constante con transiciones suaves. amount>0 sube, <0 baja.
	HILL,     ## Loma suave: sube `amount` y vuelve a la altura inicial.
	BUMPS,    ## `count` badenes de altura `amount`.
	ROLLERS,  ## `count` ondulaciones de amplitud `amount`.
	RAMP,     ## Rampa de salto: sube `amount` y termina en labio (sin suavizar el final).
	DROP,     ## Caída suave de `amount` (negativo = baja).
	VALLEY,   ## Hoyo de profundidad `amount` (entre rampa y aterrizaje).
	PUDDLE,   ## Charco: hoyo de profundidad `amount` lleno de agua (frena y reduce el agarre).
}

@export var kind: Kind = Kind.FLAT
## Longitud horizontal en px.
@export var length: float = 400.0
## Altura en px (positivo = hacia arriba, salvo VALLEY donde es profundidad).
@export var amount: float = 0.0
## Repeticiones para BUMPS y ROLLERS.
@export var count: int = 1


static func make(p_kind: Kind, p_length: float, p_amount: float = 0.0, p_count: int = 1) -> TrackSegment:
	var s := TrackSegment.new()
	s.kind = p_kind
	s.length = p_length
	s.amount = p_amount
	s.count = p_count
	return s
