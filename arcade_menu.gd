extends Control

signal play
signal study_tools
signal quit_game
signal sound_changed(enabled: bool)

const GOLD := Color("#ffe459")
const CYAN := Color("#54f5ff")
const PINK := Color("#ff6998")
const INK := Color("#090b12")
const TEXT := Color("#f3f4ff")
const MUTED := Color("#a5b1d2")
const LETTERS := {
	"P": [30, 27, 27, 30, 24, 24, 24],
	"A": [14, 27, 27, 31, 27, 27, 27],
	"C": [15, 24, 24, 24, 24, 24, 15],
	"M": [17, 27, 31, 31, 21, 17, 17],
	"N": [17, 25, 29, 31, 23, 19, 17],
}
var save_path := "user://arcade.cfg"
var saves := ConfigFile.new()
var active := ""
var scores := {}
var sound_on := true
var capture_label := ""
var page := ""
var offset := 0
var notice := ""
var face := SystemFont.new()
var rows := VBoxContainer.new()

func _ready() -> void:
	face.font_names = PackedStringArray(["Consolas", "DejaVu Sans Mono", "Courier New", "monospace"])
	face.font_weight = 700
	saves.load(save_path)
	scores = saves.get_value("arcade", "scores", {})
	active = saves.get_value("arcade", "player", "")
	sound_on = saves.get_value("arcade", "sound", true)
	rows.add_theme_constant_override("separation", 5)
	add_child(rows)
	open("main")

func save() -> void:
	saves.set_value("arcade", "scores", scores)
	saves.set_value("arcade", "player", active)
	saves.set_value("arcade", "sound", sound_on)
	if saves.save(save_path) != OK:
		notice = "Could not save to this device."

func post_score(points: int) -> void:
	if active != "" and points > scores[active]:
		scores[active] = points
		save()

func choice(title: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = title
	button.custom_minimum_size = Vector2(294, 41)
	button.add_theme_font_override("font", face)
	button.add_theme_font_size_override("font_size", 21)
	var highlight := StyleBoxFlat.new()
	highlight.bg_color = GOLD
	highlight.set_corner_radius_all(4)
	button.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	button.add_theme_color_override("font_color", TEXT)
	button.add_theme_stylebox_override("hover", StyleBoxEmpty.new())
	button.add_theme_color_override("font_hover_color", Color("#4965a8"))
	for state in ["focus", "pressed"]:
		button.add_theme_stylebox_override(state, highlight)
		button.add_theme_color_override("font_" + state + "_color", INK)
	button.gui_input.connect(func(event):
		if event is InputEventMouseMotion and event.relative != Vector2.ZERO and page != "new":
			button.grab_focus())
	button.pressed.connect(action)
	rows.add_child(button)
	return button

func open(next: String) -> void:
	show()
	if page == "new" and next != "main":
		notice = ""
	page = next
	for row in rows.get_children():
		rows.remove_child(row)
		row.queue_free()
	rows.position = Vector2(145, 291)
	match page:
		"main":
			offset = 0
			choice("PLAY", play.emit)
			choice("PLAYERS", open.bind("players"))
			choice("HIGH SCORES", open.bind("scores"))
			var study := choice("STUDY TOOLS", study_tools.emit)
			if not capture_label.is_empty():
				study.text = "STUDY TOOLS  ·  CONFIGURED"
				study.add_theme_font_size_override("font_size", 18)
				study.add_theme_color_override("font_color", Color("#70f5c7"))
				var badge := StyleBoxFlat.new()
				badge.bg_color = Color("#103334")
				badge.set_corner_radius_all(4)
				study.add_theme_stylebox_override("normal", badge)
			choice("OPTIONS", open.bind("options"))
			choice("QUIT", quit_game.emit)
		"players":
			choice("+ NEW PLAYER", open.bind("new"))
			choice("GUEST", select_player.bind(""))
			for name in scores.keys().slice(offset, offset + 3):
				choice(("* " if name == active else "") + name, select_player.bind(name))
			if scores.size() > 3:
				choice("MORE  >", next_players)
			choice("BACK", open.bind("main"))
		"new":
			rows.position.y = 333
			var initials := LineEdit.new()
			initials.placeholder_text = "ABC"
			initials.max_length = 3
			initials.keep_editing_on_text_submit = true
			initials.alignment = HORIZONTAL_ALIGNMENT_CENTER
			initials.add_theme_font_override("font", face)
			initials.add_theme_font_size_override("font_size", 40)
			initials.add_theme_color_override("font_color", CYAN)
			initials.text_submitted.connect(create_player)
			initials.text_changed.connect(func(_text): notice = ""; queue_redraw())
			rows.add_child(initials)
			choice("SAVE PLAYER", func(): create_player(initials.text))
			choice("BACK", open.bind("players"))
		"scores":
			rows.position.y = 526
			choice("BACK", open.bind("main"))
		"options":
			choice("SOUND    " + ("ON" if sound_on else "OFF"), toggle_sound)
			choice("BACK", open.bind("main"))
	rows.reset_size()
	rows.get_child(0).grab_focus()
	queue_redraw()

func next_players() -> void:
	offset = offset + 3 if offset + 3 < scores.size() else 0
	open("players")

func select_player(initials: String) -> void:
	active = initials
	save()
	open("main")

func create_player(value: String) -> void:
	var initials := value.strip_edges().to_upper()
	var valid := initials.length() == 3
	for letter in initials:
		valid = valid and letter >= "A" and letter <= "Z"
	if not valid:
		notice = "Enter three letters A-Z."
	elif scores.has(initials):
		notice = "Taken! Choose another name."
	else:
		scores[initials] = 0
		notice = ""
		select_player(initials)
		return
	rows.get_child(0).grab_focus()
	rows.get_child(0).select_all()
	queue_redraw()

func toggle_sound() -> void:
	sound_on = not sound_on
	sound_changed.emit(sound_on)
	save()
	open("options")

func _unhandled_key_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel") and page != "main":
		get_viewport().set_input_as_handled()
		notice = ""
		open("players" if page == "new" else "main")

func caption(x: int, y: int, value: String, height: int, color: Color) -> void:
	draw_string(face, Vector2(x - 145, y), value, HORIZONTAL_ALIGNMENT_CENTER, 290, height, color)

func marquee() -> void:
	# Hand-lettered title with a two-tone pixel shadow.
	for i in 6:
		var glyph: Array = LETTERS["PACMAN"[i]]
		for y in 7:
			for x in 5:
				if glyph[y] & (16 >> x):
					var pixel := Rect2(82 + (6 * i + x) * 12, 104 + y * 12, 12, 12)
					draw_rect(Rect2(pixel.position + Vector2(0, 8), pixel.size), Color("#cc3959"))
					draw_rect(Rect2(pixel.position + Vector2(0, 4), pixel.size), Color("#ff882d"))
					draw_rect(pixel, GOLD if y > 0 else Color("#fff391"))

func _draw() -> void:
	for side in [1, -1]:
		draw_set_transform(Vector2(292, 0), 0, Vector2(side, 1))
		for path in [
			[Vector2(7, 20), Vector2(7, 69), Vector2(260, 69), Vector2(260, 216), Vector2(142, 216)],
			[Vector2(277, 216), Vector2(277, 20), Vector2(240, 20)],
			[Vector2(277, 240), Vector2(202, 240), Vector2(202, 328), Vector2(258, 328)],
			[Vector2(277, 272), Vector2(227, 272), Vector2(227, 303)],
			[Vector2(277, 353), Vector2(238, 353), Vector2(238, 435), Vector2(277, 435)],
			[Vector2(277, 462), Vector2(203, 462), Vector2(203, 597), Vector2(277, 597)],
			[Vector2(277, 490), Vector2(232, 490), Vector2(232, 568), Vector2(277, 568)],
			[Vector2(277, 625), Vector2(277, 667), Vector2(192, 667), Vector2(192, 648)]
		]:
			draw_polyline(path, Color("#3759f7"), 8, true)
			draw_polyline(path, INK, 3, true)
		for i in 8:
			draw_circle(Vector2(251 - i * 16, 635), 5 if i == 0 else 2.5, PINK)
		for i in 16:
			draw_circle(Vector2(177, 270 + i * 21), 5 if i == 0 or i == 15 else 2, Color("#ffbe96"))
	draw_set_transform(Vector2.ZERO)
	marquee()
	caption(292, 218, "G O D O T", 18, GOLD)
	caption(153, 33, "1UP", 16, PINK)
	caption(153, 56, active if active else "GUEST", 21, TEXT)
	caption(431, 33, "HIGH SCORE", 16, CYAN)
	caption(431, 56, "%06d" % (scores.values().max() if scores else 0), 21, TEXT)
	var title := {"main": "P R E S S   S T A R T", "new": "NEW PLAYER", "players": "SELECT PLAYER",
		"scores": "HIGH SCORES", "options": "OPTIONS"}
	caption(292, 250, title[page], 19, CYAN)
	if page == "new":
		caption(292, 304, "ENTER YOUR INITIALS", 17, TEXT)
	elif page == "scores":
		var ranking := scores.keys()
		ranking.sort_custom(func(a, b): return scores[a] > scores[b])
		if ranking.is_empty():
			caption(292, 390, "NO SCORES YET", 20, TEXT)
			caption(292, 420, "Create a player to save scores", 15, MUTED)
		for i in mini(ranking.size(), 5):
			var name: String = ranking[i]
			caption(292, 318 + i * 42, "%02d    %s    %06d" % [i + 1, name, scores[name]], 21, GOLD if i == 0 else TEXT)
	elif page == "options":
		caption(292, 470, "Arrows / WASD    Move", 17, TEXT)
		caption(292, 498, "P    Pause      F2    Menu", 17, TEXT)
	elif page == "main":
		if capture_label != "":
			caption(292, 591, capture_label, 15, CYAN)
		else:
			caption(292, 591, "PERSONAL BEST   %06d" % scores[active] if active else "GUEST PLAY", 15, MUTED)
	caption(292, 615, notice, 15, PINK)
	caption(292, 653, "UP / DOWN    ENTER  PLAY" if page == "main" else "ENTER  SELECT    ESC  BACK", 15, MUTED)
