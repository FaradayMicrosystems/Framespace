#!/usr/bin/env python3
"""OPTIONAL: lists Framespace in this Steam Frame's Steam library. You don't need it: double-clicking Framespace runs it.

Copies the app to ~/devkit-game/Framespace and asks the running Steam client to list it, the way Valve's
devkit tools do. Your rooms live elsewhere (~/.local/share/godot), so updating or removing keeps them.
  python3 add-to-steam-library.py --uninstall     take it out again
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
LAUNCH = """#!/bin/sh
cd "$(dirname "$0")"
export XR_RUNTIME_JSON="${XR_RUNTIME_JSON:-/opt/steamvr/steamxr_linuxarm64.json}"
exec ./Framespace --xr-mode on "$@"
"""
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
    if not (here / APP).is_file():
        raise RuntimeError("The Framespace file isn't next to this one. Extract the whole download first.")
    new, app = GAMES / f".{APP}.new", GAMES / APP
    shutil.rmtree(new, ignore_errors=True)
    new.mkdir(parents=True)
    shutil.copyfile(here / APP, new / APP)
    (new / "launch.sh").write_text(LAUNCH)
    (new / "vrpreferences.json").write_text(json.dumps({"steam_frame": {"preferMinRefreshRate": 90}}))
    for f in (APP, "launch.sh"):
        (new / f).chmod(0o755)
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
        say("Steam isn't running. Start Steam, then run this again.", bad=True)
        return 1
    try:
        if "--uninstall" in sys.argv:
            uninstall()
            say("Framespace removed. Your rooms are still saved.")
        else:
            install(Path(__file__).resolve().parent)
            say("Framespace is in your Steam library, under Non-Steam.")
    except (OSError, RuntimeError, TimeoutError) as e:
        say(f"That didn't work: {e}\n\nTurn on Developer Mode in Steam's settings, then run this again.", bad=True)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
