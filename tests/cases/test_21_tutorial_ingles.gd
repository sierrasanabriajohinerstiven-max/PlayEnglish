extends TestCase
## La historia y la guía del tutorial están solo en inglés y explican la carrera.

const SPANISH := ["á", "é", "í", "ó", "ú", "ñ", "¿", "¡", " el ", " la ", " para ", " con "]


func _has_spanish(text: String) -> bool:
	var t := " " + text.to_lower() + " "
	for w in SPANISH:
		if t.contains(w):
			return true
	return false


func run() -> void:
	check(TutorialStory.PAGES.size() >= 5, "la historia tiene al menos 5 páginas")
	for p: Dictionary in TutorialStory.PAGES:
		check(not _has_spanish(str(p.title) + " " + str(p.text)), "'%s' está solo en inglés" % p.title)
		check(str(p.text).split(" ").size() <= 24, "'%s' es corto y fácil de leer" % p.title)
	for s: Dictionary in TutorialGuide.STEPS:
		check(not _has_spanish(str(s.text)), "el paso '%s' está solo en inglés" % s.id)

	var story := TutorialStory.new()
	add_child(story)
	await steps(3)
	var accepted := [false]
	story.accepted.connect(func() -> void: accepted[0] = true)
	story._advance()
	check(story._page == 1, "NEXT pasa a la página siguiente")
	for i in TutorialStory.PAGES.size():
		story._advance()
	check(accepted[0], "al final de la historia empieza la práctica")
	story.queue_free()
