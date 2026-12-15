extends "res://addons/psygodot/study_session.gd"

const MarkerMap = preload("res://telemetry/marker_map.gd")
const SDK_REVISION = "sha256:c3848d3941837dfca75e10d41f09cc935c7f0d0689a1491811c98bcf65bfe4f6"
const GAME_ID = "pacman-godot"
const REPLAY_BUILD = GAME_ID + "/2"
const INPUT_MAP = GAME_ID + "/1"

static func output_directory() -> String:
	var game_dir := OS.get_executable_path().get_base_dir() if OS.has_feature("template") else ProjectSettings.globalize_path("res://")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output-dir="):
			var path := arg.trim_prefix("--output-dir=").strip_edges()
			if not path.is_empty():
				if path.is_absolute_path():
					return ProjectSettings.globalize_path(path).simplify_path()
				return game_dir.path_join(path).simplify_path()
	return game_dir.path_join("output").simplify_path()

func save_catalog(folder: String, config: Dictionary) -> bool:
	return MarkerMap.snapshot(folder, config)

func begin(game, settings: Dictionary) -> bool:
	var config := {
		"game_name": GAME_ID, "build_version": REPLAY_BUILD, "study_id": GAME_ID,
		"output_dir": output_directory(),
		"metadata": {
			"engine": "godot", "edition": "Godot", "replay_version": 2, "sample_interval_ticks": 1,
			"replay": {"version": "draft-1", "state_schema": REPLAY_BUILD, "input_map": INPUT_MAP,
				"seed": game.run_rng.seed, "step_usec": 1e6 / Engine.physics_ticks_per_second,
				"initial_state": {"level": 1}},
			"maze_layouts": [game.Maze.ROWS] + game.Stages.LAYOUTS,
			"runtime_revision": SDK_REVISION,
			"physics_ticks_per_second": Engine.physics_ticks_per_second}
	}
	if not await start_study(config, settings):
		return false
	print(GAME_ID, " session: ", get_output_dir())
	return true
