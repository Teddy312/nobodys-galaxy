# Nobody's Galaxy

A retro space sandbox for Android, played in portrait. Made with Godot 4.8.

This is stage 1, step 2: flying one ship from inside its cockpit.

## Controls

- Left thumb: drag to steer, from wherever it lands.
- Left edge: throttle.
- Hold DRIFT: keep sliding the same way while the nose turns.
- Middle monitor: swipe between ship, map, comms, trade and fleet.
- ARM: switch the dashboard to combat controls, and back. Weapons do nothing yet.
- TUNE: change how the ship handles while flying. Settings are saved.

Green circle: where the ship is really going. Amber ring or arrow: the next ring.

The cockpit is a pixel art picture (`art/cockpit.png`) rendered from a 3D model;
`tools/cockpit_art` rebuilds it. `scripts/cockpit.gd` holds where things are on it.

## Working on it

    godot --headless --path . --import
    godot --headless --path . -s tests/test.gd
    godot --headless --path . --export-release Android build/nobodys-galaxy.apk

Signing keys are never stored in this repository. Pass them with the
`GODOT_ANDROID_KEYSTORE_RELEASE_PATH`, `_USER` and `_PASSWORD` environment variables.
