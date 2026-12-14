extends SceneTree
## A local port that accepts TCP but never completes a WebSocket handshake.

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var silent := TCPServer.new()
	if silent.listen(0, "127.0.0.1") != OK:
		quit(1)
		return
	var game = preload("res://game.tscn").instantiate()
	root.add_child(game)
	var setup = game.get_node("Setup")
	game.open_study_tools()
	setup.get_node("Participant").text = "startup-QA"
	setup.subject_changed("startup-QA")
	setup.get_node("OBS").button_pressed = true
	setup.get_node("Lab/Token").text = "test-only"
	setup.get_node("Lab/Access/External").button_pressed = true
	setup.get_node("Lab/Access/Port").text = str(silent.get_local_port())
	for cancel in [true, false]:
		setup.get_node("Apply").pressed.emit()
		game.get_node("Arcade").play.emit()
		var connect_by := Time.get_ticks_msec() + 2000
		while game.changing_session and not silent.is_connection_available() and Time.get_ticks_msec() < connect_by:
			await process_frame
		if not game.changing_session or not silent.is_connection_available():
			printerr("Expected pending video connection")
			quit(1)
			return
		var connection := silent.take_connection()
		if cancel:
			var f2 := InputEventKey.new()
			f2.keycode = KEY_F2
			f2.pressed = true
			game._unhandled_key_input(f2)
		var deadline := Time.get_ticks_msec() + (800 if cancel else 4500)
		while game.changing_session and Time.get_ticks_msec() < deadline:
			await process_frame
		connection.disconnect_from_host()
		var hint: String = setup.get_node("Hint").text
		print("Startup feedback: ", hint)
		if game.changing_session or game.recorder != null or not setup.visible or not setup.get_node("OBS").button_pressed or not (("cancel" if cancel else "PsyBridge") in hint):
			printerr("Recording startup did not return to settings")
			quit(1)
			return
	silent.stop()
	# Retry with no listener at the same port, as when launching from the editor.
	setup.get_node("Apply").pressed.emit()
	var start := Time.get_ticks_msec()
	await game.new_game()
	var elapsed := Time.get_ticks_msec() - start
	print("No service: ", elapsed, " ms · ", setup.get_node("Hint").text)
	if elapsed > 4500 or not setup.visible or game.recorder != null or not "PsyBridge" in setup.get_node("Hint").text:
		quit(1)
		return
	setup.use_behavior_only()
	setup.get_node("Apply").pressed.emit()
	await game.new_game()
	if game.recorder == null or not game.recorder.session_active or not game.recorder.equipment.is_empty():
		quit(1)
		return
	await game.finish_run("completed")
	print("PASS: cancel, stalled bridge, behavior-only retry")
	quit(0)
