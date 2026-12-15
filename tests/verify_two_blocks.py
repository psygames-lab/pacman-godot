"""Run the actual game and check its behavioral and mock Bridge sessions."""
import json
import os
from pathlib import Path
import secrets
import subprocess
import sys

GAME = Path(__file__).resolve().parents[1]
LAB = GAME.parents[2] if GAME.parent.name == "games" and GAME.parent.parent.name == "godotgames" else GAME.parent
OUTPUT = GAME / "output"
BRIDGE = OUTPUT / "bridge"
TOKEN = secrets.token_urlsafe(16)


def run(port=None, custom=False, auto=False):
    command = [os.getenv("GODOT_PATH", "godot"), "--headless", "--path", str(GAME),
               "--script", "tests/two_block_session.gd", "--", f"--output-dir={OUTPUT}"]
    if port:
        command.extend(["--driver=mock", f"--port={port}"])
    if auto:
        command.append("--auto-mock")
    if custom:
        command.append("--test-mapping")
    result = subprocess.run(command, env=dict(os.environ, PSY_TOKEN="" if auto else TOKEN, PSYBRIDGE_PYTHON=sys.executable),
                            stdout=subprocess.PIPE, stderr=subprocess.STDOUT, encoding="utf8", timeout=30)
    print(result.stdout, end="")
    result.check_returncode()
    assert "SCRIPT ERROR" not in result.stdout
    sid = next(line.split()[1] for line in result.stdout.splitlines() if line.startswith("CHECK_SESSION "))
    assert sid.startswith("gd_sub-two-block-QA_pacman-godot_")
    folder = OUTPUT / sid
    manifest = json.loads((folder / f"{sid}_session_manifest.json").read_text("utf8"))
    assert manifest["game_name"] == manifest["study_id"] == "pacman-godot"
    assert manifest["metadata"]["event_catalog"]["id"] == "pacman-godot.default"
    assert manifest["metadata"]["replay"]["state_schema"] == manifest["build_version"] == "pacman-godot/2"
    rules = folder / "marker_config.json" if custom else GAME / "telemetry/marker_config.json"
    verify = [sys.executable, str(LAB / "psyspec/check.py"), str(folder),
              "--rules", str(rules)]
    if port or auto:
        verify.extend(["--bridge", str(BRIDGE / sid)])
    checked = json.loads(subprocess.check_output(verify))
    print(checked)
    rows = [json.loads(line) for line in (folder / f"{sid}_raw_events.jsonl").read_text("utf8").splitlines()]
    assert any(sid in log.read_text("utf8") for log in OUTPUT.glob("Pacman Godot_*_two-block-QA_*.log"))
    assert [r["event_tag"] for r in rows if r["event_type"] == "block"] == [
        "block_start", "block_end", "break_start", "break_end", "block_start", "block_end"]
    assert [r["block_index"] for r in rows if r["event_tag"] == "pellet"] == [1, 1, 1, 2, 2, 2]
    start, end = [i for i, row in enumerate(rows) if row["event_tag"] in ("break_start", "break_end")]
    paused = [r["payload"] for r in rows[start:end] if r["event_type"] == "frame"]
    assert paused and all(p["paused"] and (p["x"], p["y"]) == (paused[0]["x"], paused[0]["y"]) for p in paused)
    if port or auto:
        assert checked["codes"] == [241, 1 if custom else 10, 11, 12, 242]
        if custom:
            hed = json.loads((folder / "mapping.json").read_text("utf8"))
            assert next(r["columns"]["marker_code"] for r in hed["rules"]
                        if r.get("columns", {}).get("event_kind") == "round_start") == 1
    else:
        assert "driver" not in checked and not (folder / "marker_requests.jsonl").exists()


if __name__ == "__main__":
    subprocess.run([sys.executable, GAME / "tests/verify_sdk.py"], check=True)
    run()
    before = set(BRIDGE.glob("test_pacman-godot_*"))
    run(auto=True)
    test, = set(BRIDGE.glob("test_pacman-godot_*")) - before
    assert not (OUTPUT / test.name).exists()
    service = subprocess.Popen(
        [sys.executable, "-m", "psybridge", "--driver", "mock", "--port", "0", "--output", str(BRIDGE)],
        cwd=LAB / "psybridge", env=dict(os.environ, PSY_TOKEN=TOKEN), stdout=subprocess.PIPE, text=True)
    try:
        endpoint = service.stdout.readline().split()[0]
        port = endpoint.split(":")[-1].split("/")[0]
        run(port)
        before = set(BRIDGE.glob("test_pacman-godot_*"))
        run(port, custom=True)
        test, = set(BRIDGE.glob("test_pacman-godot_*")) - before
        log = [json.loads(line) for line in (test / "markers.jsonl").read_text("utf8").splitlines()]
        assert [row["body"]["code"] for row in log if row["type"] == "marker.request"] == [88]
        assert not (OUTPUT / test.name).exists()
    finally:
        service.terminate()
        service.wait()
    print("PASS: two blocks, replay, automatic and external Mock, isolated test markers and custom codes")
