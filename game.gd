extends Node2D

const Maze = preload("res://maze.gd")
const Stages = preload("res://stages.gd")
const AI = preload("res://ghost_ai.gd")
const Board = preload("res://maze_view.gd")
const Sounds = preload("res://sounds.gd")
const Recorder = preload("res://telemetry/recorder.gd")
const ORIGIN = Vector2(12, 47)
const CORNER_WINDOW := 0.42 # tiles either side of a junction
const TURN_BUFFER_TIME := 0.15
const COLORS = [Color("#ff565b"), Color("#ff9cc9"), Color("#55dbe1"), Color("#ffa451")]
const DIRECTIONS = {
	KEY_LEFT: Vector2i.LEFT, KEY_A: Vector2i.LEFT, KEY_UP: Vector2i.UP, KEY_W: Vector2i.UP,
	KEY_RIGHT: Vector2i.RIGHT, KEY_D: Vector2i.RIGHT, KEY_DOWN: Vector2i.DOWN, KEY_S: Vector2i.DOWN,
}
const WAVE = [7.0, 20.0, 7.0, 20.0, 5.0, 20.0, 5.0, INF]
const GOLD = Color("#ffdc52")
const INK = Color("#f1f2fb")
const MUTED = Color("#a4b0cb")
enum Phase { READY, PLAY, DYING, OVER, CLEAR }
enum GhostState { PEN, EXIT, ROAM, EYES, ENTER }

class Actor:
	var tile: Vector2i
	var dest: Vector2i
	var direction := Vector2i.LEFT
	var progress := 0.0
	var lane_offset := Vector2.ZERO
	var state := GhostState.ROAM
	var scared := false

	func _init(start: Vector2i) -> void:
		tile = start
		dest = start

	func reverse() -> void:
		direction = -direction
		if tile != dest:
			var old := tile
			tile = dest
			dest = old
			progress = 1.0 - progress

	func point() -> Vector2:
		var offset := Vector2(direction) * progress if tile != dest else Vector2.ZERO
		offset += lane_offset
		return Vector2(fposmod(tile.x + 0.5 + offset.x, Maze.WIDTH), tile.y + 0.5 + offset.y)

var maze: Maze
var stage := -1 # -1 selects the classic maze.
var items := {}
var item_total := 0
var freeze_left := 0.0
var double_left := 0.0
var player: Actor
var recorder: Recorder
var run_rng := RandomNumberGenerator.new()
var run_tick := 0
var pending_inputs := []
var changing_session := false
var preparing := false
var closing := false
var ghosts: Array[Actor] = []
var dots: Dictionary
var home_distance := {}
var phase := Phase.READY
var held_keys: Array[Key] = []
var turn_request := Vector2i.ZERO
var turn_time := 0.0
var score := 0
var lives := 3
var level := 1
var wave := 0
var wave_left := 7.0
var power_left := 0.0
var combo := 0
var round_time := 0.0
var life_index := 0
var heading_change_tick := -1
var phase_time := 0.0
var clock := 0.0
var paused := false
var dot_count := 0
var board := Board.new()
var sound := Sounds.new()
var font := SystemFont.new()
var bold := SystemFont.new()

func _ready() -> void:
	get_tree().auto_accept_quit = false
	get_window().close_requested.connect(close_game)
	font.font_names = PackedStringArray(["Segoe UI", "Microsoft YaHei", "Noto Sans CJK SC"])
	bold.font_names = font.font_names
	bold.font_weight = 720
	board.position = ORIGIN
	board.show_behind_parent = true
	add_child(board)
	add_child(sound)
	get_viewport().size_changed.connect(center_layout)
	get_window().focus_exited.connect(on_focus_lost)
	center_layout()
	board.hide()
	$Setup.theme = Theme.new()
	$Setup.theme.default_font = font
	var args := OS.get_cmdline_user_args()
	if "--check-video" in args:
		await $Setup.check_video_environment()
		return
	var participant := ""
	for arg in args:
		if arg.begins_with("--participant="):
			participant = arg.trim_prefix("--participant=")
	$Setup/Participant.text = participant
	$Setup/Apply.pressed.connect(prepare_study)
	sound.enabled = $Arcade.sound_on
	$Arcade.play.connect(new_game)
	$Arcade.study_tools.connect(open_study_tools)
	$Arcade.quit_game.connect(close_game)
	$Arcade.sound_changed.connect(func(enabled): sound.enabled = enabled)
	$Setup/Tools/Replay.pressed.connect(func(): open_replay($Setup.replay_path))
	$Setup/Tools/Browse.pressed.connect(func():
		$ReplayFile.current_dir = $Setup.output_folder
		$ReplayFile.popup_centered_ratio(0.8))
	$ReplayFile.file_selected.connect(open_replay)
	if "--psygodot" in args or not participant.is_empty():
		begin_recording(participant)

func open_study_tools(selected := "", message := "") -> void:
	$Arcade.notice = ""
	$Arcade.hide()
	$Setup.refresh_recordings(Recorder.output_directory(), selected, message)
	$Setup.show()
	$Setup.show_page(0)
	if message != "":
		$Setup/Hint.text = message
	$Setup/Participant.grab_focus()

func open_replay(path: String) -> void:
	var viewer := preload("res://replay/viewer.tscn").instantiate()
	viewer.theme = $Setup.theme
	add_child(viewer)
	var problem: String = viewer.open_recording(path)
	if not problem.is_empty():
		viewer.queue_free()
		$Setup/Location.text = problem
		return
	$Setup.hide()
	viewer.closed.connect(func(): $Setup.show(); $Setup/Tools/Replay.grab_focus())

func prepare_study() -> void:
	if not await $Setup.apply_settings():
		return
	$Arcade.capture_label = $Setup.applied.label
	$Setup.hide()
	$Arcade.open("main")

# Explicit unattended launches follow the same validation and start path as Play.
func begin_recording(label_text: String) -> void:
	if changing_session or closing or player != null:
		return
	open_study_tools()
	$Setup/Participant.text = label_text
	$Setup.last_subject = label_text.strip_edges()
	$Setup/Logging.button_pressed = true
	await prepare_study()
	if not $Setup.visible:
		await new_game()

func _on_interrupted(reason: String) -> void:
	# Startup failures return through begin(). A mid-game failure must stop play.
	if not changing_session:
		_return_to_menu("Interrupted · " + reason, true)

func _return_to_menu(message: String, failed := false) -> void:
	player = null
	board.hide()
	clear_movement_input()
	sound.stop()
	sound.pellet_voice.stop()
	if recorder != null:
		var raw := recorder.get_raw_events_path()
		recorder.shutdown()
		recorder.queue_free()
		recorder = null
		if not failed:
			$Arcade.notice = message
			$Arcade.open("main")
		else:
			open_study_tools(raw, message)
	else:
		$Arcade.open("main")
	queue_redraw()

func finish_run(reason: String) -> void:
	changing_session = true
	var message := ""
	if recorder != null and recorder.session_active:
		await recorder.finish(reason)
		if recorder.capture_error:
			message = "Incomplete · " + recorder.capture_error
	var failed := recorder != null and not recorder.capture_error.is_empty()
	if recorder != null and not failed:
		message = recorder.saved_message
	if reason == "completed" or failed:
		_return_to_menu(message, failed)
	changing_session = false

func close_game() -> void:
	if closing:
		return
	closing = true
	if preparing:
		recorder.cancel_lab_start()
	while changing_session:
		await get_tree().process_frame
	await finish_run("window_closed")
	get_tree().quit()

func observe(tag: String, details: Dictionary = {}) -> void:
	if changing_session or recorder == null or not recorder.session_active:
		return
	details.merge({"level": level, "lives": lives, "score": score,
		"tile_x": player.tile.x, "tile_y": player.tile.y})
	recorder.observe(tag, details)

func capture_state() -> Dictionary:
	var positions := []
	for ghost in ghosts:
		var pos := ghost.point()
		positions.append([pos.x, pos.y, ghost.state, ghost.scared, ghost.direction.x, ghost.direction.y])
	var pos := player.point()
	return {"x": pos.x, "y": pos.y, "ghosts": positions, "level": level,
		"phase": phase, "paused": paused, "power_left": power_left, "score": score,
		"lives": lives, "dx": player.direction.x, "dy": player.direction.y,
		"held_keys": held_keys.duplicate(), "tick": run_tick,
		"life_index": life_index, "heading_changed": heading_change_tick == run_tick,
		"wave": wave, "freeze_left": freeze_left, "double_left": double_left}

func load_level() -> void:
	stage = (level - 1) % (Stages.LAYOUTS.size() + 1) - 1
	maze = Maze.new(Maze.ROWS if stage < 0 else Stages.LAYOUTS[stage])
	board.maze = maze
	board.edge = Board.EDGE if stage < 0 else Stages.COLORS[stage].darkened(0.27)
	board.fill = Board.FILL if stage < 0 else board.edge.darkened(0.78)
	board.queue_redraw()
	dots = maze.collectibles()
	items.clear()
	for y in Maze.HEIGHT:
		for x in Maze.WIDTH:
			if maze.rows[y][x] == "*":
				items[Vector2i(x, y)] = true
	item_total = items.size()
	freeze_left = 0
	double_left = 0
	home_distance.clear()
	# Eyes always take a shortest legal path to the door, including through the tunnel.
	var frontier: Array[Vector2i] = [Maze.DOOR]
	home_distance[Maze.DOOR] = 0
	var i := 0
	while i < frontier.size():
		var tile := frontier[i]
		i += 1
		for d: Vector2i in Maze.ORDER:
			var next := Maze.next(tile, d)
			if maze.walkable(next) and not home_distance.has(next):
				frontier.append(next)
				home_distance[next] = home_distance[tile] + 1
	reset_round()

func center_layout() -> void:
	position = (get_viewport_rect().size - Vector2(584, 700)) * 0.5

func _reset_run(seed_value: int) -> void:
	run_rng.seed = seed_value
	run_tick = 0
	pending_inputs.clear()
	score = 0
	life_index = 0
	lives = 3
	level = 1
	load_level()

# Called on a fresh instance outside the scene tree. No menu, devices or live recorder.
func simulate_recording(playback) -> String:
	add_child(board)
	add_child(sound)
	sound.add_child(sound.pellet_voice)
	sound.enabled = false
	return playback.simulate(_reset_replay, _step_replay)

func _reset_replay(profile: Dictionary, build: String) -> Variant:
	if build != Recorder.REPLAY_BUILD or profile.state_schema != Recorder.REPLAY_BUILD or profile.input_map != Recorder.INPUT_MAP:
		return null
	if not profile.initial_state is Dictionary or profile.initial_state.get("level") != 1 or typeof(profile.seed) not in [TYPE_INT, TYPE_FLOAT]:
		return null
	_reset_run(int(profile.seed))
	return capture_state()

func _step_replay(actions: Array, delta: float, tick: int) -> Variant:
	for action in actions:
		if not action is Dictionary:
			return null
		if action.get("focus_lost") == true:
			clear_movement_input()
		elif typeof(action.get("key")) in [TYPE_INT, TYPE_FLOAT] and action.get("pressed") is bool:
			_apply_key(int(action.key) as Key, action.pressed)
		else:
			return null
	run_tick = tick
	_advance_game(delta)
	return capture_state()

func new_game() -> void:
	if changing_session:
		return
	changing_session = true
	$Setup.hide()
	$Arcade.hide()
	board.show()
	_reset_run(randi())
	$Arcade.notice = ""
	if $Setup.applied.get("enabled", false) and recorder == null:
		recorder = Recorder.new()
		add_child(recorder)
		recorder.interrupted.connect(_on_interrupted)
	if recorder != null:
		preparing = true
		var started := await recorder.begin(self, $Setup.applied)
		preparing = false
		if not started:
			_return_to_menu(recorder.start_error(), true)
			changing_session = false
			return
	changing_session = false
	# The first reset happens while input is locked and before the recorder is ready.
	observe("round_ready")
	queue_redraw()

func reset_round() -> void:
	life_index += 1
	heading_change_tick = -1
	player = Actor.new(Maze.START)
	clear_movement_input()
	ghosts.clear()
	for start: Vector2i in [Maze.DOOR, Maze.HOME, Maze.HOME + Vector2i.LEFT * 2, Maze.HOME + Vector2i.RIGHT * 2]:
		var ghost := Actor.new(start)
		if start != Maze.DOOR:
			ghost.state = GhostState.PEN
			ghost.direction = Vector2i.UP
		ghosts.append(ghost)
	phase = Phase.READY
	phase_time = 0
	paused = false
	power_left = 0
	combo = 0
	wave = 0
	wave_left = WAVE[0]
	round_time = 0
	dot_count = 0
	observe("round_ready")
	queue_redraw()

func on_focus_lost() -> void:
	if player != null:
		observe("focus_lost")
		if recorder != null and recorder.session_active and not changing_session:
			pending_inputs.append({"focus_lost": true})
	clear_movement_input()

func clear_movement_input() -> void:
	held_keys.clear()
	turn_request = Vector2i.ZERO

func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or event.echo:
		return
	if preparing and event.pressed and event.keycode in [KEY_F2, KEY_ESCAPE]:
		recorder.cancel_lab_start()
		return
	if changing_session or player == null or $Setup.visible:
		return
	var key: Key = event.keycode
	if event.pressed and key == KEY_F2:
		finish_run("completed")
		return
	if event.pressed and key in [KEY_ENTER, KEY_SPACE] and phase == Phase.OVER:
		new_game()
		return
	if not DIRECTIONS.has(key) and key not in [KEY_P, KEY_ESCAPE, KEY_SPACE, KEY_ENTER]:
		return
	if recorder != null and recorder.session_active:
		recorder.record_input("keyboard:0", OS.get_keycode_string(key), float(event.pressed))
		pending_inputs.append({"key": key, "pressed": event.pressed})
	_apply_key(key, event.pressed)

func _apply_key(key: Key, pressed: bool) -> void:
	if not pressed:
		if held_keys.has(key):
			observe("direction_key", {"key": OS.get_keycode_string(key), "pressed": false})
		held_keys.erase(key)
		if held_keys.is_empty():
			turn_request = Vector2i.ZERO
		return
	if key in [KEY_P, KEY_ESCAPE, KEY_SPACE] and phase == Phase.PLAY:
		paused = not paused
		observe("pause" if paused else "resume")
		queue_redraw()
		return
	if phase == Phase.READY and (DIRECTIONS.has(key) or key in [KEY_ENTER, KEY_SPACE]):
		phase = Phase.PLAY
		observe("round_start")
	if phase == Phase.PLAY and DIRECTIONS.has(key):
		observe("direction_key", {"key": OS.get_keycode_string(key), "pressed": true})
		held_keys.erase(key)
		held_keys.push_front(key)
		var wanted: Vector2i = DIRECTIONS[key]
		turn_request = wanted if Vector2(wanted).dot(Vector2(player.direction)) == 0 else Vector2i.ZERO
		turn_time = TURN_BUFFER_TIME

func _physics_process(delta: float) -> void:
	if preparing:
		queue_redraw()
		return
	if changing_session or player == null or phase == Phase.OVER:
		return
	run_tick += 1
	_advance_game(delta)
	if recorder != null and recorder.session_active:
		recorder.record_step(run_tick, pending_inputs, capture_state())
		pending_inputs.clear()
	if phase == Phase.OVER:
		if recorder != null:
			await finish_run("game_over")
		else:
			$Arcade.post_score(score)

func _advance_game(delta: float) -> void:
	if paused:
		return
	clock += delta
	phase_time += delta
	if phase == Phase.DYING and phase_time >= 1.0:
		if lives > 0:
			reset_round()
		else:
			phase = Phase.OVER
			observe("game_over")
	elif phase == Phase.CLEAR and phase_time >= 1.3:
		level += 1
		load_level()
	elif phase == Phase.PLAY:
		round_time += delta
		freeze_left = maxf(0, freeze_left - delta)
		double_left = maxf(0, double_left - delta)
		update_modes(delta)
		var speed := 8.0 + minf(level - 1, 5) * 0.3
		var facing_before := player.direction
		advance(player, -1, speed * delta)
		if player.direction != facing_before:
			heading_change_tick = run_tick
		turn_time -= delta
		if turn_time <= 0:
			turn_request = Vector2i.ZERO
		if phase == Phase.PLAY:
			for i in ghosts.size():
				var ghost := ghosts[i]
				var rate := speed * 0.72
				if ghost.state in [GhostState.EYES, GhostState.ENTER]:
					rate = 16.0
				elif ghost.scared or (ghost.tile.y == 14 and (ghost.tile.x < 6 or ghost.tile.x > 21)):
					rate = speed * 0.50
				if freeze_left <= 0 or ghost.state in [GhostState.EYES, GhostState.ENTER]:
					advance(ghost, i, rate * delta)
				collide(ghost)
				if phase != Phase.PLAY:
					break
	queue_redraw()

func update_modes(delta: float) -> void:
	if power_left > 0:
		power_left = maxf(0, power_left - delta)
		if power_left == 0:
			for ghost in ghosts:
				ghost.scared = false
		return
	wave_left -= delta
	if wave_left <= 0 and wave < WAVE.size() - 1:
		wave += 1
		wave_left = WAVE[wave]
		for ghost in ghosts:
			reverse_roaming(ghost)

func reverse_roaming(ghost: Actor) -> void:
	if ghost.state != GhostState.ROAM:
		return
	if ghost.tile == ghost.dest:
		var back := Maze.next(ghost.tile, -ghost.direction)
		if maze.walkable(back):
			ghost.reverse()
			ghost.dest = back
	else:
		ghost.reverse()

func advance(actor: Actor, kind: int, distance: float) -> void:
	if kind == -1:
		if held_keys.is_empty():
			return
		var wanted: Vector2i = turn_request if turn_request != Vector2i.ZERO else DIRECTIONS[held_keys[0]]
		if Vector2(wanted).dot(Vector2(actor.direction)) == 0:
			try_corner(wanted)
			if phase != Phase.PLAY:
				return
		elif actor.tile != actor.dest and wanted == -actor.direction:
			actor.reverse()
	while distance > 0.00001:
		if actor.tile == actor.dest:
			var step := Vector2i.ZERO
			if kind == -1:
				if turn_request != Vector2i.ZERO and maze.walkable(Maze.next(actor.tile, turn_request)):
					step = turn_request
					turn_request = Vector2i.ZERO
				else:
					for key in held_keys:
						var wanted: Vector2i = DIRECTIONS[key]
						if maze.walkable(Maze.next(actor.tile, wanted)):
							step = wanted
							break
			else:
				step = ghost_step(actor, kind)
			if step == Vector2i.ZERO:
				return
			actor.direction = step
			actor.dest = Maze.next(actor.tile, step)
		var moved := minf(distance, 1.0 - actor.progress)
		distance -= moved
		actor.progress += moved
		actor.lane_offset = actor.lane_offset.move_toward(Vector2.ZERO, moved)
		if actor.progress >= 0.99999:
			actor.tile = actor.dest
			actor.progress = 0
			if kind == -1:
				eat_dot()
				if phase != Phase.PLAY:
					return

func try_corner(wanted: Vector2i) -> void:
	if player.tile == player.dest or not player.lane_offset.is_zero_approx():
		return
	# Choose the nearby junction on the current edge. Keep the exact world
	# position and bleed off the sideways distance while moving down the new lane.
	var junction := player.tile
	var sideways := player.progress
	if 1.0 - player.progress <= CORNER_WINDOW:
		junction = player.dest
		sideways -= 1.0
	elif player.progress > CORNER_WINDOW or turn_request == Vector2i.ZERO:
		# Only a fresh tap can reclaim a passed junction. A still-held forward
		# key from before the turn must not pull the player back into that lane.
		return
	var exit_tile := Maze.next(junction, wanted)
	if not maze.walkable(exit_tile):
		return
	player.lane_offset = Vector2(player.direction) * sideways
	player.tile = junction
	player.dest = exit_tile
	player.direction = wanted
	player.progress = 0
	turn_request = Vector2i.ZERO
	eat_dot()

func ghost_step(ghost: Actor, kind: int) -> Vector2i:
	if ghost.state == GhostState.PEN:
		if dot_count < [0, 0, 30, 60][kind] and round_time < [0, 0, 8, 16][kind]:
			return Vector2i.ZERO
		ghost.state = GhostState.EXIT
	if ghost.state == GhostState.EYES:
		if ghost.tile == Maze.DOOR:
			ghost.state = GhostState.ENTER
		else:
			for d: Vector2i in Maze.ORDER:
				if home_distance.get(Maze.next(ghost.tile, d), 999) < home_distance[ghost.tile]:
					return d
	if ghost.state == GhostState.ENTER:
		if ghost.tile != Maze.HOME:
			return Vector2i.DOWN
		ghost.state = GhostState.EXIT
	if ghost.state == GhostState.EXIT:
		if ghost.tile.x != Maze.DOOR.x:
			return Vector2i(signi(Maze.DOOR.x - ghost.tile.x), 0)
		if ghost.tile != Maze.DOOR:
			return Vector2i.UP
		ghost.state = GhostState.ROAM
		return Vector2i.LEFT
	var target: Vector2i = AI.CORNERS[kind]
	if wave % 2 == 1:
		target = AI.chase_target(kind, ghost.tile, player.tile, player.direction, ghosts[0].tile)
	return AI.turn(maze, ghost.tile, ghost.direction, target, ghost.scared, run_rng)

func eat_dot() -> void:
	if items.erase(player.tile):
		observe("task_item", {"item": Stages.ITEMS[stage], "remaining": items.size()})
		if items.is_empty():
			match stage:
				0: score += 500
				1: freeze_left = 5.0
				2: double_left = 12.0
				3: lives += 1
			observe("task_reward", {"reward": Stages.REWARDS[stage]})
		sound.cue("reward" if items.is_empty() else "item")
	elif dots.has(player.tile):
		eat_pellet()
	else:
		return
	if dots.is_empty() and items.is_empty():
		phase = Phase.CLEAR
		observe("level_clear")
		phase_time = 0
		sound.cue("clear")

func eat_pellet() -> void:
	var power: bool = dots[player.tile]
	dots.erase(player.tile)
	dot_count += 1
	score += (50 if power else 10) * (2 if double_left > 0 else 1)
	observe("power_pellet" if power else "pellet")
	if power:
		power_left = maxf(2, 6 - (level - 1) * 0.5)
		combo = 0
		for ghost in ghosts:
			if ghost.state not in [GhostState.EYES, GhostState.ENTER]:
				ghost.scared = true
				reverse_roaming(ghost)
		sound.cue("power")
	else:
		sound.cue("dot" if dot_count % 2 == 0 else "dot2")

func collide(ghost: Actor) -> void:
	if ghost.state != GhostState.ROAM:
		return
	var a := player.point()
	var b := ghost.point()
	var dx := absf(a.x - b.x)
	if Vector2(minf(dx, Maze.WIDTH - dx), a.y - b.y).length_squared() > 0.56:
		return
	if ghost.scared:
		score += 200 << mini(combo, 3)
		combo += 1
		ghost.scared = false
		ghost.state = GhostState.EYES
		observe("ghost_captured", {"ghost": ghosts.find(ghost), "combo": combo})
		sound.cue("capture")
	else:
		lives -= 1
		phase = Phase.DYING
		observe("life_lost", {"ghost": ghosts.find(ghost)})
		phase_time = 0
		sound.cue("death")

func label(at: Vector2, value: String, size: int, color: Color, heavy := false) -> void:
	draw_string(bold if heavy else font, at, value, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)

func ghost_icon(at: Vector2, radius: float, tint: Color, face: Vector2i, eyes_only := false, scared := false) -> void:
	if not eyes_only:
		var body := PackedVector2Array()
		for i in 21:
			var angle := PI + PI * i / 20.0
			body.append(at + radius * Vector2(cos(angle), sin(angle)))
		for i in 7:
			body.append(at + radius * Vector2(1.0 - i / 3.0, 0.96 if i % 2 == 0 else 0.64))
		draw_colored_polygon(body, tint)
	for x: float in [-0.39, 0.39]:
		var eye := at + radius * Vector2(x, -0.15)
		draw_circle(eye, radius * (0.13 if scared else 0.29), Color.WHITE, true, -1, true)
		if not scared:
			draw_circle(eye + Vector2(face) * radius * 0.14, radius * 0.14, Color("#203487"), true, -1, true)
	if scared:
		var mouth := PackedVector2Array()
		for i in 5:
			mouth.append(at + radius * Vector2(-0.55 + i * 0.275, 0.4 if i % 2 == 0 else 0.24))
		draw_polyline(mouth, Color.WHITE, 1.4, true)

func pac_icon(at: Vector2, radius: float, angle: float, opening: float) -> void:
	var shape := PackedVector2Array([at])
	for i in 33:
		var theta := angle + opening + (TAU - 2 * opening) * i / 32.0
		shape.append(at + radius * Vector2(cos(theta), sin(theta)))
	draw_colored_polygon(shape, GOLD)

func item_icon(at: Vector2) -> void:
	var color: Color = Stages.COLORS[stage]
	draw_circle(at, 9.5, color.darkened(0.82), true, -1, true)
	match stage:
		0:
			draw_arc(at + Vector2(-3, -2), 3.2, 0, TAU, 20, color, 2, true)
			draw_line(at, at + Vector2(6, 6), color, 2, true)
			draw_line(at + Vector2(3, 3), at + Vector2(5, 1), color, 2, true)
		1:
			draw_colored_polygon(PackedVector2Array([at + Vector2(0, -8), at + Vector2(6, -1), at + Vector2(0, 8), at + Vector2(-6, -1)]), color)
			draw_line(at + Vector2(-5, -1), at + Vector2(5, -1), color.darkened(0.4), 1.5)
		2:
			draw_rect(Rect2(at + Vector2(-5, -6), Vector2(10, 13)), color, false, 1.7)
			draw_rect(Rect2(at + Vector2(-2, -8), Vector2(4, 2)), color)
			draw_rect(Rect2(at + Vector2(-3, 0), Vector2(6, 5)), color)
		3:
			var star := PackedVector2Array()
			for i in 10:
				star.append(at + Vector2.UP.rotated(i * PI / 5) * (8 if i % 2 == 0 else 3.5))
			draw_colored_polygon(star, color)

func _draw() -> void:
	if player == null:
		return
	if not changing_session and recorder != null and recorder.session_active:
		var badge := "REC" if recorder.equipment.get("record", false) else "LOG"
		if recorder.capture_warning:
			badge = "LOG ERROR" if recorder.capture_warning == "write_failed" else "DATA LOSS"
		label(Vector2(12, 34), badge, 18, Color("#ff6998"), true)
	elif recorder == null and $Arcade.active != "":
		label(Vector2(12, 34), $Arcade.active, 18, Color("#54f5ff"), true)
	else:
		label(Vector2(12, 34), "得分", 19, MUTED)
	label(Vector2(65, 35), "%06d" % score, 30, INK, true)
	label(Vector2(242, 34), "生命", 19, MUTED)
	for i in mini(lives, 4):
		pac_icon(Vector2(304 + i * 22, 26), 8, 0, 0.59)
	if lives > 4:
		label(Vector2(388, 33), "+%d" % (lives - 4), 16, GOLD)
	label(Vector2(459, 34), "关卡", 19, MUTED)
	label(Vector2(519, 35), "%02d" % level, 27, GOLD, true)
	for tile: Vector2i in dots:
		var at := ORIGIN + (Vector2(tile) + Vector2(0.5, 0.5)) * Board.CELL
		if dots[tile]:
			draw_circle(at, 5.4 + 0.9 * sin(clock * 6), Color("#ffe1bb"), true, -1, true)
		else:
			draw_circle(at, 2, Color("#efc6a8"))
	for tile: Vector2i in items:
		item_icon(ORIGIN + (Vector2(tile) + Vector2(0.5, 0.5)) * Board.CELL)
	for i in ghosts.size():
		var ghost := ghosts[i]
		var tint: Color = COLORS[i]
		if ghost.scared:
			tint = Color("#686fc0") if power_left < 2 and int(clock * 7) % 2 == 0 else Color("#354ef4")
		elif freeze_left > 0:
			tint = Color("#acdeff")
		var pos := ORIGIN + ghost.point() * Board.CELL
		ghost_icon(pos, 11.8, tint, ghost.direction, ghost.state in [GhostState.EYES, GhostState.ENTER], ghost.scared)
	var openness := 0.14 + 0.61 * absf(sin(clock * 11)) if player.tile != player.dest and not held_keys.is_empty() else 0.58
	if phase == Phase.DYING:
		openness = lerpf(0.3, PI - 0.01, minf(1.0, phase_time))
	pac_icon(ORIGIN + player.point() * Board.CELL, 12, Vector2(player.direction).angle(), openness)
	var status := ""
	if preparing:
		status = recorder.start_status()
	elif paused:
		status = "已暂停"
	elif phase == Phase.READY:
		status = "READY!" if stage < 0 else Stages.TITLES[stage]
	elif phase == Phase.CLEAR:
		status = "过关！"
	elif phase == Phase.OVER:
		status = "GAME OVER"
	if status != "":
		var center := ORIGIN + Vector2(280, 350)
		var width := bold.get_string_size(status, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
		draw_rect(Rect2(center - Vector2(width/2 + 6, 11), Vector2(width + 12, 22)), Color("#090b12"))
		label(center + Vector2(-width / 2, 7), status, 18, GOLD, true)
	var hint := "方向键 / WASD 移动    ·    空格暂停    ·    F2 结束并返回"
	if phase == Phase.READY:
		hint = "按住方向键 / WASD 开始移动，松开即停    ·    F2 返回"
	if stage >= 0:
		if not items.is_empty():
			hint = "%s %d/%d  ·  集齐获得%s" % [Stages.ITEMS[stage], item_total - items.size(), item_total, Stages.REWARDS[stage]]
		elif freeze_left > 0:
			hint = "冰晶已集齐  ·  幽灵冻结 %d 秒" % ceili(freeze_left)
		elif double_left > 0:
			hint = "电池已集齐  ·  双倍豆分 %d 秒" % ceili(double_left)
		elif stage in [1, 2]:
			hint = "任务已完成  ·  吃完剩余豆子过关"
		else:
			hint = "任务已完成  ·  %s" % Stages.REWARDS[stage]
	if paused:
		hint = "按空格或 P  继续游戏    ·    F2 结束并返回"
	elif phase == Phase.OVER:
		hint = "按回车或空格重新开局    ·    F2 返回"
	if preparing:
		hint = "F2 / Esc   ·   Cancel and return to Study Tools"
	draw_string(font, Vector2(12, 691), hint, HORIZONTAL_ALIGNMENT_CENTER, 560, 16, MUTED)
