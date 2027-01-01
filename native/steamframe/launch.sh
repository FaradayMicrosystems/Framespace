#!/bin/sh
# Starts Framespace on the Steam Frame with SteamVR's own OpenXR runtime. The log is what to send if something's wrong.
set -eu
cd "$(dirname "$0")"
LOG="$HOME/.local/state/framespace"
mkdir -p "$LOG"
export XR_RUNTIME_JSON="${XR_RUNTIME_JSON:-/opt/steamvr/steamxr_linuxarm64.json}"
exec ./framespace.arm64 --xr-mode on --log-file "$LOG/framespace.log" "$@"
