#!/bin/sh
# Packs the exported Steam Frame build as native/build/framespace-steamframe.tar.gz (keeps the run permissions).
set -eu
cd "$(dirname "$0")/.."
B=build/steamframe; D=build/pack/Framespace
test -s $B/framespace.arm64 && test -s $B/framespace.pck
# 64-bit Arm Linux program: ELF header, machine 0xB7
test "$(od -An -tx1 -j18 -N1 $B/framespace.arm64 | tr -d ' ')" = b7 || { echo "not an arm64 build"; exit 1; }
rm -rf build/pack; mkdir -p $D
cp $B/framespace.arm64 $B/framespace.pck steamframe/launch.sh steamframe/install.py steamframe/vrpreferences.json $D/
chmod 755 $D/framespace.arm64 $D/launch.sh $D/install.py; chmod 644 $D/framespace.pck $D/vrpreferences.json
tar -C build/pack --owner=0 --group=0 -czf build/framespace-steamframe.tar.gz Framespace
ls -la build/framespace-steamframe.tar.gz
