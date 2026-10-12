class_name TrackScreen
extends MenuScreen
## PISTAS: lista, perfil en miniatura, récord, recompensa y desbloqueo.

var _viewed: StringName = &""
var _list: VBoxContainer
var _preview: TrackPreview
var _card: TextureRect
var _name_label: Label
var _desc_label: Label
var _info_label: Label
var _action: Button


func _ready() -> void:
	setup_screen("TRACKS")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 28)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(row)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(380, 0)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	row.add_child(scroll)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 10)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list)

	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 10)
	row.add_child(right)
	_preview = TrackPreview.new()
	_preview.custom_minimum_size = Vector2(0, 190)
	right.add_child(_preview)
	_card = TextureRect.new()
	_card.custom_minimum_size = Vector2(0, 190)
	_card.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_card.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_card.visible = false
	right.add_child(_card)
	_name_label = UITheme.title("", 46, UITheme.TEXT)
	right.add_child(_name_label)
	_desc_label = UITheme.label("", 22, UITheme.TEXT_DIM)
	_desc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right.add_child(_desc_label)
	var info_panel := UITheme.panel(UITheme.PANEL)
	right.add_child(info_panel)
	_info_label = UITheme.title("", 24, UITheme.TEXT)
	info_panel.add_child(_info_label)
	_action = UITheme.button("", _on_action, true)
	right.add_child(_action)


func on_shown() -> void:
	_viewed = StringName(SaveManager.data.selected_track)
	super.on_shown()


func _stars(n: int) -> String:
	return "%d/5" % n


func refresh() -> void:
	if _list == null:
		return
	var p := SaveManager.data
	clear(_list)
	for t in GameData.track_list():
		var state := ProgressionManager.track_state(p, t)
		var status := "SELECTED" if String(t.id) == p.selected_track else (
			"AVAILABLE" if state == ProgressionManager.TrackState.UNLOCKED else (
			"%d COINS" % t.unlock_cost if state == ProgressionManager.TrackState.BUYABLE else "LOCKED"))
		var b := UITheme.button("%s\n%s" % [t.display_name, status], func() -> void:
			_viewed = t.id
			refresh(), t.id == _viewed, 22)
		b.custom_minimum_size.y = 72
		_list.add_child(b)
	_update_detail()


func _update_detail() -> void:
	var t := GameData.track(_viewed)
	if t == null:
		return
	var p := SaveManager.data
	_preview.set_track(t)
	var has_card := t.card_image != "" and ResourceLoader.exists(t.card_image)
	_card.visible = has_card
	_preview.visible = not has_card
	if has_card:
		_card.texture = load(t.card_image)
	_name_label.text = t.display_name
	var hazards: Array[String] = []
	if t.wind != 0.0:
		hazards.append("HEADWIND")
	if t.fuel_drain > 0.0:
		hazards.append("FUEL RUNS OUT")
	if t.gravity_scale < 0.95:
		hazards.append("LOW GRAVITY")
	_desc_label.text = t.description + ("\nHAZARDS: " + ", ".join(hazards) if not hazards.is_empty() else "")
	var rec: Dictionary = p.records.get(String(t.id), {})
	var rec_text := "No record" if rec.is_empty() else "Best " + RaceResult.format_time(float(rec["time"]))
	_info_label.text = "DIFFICULTY %s   ·   REWARD %d   ·   %s" % [_stars(t.difficulty), t.reward_coins, rec_text.to_upper()]
	if t.required_cc > 0:
		_info_label.text += "   |   NEEDS %d CC" % t.required_cc
	var state := ProgressionManager.track_state(p, t)
	match state:
		ProgressionManager.TrackState.UNLOCKED:
			var sel := String(t.id) == p.selected_track
			_action.text = "TRACK CHOSEN" if sel else "CHOOSE TRACK"
			_action.disabled = sel
		ProgressionManager.TrackState.BUYABLE:
			_action.text = "UNLOCK  %d" % t.unlock_cost
			_action.disabled = p.coins < t.unlock_cost
		_:
			_action.text = "LOCKED: finish %s" % GameData.track(t.requires_track).display_name if GameData.track(t.requires_track) != null else "LOCKED"
			_action.disabled = true


func _on_action() -> void:
	var t := GameData.track(_viewed)
	if t == null:
		return
	var p := SaveManager.data
	var res: Dictionary
	if p.unlocked_tracks.has(String(t.id)):
		res = ProgressionManager.select_track(p, t.id)
	else:
		res = ProgressionManager.buy_track(p, t)
		if res.ok:
			ProgressionManager.select_track(p, t.id)
			toast("%s unlocked!" % t.display_name, UITheme.GOLD)
	if res.ok:
		SaveManager.commit()
	else:
		toast(res.error, UITheme.BAD)
