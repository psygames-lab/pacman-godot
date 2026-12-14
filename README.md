# Pacman

[简体中文](README.zh-CN.md) · [Godot project](project.godot) · [Event catalog](telemetry/event_catalog.json) · [SDK version](addons/psygodot/UPSTREAM.md)

## Play

Open `project.godot` in Godot 4.6.2, press **F5**, then press **Enter** on **Play**. Guest play needs no profile, lab software or recording. Navigate with the arrow keys and Enter or click a menu item. Press **Esc** to go back.

- **Players → New Player** saves three initials (A–Z) locally. Choose a saved player or switch to **Guest** at any time from the main menu.
- **High Scores** shows the five best local players. A completed game updates the selected player's personal best. Guest play, early exits and research sessions do not change rankings.
- **Options** controls game sounds. **Study Tools** is a separate main menu entry. **F2** ends the current game and returns to the arcade menu.

The last selected player, scores and sound setting live in `user://arcade.cfg`. Research recordings use a separate participant code. The game never copies arcade initials into the study form. The menu uses English and the in-game prompts and replay controls use Chinese.

## Study Tools integration

The [PsyGodot panel](addons/psygodot/study_panel.tscn) owns settings, device checks, marker editing and session history. [The game adapter](telemetry/setup.gd) supplies the arcade theme, output path, launch options and video check entry point. [The recorder](telemetry/recorder.gd) adds replay metadata and HED snapshots to the SDK session. Only the game decides when a round starts or a pause takes effect. The SDK handles the optional block split and emits each reported event once.

## Try a two-block session

1. At startup, logging and video are off. Obtain consent, open **Study Tools** on the main menu and enter a pseudonymous **Sub ID**. This enables **Gameplay log**. On a fresh launch, **Video via OBS** stays off and **Marker output** stays at **None**. No pairing code or external software is needed for behavioral data.
2. Enable **Start a new block after each pause** for this test and select **Done**. The green **STUDY TOOLS · CONFIGURED** button and **BEHAVIOR ONLY** caption confirm your settings. The indicator clears when you disable logging or clear the code and select **Done**.
3. Press **Play**. Capture starts automatically. The HUD shows **LOG** for behavioral data or **REC** for video capture. Press **Space**, move, press **P** to rest and **P** to resume. Move again and press **F2**.
4. The arcade menu confirms the save. The switches stay set for the next game in this launch. Clear **Sub ID** or turn off **Gameplay log** in Study Tools to stop future capture. Restarting the app clears the code and both switches.
5. Open **Study Tools** and select a session under **Sessions**. **Replay** shows recorded positions, **View log** opens a readable summary and **Open files** shows the raw files.

The first movement or start key opens block 1. During the break, the clock and frame sampling continue while the game stays still. Resuming opens block 2 in the same session. After game over, **Enter** or **Space** starts a new session.

## Connect PsyBridge

The commands below assume this checkout lives at `godotgames/games/pacman` with `psybridge`, `psyspec` and `psygodot` beside `godotgames`. For a standalone clone, use `git clone https://github.com/psygames-lab/pacman.git godotgames/games/pacman` from the lab workspace. Ordinary play and behavior capture work from any folder.

**Gameplay log** works directly in Godot. For device support, install PsyBridge once with Python 3.11+ from the game folder.

```sh
python -m pip install -e "../../../psybridge[devices]" -r ../../../psyspec/requirements.txt
```

Press **F5**, open **Study Tools** and enter a Sub ID. Select **Mock markers** to try the entire marker path without equipment. Turning on video or selecting a marker output starts a private local PsyBridge and checks readiness. Godot uses `PSYBRIDGE_PYTHON` if set, then the workspace's `.local/fwenv` interpreter if available, then system Python. Use an absolute interpreter path for a separate virtual environment.

- **Video via OBS** queries OBS recording status. On Windows the managed service can launch the existing portable OBS in `%LOCALAPPDATA%/PsyGodotCapture/obs` and read its enabled WebSocket configuration locally. For a standard installation, start OBS, enable WebSocket and set `PSY_OBS_PASSWORD` before launching Godot if needed. Install `obsws-python` in the actual Bridge virtual environment. Python isolated mode ignores per-user packages. Click **Recheck** after correcting a problem.
- **Serial** requires an explicit port, for example `COM3`. The check verifies that the port is listed. Verify physical receipt separately.
- **Done** applies settings. **Play** starts the session. **F2** or **Esc** cancels preparation. **Behavior only** retains the Sub ID and log, disables video and markers and stops a game-managed service.
- **Advanced → Use external PsyBridge** is for an existing local service. Enter its loopback port and access key, then **Recheck**. This service remains under operator control. [run_lab.py](run_lab.py) still works and supplies its own port and temporary credentials automatically.

## Windows video release

See [video setup](VIDEO.md) for target machines. Build from this folder with the sibling PsyBridge checkout, Godot 4.6.2 Windows export templates and a fresh Python 3.11+ virtual environment. Set `GODOT_PATH` if Godot is outside PATH.

```powershell
python -m pip install "../../../psybridge[devices]" "pyinstaller>=6,<7"
python build_windows.py
```

The script stages the game with a standalone PsyBridge and runs the exported executable with `--headless -- --check-video`. This checks the output folder, starts the bundled helper and requests authenticated OBS status. A failure blocks creation of a new `builds/Pacman-Windows.zip`. A direct Godot export skips packaging and validation. The release uses the bundled helper even if a development interpreter exists.

On each target PC repeat **Study Tools → Video via OBS → Recheck**. A successful probe confirms connectivity and idle status on that machine only. Verify the scene and audio separately.

## Event markers

1. In **Study**, choose the intended marker output. Open **Event markers** to edit the ten event numbers. Assign unique integers from 1 to 255, excluding the sync codes 241–243. **Restore defaults** resets the table. Changes last until you exit.
2. Enter a **Test code** and click **Send test marker**. This sends one code in a separate `test_pacman_*` Bridge session without the Sub ID, video or a game recording. Mock simulates the send. Confirm LSL and serial markers on the receiver. For LSL connect to the test stream within 15 seconds, then connect again when the actual session starts.
3. Select **Done → Play**. With the default table, a short two-block run without special pickups or deaths should produce **241 → 10 → 11 → 12 → 242**. The test code is excluded.
4. Custom sessions include `marker_config.json`, `mapping.json` and `events.json` in the session folder. Use its `marker_config.json` for PsySpec checks and its `mapping.json` for HED conversion. The repository defaults stay unchanged.

### Driver options

| Setup selection | External Bridge options | What to check |
| --- | --- | --- |
| Mock markers | `--driver mock` | Inspect requests and receipts locally. |
| LSL | `--driver lsl` | Connect a receiver to the PsyGames marker stream within 15 seconds of starting. The source ID is the session ID. |
| Serial loopback | `--driver loop` | Test the serial path in software. |
| Serial | `--driver serial --serial-port COM3` | Substitute your port and verify codes at the receiver. |
| Video via OBS, no markers | `--obs` | Configure the scene and WebSocket in a running OBS instance. Set `PSY_OBS_PASSWORD` in the Bridge environment if needed. |

Automatic mode enables OBS support when you select video. For an external service, add `--obs` to its launch command. Successful video capture produces `output/bridge/<session_id>/gameplay.*`. Choose **Video folder** in Study Tools to open the matching Bridge folder. Check custom Bridge output locations separately. Bridge manages OBS. The old per-game capture helper, `bench.html` and `media.json` are no longer generated. A lost Bridge connection stops play and returns to setup. Review the interrupted session before using its data.

For unattended launches the command-line flags select capture explicitly. For behavior recording use `godot --path . -- --psygodot --participant=P001 --study-blocks`. Add `--driver=mock` with a paired Bridge, or use `--obs` alone for OBS only. Other options include `--port=18761` and `--output-dir=pilot`. Relative output paths start at the project folder or the exported executable's folder.

## Session files and replay

The list shows participant code, local start time and recording mode. The folder name beginning with `gd_` is a stable session ID shared by the SDK, PsyBridge and analysis tools. **Browse** opens a raw JSONL from another location. Keep its manifest alongside it. **Gameplay log** saves events and the movement trace for replay. Video requires OBS recording via PsyBridge.

| Location | Contents |
| --- | --- |
| `output/Pacman_<local_date>_<time>_<sub_id>_<suffix>.log` | Readable summary with event counts, video status and paths to the original files. Use a study code, as it appears in the filename. |
| `output/<session_id>/` | PsyGodot raw events, manifest, and marker requests for marker runs. Check `recording.complete`, dropped counts and any `transport.status`. |
| `output/bridge/<session_id>/` | With the command above, PsyBridge writes `bridge.json` and `markers.jsonl`. Match records by session ID. |
| Beside the raw file | Replay saves point and interval annotations in `*_annotations/` and exports `*_features.tsv` keyed by event ID. |

Open **Study Tools → Sessions → Replay**. The keyboard follows the timeline in either direction. **Simulate input** reruns a compatible recording in an isolated instance using its original seed and ordered inputs. **Verified** means the recorded fields agreed on every sampled tick. A mismatch shows the first differing tick and keeps the original timeline. Older sessions still show any available states and directional key events. No video, pairing or device is required for replay.

Catalog 1.2.0 keeps `input_raw` and `input_step` in JSONL for replay. They produce no additional EEG markers or HED events. Increment `REPLAY_BUILD` in `telemetry/recorder.gd` for incompatible changes to game rules, input mappings or state fields.

Replay uses recorded positions on the session clock. Scrub, step through samples or jump to events at 0.25× to 2× speed. Frame samples normally run at 60 Hz. Distances are in tiles. Ghost arrays use red, pink, cyan and orange order, each with `[x, y, state, scared, dx, dy]`. Nearest threat distance includes the tunnel shortcut and ignores walls. A software timestamp alone cannot establish the physical onset of a stimulus or its arrival at an EEG recorder.

| Event | Code |
| --- | --- |
| Session sync pulses at start and end | 241, 242 |
| Round start, pause, resume | 10, 11, 12 |
| Power pellet, ghost captured, life lost | 20, 21, 22 |
| Task item, task reward | 30, 31 |
| Level clear, game over | 40, 41 |

Regular pellets are behavioral events only. Catalog 1.1.0 adds block boundaries, breaks and sync pulses to HED export. The SDK handles sync pulses separately from the game's marker rules.

## Gameplay

Hold the arrow keys or WASD to move. Release to stop. Reverse immediately or buffer turns near junctions. **P**, **Esc** or **Space** pauses and resumes. Clear the maze and collect all task items to advance. Progress within a level survives a lost life. Scores and lives carry across levels.

The first maze has 240 regular pellets (10 points each) and four power pellets (50 each). Consecutive ghost captures during one power effect award 200, 400, 800 and 1,600 points. Levels 2–5 add keys (+500 points), crystals (freeze ghosts for 5 seconds), batteries (double pellet points for 12 seconds) and stars (+1 life). Level 6 starts the cycle again. Targeting and junction rules follow Jamey Pittman's [The Pac-Man Dossier](https://pacman.holenet.info/).

## Verification

Use the environment above. Set `GODOT_PATH` for the Python test if `godot` is outside PATH. The test starts its own temporary mock service, checks behavior and mock runs with PsySpec, and verifies replay, break positions, marker order, an isolated test send and a custom mapping.

```sh
godot --headless --path . --script tests/check_game.gd
godot --headless --path . --script tests/check_replay.gd
godot --headless --path . --script tests/check_startup.gd -- --output-dir=user://startup_tests
python tests/verify_two_blocks.py
python ../../../psygodot/analysis/generate_catalog.py telemetry/event_catalog.json --markers telemetry/marker_config.json --hed-dir analysis/hed --check
```

To export a session, replace `<session_id>` below. Choose a fresh export directory on each run. The resulting `events.tsv` and HED sidecar `events.json` use the game session origin. Align that origin with the EEG recording before combining timelines.

```powershell
python -m pip install -r ../../../psygodot/analysis/requirements.txt
$session = Get-Item "./output/<session_id>"
$raw = (Get-ChildItem $session.FullName -Filter '*_raw_events.jsonl').FullName
$manifest = (Get-ChildItem $session.FullName -Filter '*_session_manifest.json').FullName
python ../../../psygodot/analysis/validate_events.py $raw --manifest $manifest
$mapping = if (Test-Path "$session/mapping.json") { "$session/mapping.json" } else { "analysis/hed/mapping.json" }
python ../../../psygodot/analysis/convert_hed.py $raw --manifest $manifest --mapping $mapping --output "$session/hed"
```
