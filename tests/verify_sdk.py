"""Verify the shipped SDK without requiring a sibling checkout."""
import hashlib
from pathlib import Path
import re
import sys

GAME = Path(__file__).resolve().parents[1]


def revision(folder):
    digest = hashlib.sha256()
    files = sorted(path for path in folder.iterdir() if path.suffix in (".gd", ".tscn"))
    for path in files:
        digest.update(path.name.encode() + b"\0" + path.read_text(encoding="utf8").encode() + b"\0")
    return "sha256:" + digest.hexdigest()


if __name__ == "__main__":
    text = (GAME / "telemetry/recorder.gd").read_text(encoding="utf8")
    expected = re.search(r'^const SDK_REVISION = "([^"]+)"', text, re.M)[1]
    actual = revision(GAME / "addons/psygodot")
    if actual != expected:
        raise SystemExit(f"SDK differs from the pinned revision. Found {actual}")
    if len(sys.argv) > 1 and revision(Path(sys.argv[1]) / "addons/psygodot") != actual:
        raise SystemExit("The supplied PsyGodot checkout differs from the game SDK.")
    print("Verified PsyGodot", actual)
