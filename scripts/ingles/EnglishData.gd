class_name EnglishData
extends RefCounted
## Niveles, palabras y premios del modo de inglés.

const LEVELS: Array[String] = ["A1", "A2", "B1", "B2", "C1"]
const NAMES := {
	"A1": "Principiante", "A2": "Básico", "B1": "Intermedio",
	"B2": "Intermedio alto", "C1": "Avanzado",
}
const WORDS := {
	"A1": [["apple", "manzana"], ["house", "casa"], ["water", "agua"], ["dog", "perro"], ["red", "rojo"]],
	"A2": [["river", "río"], ["hill", "colina"], ["cloud", "nube"], ["ticket", "boleto"], ["yellow", "amarillo"]],
	"B1": [["engine", "motor"], ["bridge", "puente"], ["forest", "bosque"], ["danger", "peligro"], ["helmet", "casco"]],
	"B2": [["balance", "equilibrio"], ["journey", "viaje"], ["obstacle", "obstáculo"], ["harvest", "cosecha"], ["achieve", "lograr"]],
	"C1": [["outcome", "resultado"], ["thorough", "minucioso"], ["struggle", "luchar"], ["advantage", "ventaja"], ["persevere", "perseverar"]],
}
const PRAISE := {
	"A1": ["Good", "Nice", "Cool"], "A2": ["Great", "Super", "Wow"],
	"B1": ["Awesome", "Perfect", "Amazing"], "B2": ["Fantastic", "Brilliant", "Incredible"],
	"C1": ["Outstanding", "Flawless", "Remarkable"],
}
const ORDER_SECONDS := {"A1": 30, "A2": 25, "B1": 20, "B2": 18, "C1": 15}
const WORD_BONUS := 60
const WORD_MISS := 10
const BACKFLIP_COINS := 15
const FRONTFLIP_COINS := 25


static func level() -> String:
	var l := str(SaveManager.data.settings.get("english_level", "A1"))
	return l if l in LEVELS else "A1"


## Devuelve [palabra, significado]; mezcla las del nivel anterior.
static func pick_word(lvl: String) -> Array:
	var pool: Array = (WORDS[lvl] as Array).duplicate()
	var i := LEVELS.find(lvl)
	if i > 0:
		pool.append_array(WORDS[LEVELS[i - 1]])
	return pool.pick_random()


## Orden en que aparecen las letras en la pista: nunca el de la palabra.
static func letter_order(n: int) -> Array[int]:
	var order: Array[int] = []
	for i in n:
		order.append(i)
	var identity := order.duplicate()
	for _try in 12:
		order.shuffle()
		if n < 2 or order != identity:
			break
	return order


static func praise(lvl: String, flips: int) -> String:
	var list: Array = PRAISE[lvl]
	return str(list[mini(maxi(flips, 1) - 1, list.size() - 1)])


static func letter_range(lvl: String) -> Vector2i:
	var lo := 99
	var hi := 0
	for w: Array in WORDS[lvl]:
		lo = mini(lo, (w[0] as String).length())
		hi = maxi(hi, (w[0] as String).length())
	return Vector2i(lo, hi)
