#!/usr/bin/env python3
"""Puts Framespace in this Steam Frame's Steam library. Double-click it on the headset (Desktop) and pick Execute.

Copies the app to ~/devkit-game/Framespace and asks the running Steam client to list it, the way Valve's
devkit tools do. Your rooms live elsewhere (~/.local/share/godot), so updating or removing keeps them.
  python3 install.py --uninstall     take it out again
"""
import json
import os
import shutil
import subprocess
import sys
import tempfile
import time
from pathlib import Path
from urllib.parse import quote_plus

APP = "Framespace"
FILES = {"framespace.arm64": 0o755, "framespace.pck": 0o644, "launch.sh": 0o755, "vrpreferences.json": 0o644}
GAMES = Path.home() / "devkit-game"
STEAM = Path.home() / ".steam"


def say(text, bad=False):
    print(text, file=sys.stderr if bad else sys.stdout)
    if shutil.which("kdialog") and os.environ.get("DISPLAY", os.environ.get("WAYLAND_DISPLAY")):
        subprocess.run(["kdialog", "--title", APP, "--error" if bad else "--msgbox", text])


def steam_up():
    try:
        os.kill(int((STEAM / "steam.pid").read_text().strip()), 0)
    except (OSError, ValueError):
        return False
    return (STEAM / "steam.pipe").exists() and (STEAM / "steam.token").exists()


def ask_steam(command, seconds=20):
    with tempfile.TemporaryDirectory(prefix="framespace-") as tmp:
        answer = Path(tmp) / "answer"
        token = (STEAM / "steam.token").read_text().strip()
        with open(STEAM / "steam.pipe", "wb", 0) as pipe:
            pipe.write(f"devkit-1 steam://devkit-1/{token}/{command}&response={quote_plus(str(answer))}\n".encode())
        failed, busy = Path(f"{answer}.error"), Path(f"{answer}.lock")
        for _ in range(seconds * 2):
            time.sleep(0.5)
            if failed.exists():
                raise RuntimeError(failed.read_text().strip() or "Steam said no, without a reason")
            if answer.exists() and not busy.exists():
                return answer.read_text().strip()
    raise TimeoutError("Steam didn't answer")


def install(here):
    gone = [f for f in FILES if not (here / f).is_file()]
    if gone:
        raise RuntimeError(f"{', '.join(gone)} missing. Extract the whole download first, then run install.py from that folder.")
    new, app = GAMES / f".{APP}.new", GAMES / APP
    shutil.rmtree(new, ignore_errors=True)
    new.mkdir(parents=True)
    for f, mode in FILES.items():
        shutil.copyfile(here / f, new / f)
        (new / f).chmod(mode)
    shutil.rmtree(app, ignore_errors=True)
    new.rename(app)
    (GAMES / f"{APP}-argv.json").write_text(json.dumps(["./launch.sh"]))
    (GAMES / f"{APP}-settings.json").write_text(json.dumps({"compat_tool": "SteamLinuxRuntime_4-arm64", "steam_play": "0"}))
    ask_steam(f"create-shortcut?gameid={APP}&directory={quote_plus(str(GAMES))}")


def uninstall():
    ask_steam(f"delete-shortcut?gameid={APP}")
    shutil.rmtree(GAMES / APP, ignore_errors=True)
    for part in ("argv", "settings"):
        (GAMES / f"{APP}-{part}.json").unlink(missing_ok=True)


def main():
    if not steam_up():
        say("Steam isn't running. Start Steam, then run install.py again.", bad=True)
        return 1
    try:
        if "--uninstall" in sys.argv:
            uninstall()
            say("Framespace removed. Your rooms are still saved.")
        else:
            install(Path(__file__).resolve().parent)
            say("Framespace is installed.\n\nSteam library > Non-Steam > Framespace.")
    except (OSError, RuntimeError, TimeoutError) as e:
        say(f"That didn't work: {e}\n\nTurn on Developer Mode in Steam's settings, then run install.py again.", bad=True)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
