# PsyGodot

The base SDK comes from [PsyGodot 940e45b](https://github.com/psygames-lab/psygodot/tree/940e45b4e331c955f94797411e20d8e11f441acd/addons/psygodot). This snapshot includes local replay draft 1 and recording startup changes to `psych_runtime.gd` and `bridge_client.gd` and adds `managed_bridge.gd`, `replay.gd`, `input_overlay.gd` and `replay_controls.gd`. The local `study1` revision includes the `study_*` scripts and `study_panel.tscn` for setup, marker checks, capture and history. It uses the current managed launcher for both Python and the bundled Windows service. Godot manages the local script UIDs.

Keep game-specific rules, replay metadata and the panel theme in [telemetry](../../telemetry/). Update the SDK scripts together, change `SDK_REVISION` in `telemetry/recorder.gd` and rerun the [game and capture checks](../../README.md#verification).
