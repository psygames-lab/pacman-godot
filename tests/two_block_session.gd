extends SceneTree
## Exercise Pacman input, the pause boundary, F2 shutdown and replay on one session.
var game

func _initialize() -> void:
	call_deferred("run")

func key(code: Key, down := true) -> void:
	var input := InputEventKey.new()
	input.keycode = code
	input.pressed = down
	game._unhandled_key_input(input)

func play_until(score: int) -> bool:
	key(KEY_LEFT)
	var deadline := Time.get_ticks_msec() + 4000
	while game.score < score and Time.get_ticks_msec() < deadline:
		# Automated input must resume after a desktop focus change clears held keys.
		if game.held_keys.is_empty():
			key(KEY_LEFT)
		await process_frame
	key(KEY_LEFT, false)
	return game.score == score

func run() -> void:
	game = preload("res://game.tscn").instantiate()
	root.add_child(game)
	var menu = game.get_node("Arcade")
	menu.study_tools.emit()
	game.get_node("Setup/Blocks").button_pressed = true
	var setup = game.get_node("Setup")
	setup.get_node("Participant").text = "two-block-QA"
	setup.get_node("Participant").text_changed.emit("two-block-QA")
	if not setup.get_node("Logging").button_pressed or setup.get_node("OBS").button_pressed:
		printerr("Sub ID should enable behavior logging without video")
		quit(1)
		return
	if setup.get_node("Mode").selected == 0:
		setup.get_node("Lab/Token").clear()
		if setup.get_node("Lab").visible:
			printerr("Behavior logging must not require a pairing code")
			quit(1)
			return
		setup.get_node("OBS").button_pressed = true
		if not setup.get_node("Lab").visible or setup.get_node("Lab/Token").visible:
			printerr("Automatic video setup must not ask for a key")
			quit(1)
			return
		setup.get_node("Lab/Actions/LogOnly").pressed.emit()
		if setup.get_node("Lab").visible or not setup.equipment().is_empty():
			printerr("Behavior only must clear device requirements")
			quit(1)
			return
	if "--auto-mock" in OS.get_cmdline_user_args():
		var mode = setup.get_node("Mode")
		mode.select(1)
		mode.item_selected.emit(1)
		var deadline := Time.get_ticks_msec() + 10000
		while setup.get_node("Apply").disabled and Time.get_ticks_msec() < deadline:
			await process_frame
		print(setup.get_node("Lab/Status").text)
		if not setup.verified or setup.external() or setup.get_node("Lab/Token").visible or setup.equipment().token.is_empty():
			quit(1)
			return
		setup.get_node("Markers/Test/Code").text = "88"
		await setup.check_devices(true)
		if not setup.get_node("Markers/Result").text.begins_with("Mock · simulated code 88"):
			quit(1)
			return
	if "--test-mapping" in OS.get_cmdline_user_args():
		await setup.check_devices(false)
		print(setup.get_node("Lab/Status").text)
		if not setup.get_node("Lab/Status").text.begins_with("PsyBridge connected"):
			quit(1)
			return
		setup.show_page(1)
		var markers = setup.get_node("Markers")
		for invalid in ["0", "241", "11", "256", "abc"]:
			markers.fields.round_start.text = invalid
			if not markers.read_config().is_empty():
				quit(1)
				return
		markers.fields.round_start.text = "1"
		markers.get_node("Test/Code").text = "88"
		await setup.check_devices(true)
		print(markers.get_node("Result").text)
		if not "88" in markers.get_node("Result").text:
			quit(1)
			return
	game.get_node("Setup/Apply").pressed.emit()
	if game.recorder != null or game.player != null or not menu.visible or menu.capture_label.is_empty():
		printerr("Study setup must return to the menu without starting a session")
		quit(1)
		return
	menu.play.emit()
	while game.changing_session:
		await process_frame
	if game.recorder == null:
		printerr(game.get_node("Setup/Location").text)
		quit(1)
		return
	var path: String = game.recorder.get_raw_events_path()
	var sid: String = game.recorder.get_session_file_stem()
	key(KEY_SPACE)
	key(KEY_SPACE, false)
	var ok: bool = await play_until(30)
	key(KEY_P)
	key(KEY_P, false)
	await create_timer(0.35).timeout
	key(KEY_P)
	key(KEY_P, false)
	ok = await play_until(60) and ok
	key(KEY_F2)
	while game.changing_session:
		await process_frame
	var replay = preload("res://replay/recording.gd").new()
	ok = ok and menu.visible and not setup.visible and replay.load_file(path).is_empty()
	ok = ok and "CONFIGURED" in menu.rows.get_child(3).text
	ok = ok and setup.get_node("Logging").button_pressed and not setup.get_node("OBS").button_pressed
	menu.study_tools.emit()
	ok = ok and setup.replay_path == path
	ok = ok and replay.manifest.recording.complete and not replay.frames.is_empty()
	if ok:
		setup.show_page(2)
		game.get_node("Setup/Tools/Replay").pressed.emit()
		ok = not game.get_node("Setup").visible
		if ok:
			var viewer = game.get_child(-1)
			ok = viewer.data.manifest.session_id == sid
			viewer.get_node("Simulation").button_pressed = true
			print(viewer.get_node("Result").text)
			ok = ok and viewer.get_node("Result").text.begins_with("Verified")
			viewer.seek(replay.frames[-1])
			ok = ok and viewer.playback.state.score == game.score
			viewer.seek(0)
			ok = ok and viewer.overlay.inputs.is_empty()
			var left: int = replay.rows.find_custom(func(row): return row.event_tag == "input_raw" and row.payload.control == "Left")
			viewer.seek(left)
			ok = ok and left >= 0 and viewer.overlay.inputs["keyboard:0"].Left == 1
			viewer.get_node("Simulation").button_pressed = false
			# Corrupt only the in-memory copy. The first affected tick must be reported.
			var first: int = viewer.data.rows.find_custom(func(row): return row.event_tag == "input_step" and not row.payload.actions.is_empty())
			var tick := int(viewer.data.rows[first].payload.tick)
			viewer.data.rows[first].payload.actions.clear()
			viewer.get_node("Simulation").button_pressed = true
			ok = ok and not viewer.get_node("Simulation").button_pressed
			ok = ok and viewer.get_node("Result").text.begins_with("Divergence at tick %d" % tick)
			viewer.seek(replay.frames[-1])
			ok = ok and viewer.playback.state.score == game.score
			viewer.transport.get_node("Close").pressed.emit()
			setup.show_page(0)
			setup.get_node("Participant").clear()
			setup.get_node("Participant").text_changed.emit("")
			setup.get_node("Apply").pressed.emit()
			ok = ok and menu.rows.get_child(3).text == "STUDY TOOLS"
			menu.play.emit()
			ok = ok and game.player != null and game.recorder == null
			key(KEY_F2)
	if ok:
		print("CHECK_SESSION ", sid)
	else:
		printerr("Two-block session failed: ", path)
	await create_timer(0.2).timeout # Allow the last audio playback to drain.
	quit(0 if ok else 1)
