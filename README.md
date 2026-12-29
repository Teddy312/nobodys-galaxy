# Nobody's Galaxy

A retro space sandbox for Android, played in portrait. Made with Godot 4.8.

This is stage 1, step 5: flying, fighting and docking at one station, with sound,
glow and damage effects.

## Controls

- Left thumb: drag to steer, from wherever it lands.
- Left edge: throttle.
- Hold DRIFT: keep sliding the same way while the nose turns. Tap it to lock
  drift on, so the right thumb is free to fire; tap again to let go.
- Middle monitor: swipe between ship, map, comms, trade and fleet.
- ARM: switch the dashboard to combat controls, and back. Pirates arrive a few
  seconds after the first time you arm.
- FIRE (hold) and MSL. Aim assist bends shots onto a pirate near the gunsight.
- Tap a pirate to target it. Tap the left monitor to aim at hull, guns or engines.
- Middle monitor when armed: tap a column to move power to weapons, shields or engines.
- TUNE: change how the ship handles, and the sound and music volume, while
  flying. Settings are saved.

## Docking

- A new game starts in the hangar of Kestrel Station. Tap the people and your
  ship, then LAUNCH.
- Near the station, tap REQUEST DOCK. Fly through the green frames into the bay,
  door first, at 35 m/s or less. The left monitor shows how you are lined up.
- Docking ends a fight; the pirates come back the next time you arm.
- The mechanic repairs and rearms for free.

Green circle: where the ship is really going. Amber ring or arrow: the next ring.

The cockpit is a pixel art picture (`art/cockpit.png`) rendered from a 3D model;
`tools/cockpit_art` rebuilds it. `tools/hangar_art`
does the same for the hangar (`art/hangar.png`). `scripts/cockpit.gd` holds where things are on it.

## Sound and effects

All sound and music is synthesised by `tools/sound/make.py` into `audio/`, so no
samples or third-party licences are involved. `scripts/sound.gd` plays it,
`scripts/damage.gd` is what being hit looks like, and `scripts/glow.gd` makes
the halos on lasers, engines, lamps and explosions.

## Working on it

    godot --headless --path . --import
    godot --headless --path . -s tests/test.gd
    godot --headless --path . --export-release Android build/nobodys-galaxy.apk

Signing keys are never stored in this repository. Pass them with the
`GODOT_ANDROID_KEYSTORE_RELEASE_PATH`, `_USER` and `_PASSWORD` environment variables.

## The living galaxy (side test)

`scripts/galaxy/` runs the whole galaxy as numbers, with no graphics and no
player: the five factions, their wars and breakaways, and the Tharn. One step is
one game month, and a seed always gives the same history. The playable game does
not use it yet; the living bubble (stage 2) is meant to build on it.

    godot --headless --path . -s tools/galaxy/run.gd -- --from=40000 --count=500
    godot --headless --path . -s tools/galaxy/run.gd -- --story=40050
    godot --headless --path . -s tests/test_galaxy.gd

Attack fleets are objects that travel between two stars, so the game can later
show one as real ships. Trade and convoys are not modelled yet: each faction
pools what its systems produce.
