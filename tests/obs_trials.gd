extends SceneTree
## Run in a real window, with the same scene in OBS for both conditions.
var game
var last_frame_us := 0
var intervals: Array[int] = []
var measuring := false

func _initialize() -> void:
	call_deferred("run")

func _process(_delta: float) -> bool:
	var now := Time.get_ticks_usec()
	if measuring and game.phase == game.Phase.PLAY and not game.paused and last_frame_us:
		intervals.append(now - last_frame_us)
	last_frame_us = now
	return false

func press(key: Key, down := true) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.pressed = down
	game._unhandled_key_input(event)

func run() -> void:
	game = preload("res://game.tscn").instantiate()
	root.add_child(game)
	await create_timer(0.8).timeout
	for trial in 2:
		if trial == 0:
			game.begin_recording("OBS-QA")
		else:
			press(KEY_ENTER)
		while game.changing_session:
			await process_frame
		if game.recorder == null or not game.recorder.session_active:
			printerr(game.get_node("Setup/Location").text)
			quit(1)
			return
		var dir: String = game.recorder.get_output_dir()
		intervals.clear()
		measuring = true
		var started := Time.get_ticks_msec()
		var checked := false
		while game.phase != game.Phase.OVER:
			if game.recorder == null:
				printerr(game.get_node("Setup/Location").text)
				quit(1)
				return
			if game.phase == game.Phase.READY:
				press(KEY_LEFT)
			if not checked and Time.get_ticks_msec() - started >= 2500:
				checked = true
				if game.recorder != null:
					await game.recorder.sync_pulse("validation")
			if Time.get_ticks_msec() - started > 180000:
				printerr("Timed out waiting for game over")
				quit(2)
				return
			await process_frame
		measuring = false
		while game.changing_session:
			await process_frame
		if game.recorder == null:
			quit(1)
			return
		var file := FileAccess.open(dir.path_join("frame_intervals_us.json"), FileAccess.WRITE)
		file.store_string(JSON.stringify(intervals))
		file.close()
		print("Completed trial ", trial + 1, " ", dir, " frames=", intervals.size())
	quit()
