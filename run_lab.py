"""Launch Pacman and a dedicated local PsyBridge with a one-run access key."""
import os
from pathlib import Path
import secrets
import subprocess
import sys
import threading
from urllib.parse import urlsplit

GAME = Path(__file__).resolve().parent


def main():
    env = dict(os.environ, PSY_TOKEN=secrets.token_urlsafe(24))
    command = [sys.executable, "-m", "psybridge", *sys.argv[1:],
               "--output", str(GAME / "output" / "bridge"), "--port", "0"]
    service = subprocess.Popen(command, env=env, stdout=subprocess.PIPE, text=True)
    try:
        first = service.stdout.readline()
        print(first, end="")
        if not first.startswith("ws://127.0.0.1:"):
            return service.wait() or 1
        port = urlsplit(first.split()[0]).port
        # Keep forwarding device status (including LSL source IDs) while Godot runs.
        threading.Thread(target=forward, args=(service.stdout,), daemon=True).start()
        env.pop("PSY_OBS_PASSWORD", None)
        game = [os.environ.get("GODOT_PATH", "godot"), "--path", str(GAME), "--", f"--port={port}"]
        return subprocess.call(game, env=env)
    finally:
        if service.poll() is None:
            service.terminate()
        service.wait()


def forward(stream):
    for line in stream:
        print(line, end="", flush=True)


if __name__ == "__main__":
    sys.exit(main())
