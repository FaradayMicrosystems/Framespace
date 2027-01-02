#!/bin/sh
# Packs the Steam Frame build as native/build/framespace-steamframe.tar.gz: one runnable file (a tar keeps the run
# permission, a bare download loses it), plus the optional Steam library script.
set -eu
cd "$(dirname "$0")/.."
B=build/steamframe/Framespace; D=build/pack/Framespace
# 64-bit Arm Linux program (ELF machine 0xB7) with the game data inside it (Godot's "GDPC" mark at the very end)
test "$(od -An -tx1 -j18 -N1 $B | tr -d ' ')" = b7 || { echo "not an arm64 build"; exit 1; }
test "$(tail -c 4 $B)" = GDPC || { echo "game data isn't inside the file"; exit 1; }
rm -rf build/pack; mkdir -p $D
cp $B steamframe/add-to-steam-library.py $D/
chmod 755 $D/*
tar -C build/pack --owner=0 --group=0 -czf build/framespace-steamframe.tar.gz Framespace
ls -la build/framespace-steamframe.tar.gz
