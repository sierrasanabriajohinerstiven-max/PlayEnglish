class_name EnglishData
extends RefCounted
## Niveles, palabras y premios del modo de inglés.

const LEVELS: Array[String] = ["A1", "A2", "B1", "B2", "C1"]
const NAMES := {
	"A1": "Beginner", "A2": "Elementary", "B1": "Intermediate",
	"B2": "Upper intermediate", "C1": "Advanced",
}
const WORDS := {
	"A1": [
		["apple", "a round fruit"], ["house", "where people live"], ["water", "we drink it"],
		["dog", "a pet that barks"], ["red", "the color of a tomato"], ["cat", "a small pet with whiskers"],
		["sun", "it shines in the sky"], ["moon", "it shines at night"], ["tree", "it has leaves and a trunk"],
		["book", "you read it"], ["milk", "a white drink"], ["bread", "we eat it with butter"],
		["fish", "it lives in water"], ["bird", "it can fly"], ["car", "it has four wheels"],
		["bike", "it has two wheels"], ["ball", "a round toy"], ["door", "you open it to enter"],
		["chair", "you sit on it"], ["table", "you eat on it"], ["bed", "you sleep on it"],
		["hand", "it has five fingers"], ["foot", "you walk on it"], ["eye", "you see with it"],
		["nose", "you smell with it"], ["mouth", "you eat with it"], ["green", "the color of grass"],
		["blue", "the color of the sky"], ["black", "the color of night"], ["white", "the color of snow"],
		["happy", "feeling very good"], ["big", "not small"], ["small", "not big"],
		["hot", "very warm"], ["cold", "not warm"], ["rain", "water from the clouds"],
		["snow", "white and cold, it falls in winter"], ["star", "a light in the night sky"], ["road", "cars drive on it"],
		["city", "a big town"], ["farm", "where animals and crops live"], ["horse", "an animal you can ride"],
		["duck", "a bird that swims"], ["egg", "a chicken lays it"],
	],
	"A2": [
		["river", "a long path of water to the sea"], ["hill", "a small mountain"], ["cloud", "a white shape in the sky"],
		["ticket", "paper to enter a place"], ["yellow", "the color of the sun"], ["garden", "a place with flowers"],
		["market", "a place to buy food"], ["school", "where students learn"], ["kitchen", "the room where we cook"],
		["window", "glass in a wall"], ["summer", "the hottest season"], ["winter", "the coldest season"],
		["planet", "Earth is one"], ["island", "land inside the sea"], ["beach", "sand next to the sea"],
		["desert", "a very dry, sandy place"], ["ocean", "a very big sea"], ["mountain", "a very high hill"],
		["valley", "low land between hills"], ["doctor", "a person who helps sick people"], ["teacher", "a person who teaches"],
		["farmer", "a person who grows food"], ["driver", "a person who drives"], ["pilot", "a person who flies a plane"],
		["singer", "a person who sings"], ["guitar", "a musical instrument with strings"], ["picture", "a drawing or a photo"],
		["letter", "a message on paper"], ["mirror", "you see yourself in it"], ["pocket", "a small bag in your pants"],
		["button", "you press it"], ["candle", "a light made of wax"], ["bottle", "it holds a drink"],
		["basket", "you carry things in it"], ["ladder", "you climb it"], ["bucket", "you carry water in it"],
		["friend", "a person you like"], ["family", "mother, father and children"], ["tiger", "a big cat with stripes"],
		["monkey", "an animal that climbs trees"], ["rabbit", "a small animal with long ears"],
	],
	"B1": [
		["engine", "the part that makes a bike go"], ["bridge", "a road over water"], ["forest", "many trees together"],
		["danger", "something that can hurt you"], ["helmet", "it protects your head"], ["bicycle", "a vehicle with two pedals"],
		["tunnel", "a road under the ground"], ["rocket", "it flies to space"], ["castle", "a big old building for kings"],
		["pirate", "a robber on the sea"], ["legend", "an old famous story"], ["silver", "a shiny gray metal"],
		["diamond", "a hard, shiny stone"], ["thunder", "the loud sound in a storm"], ["volcano", "a mountain with hot lava"],
		["glacier", "a huge river of ice"], ["compass", "it shows north"], ["lantern", "a light you can carry"],
		["village", "a very small town"], ["harbor", "where ships stay"], ["captain", "the leader of a ship"],
		["monster", "a scary creature"], ["dragon", "a big flying creature with fire"], ["wizard", "a man who does magic"],
		["treasure", "gold and jewels hidden away"], ["mystery", "something nobody can explain"], ["weather", "rain, sun or wind"],
		["feather", "it covers a bird"], ["blanket", "you use it to stay warm"], ["holiday", "a day off from work"],
		["airport", "where planes land"], ["station", "where trains stop"], ["stadium", "a big place for sports"],
		["concert", "a show with live music"], ["scooter", "a small bike for the city"], ["garbage", "things you throw away"],
		["visitor", "a person who comes to see you"], ["dentist", "a doctor for teeth"],
	],
	"B2": [
		["balance", "staying steady, not falling"], ["journey", "a long trip"], ["obstacle", "something in your way"],
		["harvest", "picking crops when they are ready"], ["achieve", "to reach a goal"], ["adventure", "an exciting and risky trip"],
		["champion", "the winner of a competition"], ["fearless", "not afraid of anything"], ["reliable", "you can trust it"],
		["climate", "the usual weather of a place"], ["ancestor", "a family member from long ago"], ["creature", "any living animal"],
		["explorer", "a person who travels to new places"], ["frontier", "the border between two countries"], ["gravity", "the force that pulls things down"],
		["horizon", "where the sky meets the sea"], ["invisible", "you cannot see it"], ["knowledge", "what you know"],
		["landscape", "everything you see in nature"], ["midnight", "twelve o'clock at night"], ["neighbor", "a person who lives next to you"],
		["opponent", "the person you compete against"], ["passenger", "a person who rides in a vehicle"], ["quarrel", "an angry argument"],
		["recover", "to get better after being sick"], ["shelter", "a place that protects you"], ["tradition", "a custom passed down for years"],
		["universe", "everything: stars, planets and space"], ["volunteer", "a person who helps for free"], ["whisper", "to speak very quietly"],
		["bravery", "not being afraid to do hard things"], ["dynamic", "full of energy and change"], ["enormous", "extremely big"],
		["fragile", "it breaks easily"], ["generous", "happy to give to others"], ["harmony", "a peaceful agreement"],
		["imagine", "to see something in your mind"], ["jealous", "angry because others have more"],
	],
	"C1": [
		["outcome", "the final result"], ["thorough", "careful and complete"], ["struggle", "to try hard in a difficult situation"],
		["advantage", "something that helps you win"], ["persevere", "to keep trying and never quit"], ["ambition", "a strong wish to succeed"],
		["boundary", "a line that marks a limit"], ["colossal", "extremely huge"], ["devotion", "great love and loyalty"],
		["eloquent", "speaking in a clear and beautiful way"], ["gradually", "slowly, step by step"], ["hesitate", "to stop before you act"],
		["inspire", "to make someone want to do something"], ["justify", "to give a good reason"], ["legendary", "very famous and admired"],
		["magnitude", "the great size or importance"], ["negotiate", "to talk to reach an agreement"], ["obstinate", "refusing to change your mind"],
		["paradise", "a place that is perfect"], ["resilient", "able to recover quickly"], ["sacrifice", "to give up something important"],
		["tenacity", "never giving up"], ["ultimate", "the best or the last"], ["vigorous", "strong and full of energy"],
		["wondrous", "amazing and full of wonder"], ["adequate", "good enough"], ["bewilder", "to confuse someone completely"],
		["conquer", "to win by force or effort"], ["diligent", "working hard and carefully"], ["endeavor", "a serious effort"],
		["fortitude", "courage in hard times"], ["grateful", "feeling thankful"], ["inherent", "a natural part of something"],
		["jubilant", "extremely happy and joyful"], ["nostalgia", "a longing for the past"], ["perilous", "very dangerous"],
	],
}
const PRAISE := {
	"A1": ["Good", "Nice", "Cool"], "A2": ["Great", "Super", "Wow"],
	"B1": ["Awesome", "Perfect", "Amazing"], "B2": ["Fantastic", "Brilliant", "Incredible"],
	"C1": ["Outstanding", "Flawless", "Remarkable"],
}
const RECENT_MEMORY := 15   ## Cuántas palabras seguidas no se repiten.
static var _recent: Array[String] = []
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
	# No repite las últimas palabras que ya salieron.
	var fresh: Array = pool.filter(func(w: Array) -> bool: return not _recent.has(str(w[0])))
	var pick: Array = (fresh if not fresh.is_empty() else pool).pick_random()
	_recent.append(str(pick[0]))
	while _recent.size() > RECENT_MEMORY:
		_recent.pop_front()
	return pick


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
