"""Create a Windows study archive only after the exported game verifies video."""
import os
from pathlib import Path
import shutil
import subprocess
import sys
from tempfile import TemporaryDirectory

GAME = Path(__file__).resolve().parent
LAB = GAME.parents[2] if GAME.parent.name == "games" and GAME.parent.parent.name == "godotgames" else GAME.parent
BRIDGE = LAB / "psybridge" / "build_windows.py"


def check_video(exe, log):
    result = subprocess.run([exe, "--headless", "--log-file", log, "--", "--check-video"],
                            cwd=exe.parent, timeout=35)
    report = log.read_text(encoding="utf-8") if log.is_file() else ""
    print(report)
    if result.returncode or "VIDEO CHECK PASSED" not in report or "ERROR:" in report:
        raise SystemExit("Video preflight failed. No archive created.")


if __name__ == "__main__":
    subprocess.run([sys.executable, GAME / "tests/verify_sdk.py"], check=True)
    with TemporaryDirectory() as temp:
        stage = Path(temp) / "pacman-godot"
        stage.mkdir()
        exe = stage / "pacman-godot.exe"
        subprocess.run([os.getenv("GODOT_PATH", "godot"), "--headless", "--path", GAME,
                        "--export-release", "Windows Desktop", exe], check=True)
        subprocess.run([sys.executable, BRIDGE, stage], check=True)
        check_video(exe, Path(temp) / "check.log")
        shutil.copyfile(GAME / "VIDEO.md", stage / "VIDEO.md")
        print(shutil.make_archive(str(GAME / "builds" / "pacman-godot-Windows"), "zip", temp, stage.name))
