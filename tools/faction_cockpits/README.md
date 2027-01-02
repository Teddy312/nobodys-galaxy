# The factions' own cockpits

The small ships of each power have a cockpit of their own. Each is a 3D model with its own
shapes and its own light, turned into pixel art:

- `mandate.py` brass, cream panels and a sun; `meridian.py` a glass bubble on white ribs;
  `clans.py` welded pipes and patched sheets; `choir.py` black folded stone with red edges;
  `verdant.py` a grown trunk with leaves and light pods.
- `kit.py` has the tools the models are built with, `pix.py` turns a render into pixel art.
- `export.py` writes what the game loads: `art/cockpits/NAME_small.png` (the cockpit, clear
  where the windows are), `art/cockpits/levers/NAME_small.png` (its throttle handle) and where
  everything sits, in `scripts/cockpit_layouts.gd`.

`./make.sh [NAME ...]` does it all. Import the project in Godot afterwards, or it goes on
showing the old pictures.

The pictures are 360x880: the usual 780 rows, and 100 more of roof for tall phones. What never
changes is painted in (the dark of the screens, the radar's rings, reflections on the glass).
The game draws what moves: the pages, the radar's beam, the handle and its lights, and the words
on the buttons. Things in a model that the game draws are left out unless it is run with `lever`.
Glass has to stay less than half solid, because anything more counts as cockpit.
