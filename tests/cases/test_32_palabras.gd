extends TestCase
## Hay muchas palabras por nivel y no se repiten seguidas.


func run() -> void:
	for lvl in EnglishData.LEVELS:
		var words: Array = EnglishData.WORDS[lvl]
		check(words.size() >= 30, "%s tiene al menos 30 palabras (%d)" % [lvl, words.size()])
		var seen := {}
		for w: Array in words:
			check(not seen.has(w[0]), "%s: '%s' no está duplicada" % [lvl, w[0]])
			seen[w[0]] = true
			check(str(w[0]).length() <= 9, "%s: '%s' cabe en las monedas de la pista" % [lvl, w[0]])
	EnglishData._recent.clear()
	var picks: Array[String] = []
	for i in EnglishData.RECENT_MEMORY:
		picks.append(str(EnglishData.pick_word("A1")[0]))
	var unique := {}
	for p in picks:
		unique[p] = true
	check(unique.size() == picks.size(), "%d palabras seguidas, todas distintas" % picks.size())
	EnglishData._recent.clear()
