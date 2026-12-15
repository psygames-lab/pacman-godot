extends "res://addons/psygodot/study_panel.gd"

const Recorder = preload("res://telemetry/recorder.gd")

func launch_options() -> PackedStringArray:
	return OS.get_cmdline_user_args()

func _ready() -> void:
	game_name = Recorder.GAME_ID
	defaults = Recorder.MarkerMap.Defaults.data
	output_folder = Recorder.output_directory()
	var windows := OS.get_name() == "Windows"
	var base := "res://../../../" if ProjectSettings.globalize_path("res://").contains("/godotgames/games/") else "res://../"
	var local := ProjectSettings.globalize_path(base + ".local/fwenv/").path_join("Scripts/python.exe" if windows else "bin/python")
	if not OS.has_feature("template") and FileAccess.file_exists(local):
		controller.python_path = local
	super()
	$Tools/Replay.show()
	$Tools/Browse.show()
	$Brand.add_theme_color_override("font_color", Color(1, 0.86, 0.32))
	$Tabs.add_theme_color_override("font_selected_color", Color(1, 0.86, 0.32))
	for node in [$ParticipantLabel, $ModeLabel, $Recordings, $Location, $Markers/Reserved]:
		node.add_theme_color_override("font_color", Color(0.71, 0.77, 0.87))
	for node in [$Lab/Status, $Lab/Actions/LogOnly, $Markers/Driver]:
		node.add_theme_color_override("font_color", Color(0.45, 0.94, 0.88))
	$Hint.add_theme_color_override("font_color", Color(0.56, 0.68, 0.9))
	for input in $Markers.fields.values():
		input.add_theme_color_override("font_color", Color("#70f5c7"))
	var field := StyleBoxFlat.new()
	field.bg_color = Color("#1c2940")
	field.set_corner_radius_all(6)
	field.set_content_margin_all(8)
	for control in [$Participant, $Lab/Token, $Lab/Access/Port, $SerialPort, $Lab/Actions/LogOnly, $Lab/Actions/Check, $Lab/Actions/Advanced, $Markers/Test/Code, $Markers/Test/Send, $Mode, $Tools/Log, $History, $Tools/Replay, $Tools/Folder, $Tools/Video, $Tools/Browse]:
		control.add_theme_stylebox_override("normal", field)
	resized.connect(func(): position.y = roundf((700 - size.y) / 2.0))
	for state in ["normal", "hover", "pressed"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color("#ffda51") if state == "normal" else Color("#ffe999")
		style.set_corner_radius_all(6)
		$Apply.add_theme_stylebox_override(state, style)
		$Apply.add_theme_color_override("font_" + ("" if state == "normal" else state + "_") + "color", Color("#101626"))
	$Apply.add_theme_color_override("font_focus_color", Color("#101626"))

func _draw() -> void:
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color("#111827")
	panel.set_corner_radius_all(16)
	panel.set_border_width_all(1)
	panel.border_color = Color("#303c54")
	draw_style_box(panel, Rect2(Vector2(-28, -26), size + Vector2(56, 52)))
	for i in 8:
		draw_circle(Vector2(size.x - 8 - i * 17, 44), 6 if i == 0 else 2.5, Color("#ffda51"))

# Exercise the same managed service and authenticated hello as Study Tools.
func check_video_environment() -> void:
	$Logging.set_pressed_no_signal(true)
	$OBS.set_pressed_no_signal(true)
	$Lab/Access/External.set_pressed_no_signal(false)
	$Mode.select(0)
	_configure()
	await check_devices(false)
	print("VIDEO CHECK ", "PASSED" if verified else "FAILED", " - ", $Lab/Status.text)
	get_tree().quit(0 if verified else 1)
