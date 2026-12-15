# PsyGodot

This directory vendors the [PsyGodot SDK](https://github.com/psygames-lab/psygodot/tree/main/addons/psygodot). The game pins the SHA-256 digest of all SDK scripts and scenes in [telemetry/recorder.gd](../../telemetry/recorder.gd) and writes the same value to each session as `metadata.runtime_revision`. Godot manages local script UIDs.

Run `python tests/verify_sdk.py` to verify the shipped files. Add the path to a PsyGodot checkout to compare it as well. The Windows build runs this check before exporting. Update scripts and scenes together, review the new digest before changing the pin and rerun the [game and capture checks](../../README.md#verification). Game-specific logic belongs in [telemetry](../../telemetry/).
