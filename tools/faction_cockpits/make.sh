#!/bin/bash
# make.sh [NAME ...]: renders the factions' cockpits and puts them in the game.
# Needs Python 3.13 with: pip install bpy numpy scipy pillow opencv-python-headless
# About three minutes for all five on four cores. Import the project afterwards.
set -e
cd "$(dirname "$0")"
work=${WORK:-$(mktemp -d)}
export CROWN=100
names=${*:-mandate meridian clans choir verdant}
for n in $names; do
	(python3 "$n.py" "$work/$n" 2 24 && ONLY=0,640,120,780 python3 "$n.py" "$work/${n}_lever" 2 24 lever) > "$work/$n.log" 2>&1 &
done
wait
# One after the other: they write to the same scripts/cockpit_layouts.gd.
for n in $names; do python3 export.py "$n" "$work" || { tail -5 "$work/$n.log"; exit 1; }; done
