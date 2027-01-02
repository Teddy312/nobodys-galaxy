# Nobody's Galaxy

A retro space sandbox for Android, played in portrait. Made with Godot 4.8.

Stage 1 (flying, fighting, docking and feel) is done. This version is a rough
test of the core loop: trade or take a job, fly, deal with pirates, dock, get
paid, upgrade.

## Controls

- Left thumb: drag to steer, from wherever it lands.
- Left edge: throttle.
- The cockpit leans a little as you turn and settles back (`scripts/sway.gd`).
- Hold DRIFT: keep sliding the same way while the nose turns. Tap it to lock
  drift on, so the right thumb is free to fire; tap again to let go.
- Left screen: swipe between ship, map, comms, trade and fleet.
- ARM: switch the dashboard to combat controls, and back. Pirates arrive a few
  seconds after the first time you arm.
- FIRE (hold) and MSL. Aim assist bends shots onto a pirate near the gunsight.
- Tap a pirate to target it. Tap the right screen to aim at hull, guns or engines.
- Left screen when armed: tap a column to move power to weapons, shields or engines.
- DEBUG: testing shortcuts, including a frame counter that stays on every screen.
- TUNE: change how the ship handles, and the sound and music volume, while
  flying. Settings are saved.

## The Milky Way

- The settled systems are real stars near Sol, and beyond them lies the whole galaxy:
  about a hundred thousand million stars, the same in every game, made as you come
  near them (`scripts/galaxy/milky_way.gd`), thicker in the spiral arms and the middle.
- The star map zooms from the whole galaxy through a region and the bubble down to
  single stars (the ladder at the side, `-` and `+`, or pinch). Drag to turn it, drag
  with two fingers to move across it. Search (top left) finds stars, nebulae and
  catalogue numbers; bookmarks (top right) keep places.
- Jump from star to star to go out there. A course can be set to any star: far ones
  are worked out a stretch at a time as you go.
- The painted galaxy is `art/map/galaxy.png`, made by `tools/stars/galaxy_art.py`.
- DEBUG, TELEPORT FAR: Betelgeuse, 7,000 light years in, the centre, the far rim, home.
- Real star data: the [HYG database](https://github.com/astronexus/HYG-Database),
  [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/), turned into
  `scripts/galaxy/star_catalogue.gd` (same licence) by `tools/stars/make.py`.

## War

- Where a war is on, war fleets gather in the systems about to be attacked. They
  are in the place list as WAR FLEETS, and the galaxy news lists those near you.
- Fly there, pick a side and drive off the enemy's fighters. A contract from a
  job board pays more than volunteering. Winning tips the main battle.
- War makes goods dear and work better paid where it is felt.
- Every warship is a ship that was built: corvettes, frigates and capital ships,
  and the fleets you meet are the ones the powers really have. What is lost has to
  be built again, and fighters shot down in a skirmish are gone from the navy.
- Shipyards (ports with a hull yard, and each capital) build them out of hull
  parts, weapons, fuel cells and electronics from their own shelves. A yard that
  is not supplied builds slowly. Its dock chief says what it is waiting for, and
  the galaxy news counts each navy.
- The powers plan around their economies: each puts up new works for what its
  people go without, sends corvettes to prey on an enemy's freighters, and takes
  or wrecks stations. A wrecked station's works stand idle until hull parts (or,
  slowly, the survivors) rebuild it.
- The debug menu's WAR HERE brings one to the system you are in.

## Docking

- A new game starts parked in the hangar of Kestrel Station, with the station
  menu open over the console.
- LAUNCH releases the pad and lifts the ship. Then fly out through the entrance.
- Near the station, tap REQUEST DOCK. Line up and fly into the entrance at
  35 m/s or less; once you are in, the station parks you on a free pad.
- In a hub the ship stays level with the entrance while the drum of pads turns
  round it, and only rolls onto its pad's floor as it sets down. Taking off,
  it levels with the exit again.
- The rings outside every hub turn once a minute, and are solid where they are.
- Docking ends a fight; weapons are locked indoors.
- The station is built by `scripts/station_view.gd`, the other ships are run by
  `scripts/traffic.gd`, and the rules are in `scripts/docking.gd`.
- Every ship you see flying is a real one: it is solid, stops shots, shows on the
  radar, and only comes or goes by lighting its drive far out from the station.

## Mining

- Fly to an asteroid belt or into a planet's ring, with the guns away, and tap SCAN.
  The rich rocks light up: orange for ore, violet for crystals.
- Hold LASER with the crosshair on the ring round a vein. It heats as it cuts, cuts
  faster past the line, and stops if it overheats, spoiling a piece.
- Pieces break off and float. Fly up close to scoop them into the hold, and sell
  them at a station.
- The starting system has no belt; there is one a gate away.
- The rules are in `scripts/mining.gd`.

## Exploring

- In a system nobody has settled, tap SCAN SYSTEM. It charts every world and marks
  the best ones, and the course is set for the first.
- Cruise there and hold your nose on it from close by to scan it.
- Sell the survey data in any station's MARKET. Further from home pays more, and
  data nobody has sold before pays half as much again.
- The first sale puts your name on the system, shown on the star map. NAME changes it.
- Data not yet sold is lost with the ship.
- The rules are in `scripts/explore.gd`.

## Ranks

You earn a title in four kinds of work: fighting (pirates and enemy warships
you shoot down), trading (profit on goods and courier pay), mining (what you dig
yourself) and exploring (survey data you sell). There are no skill points and
your ship flies and fights the same at every rank.

A title opens better paid jobs on the board, and at the third title it lets you
buy one piece of special gear: a warden cannon, a hidden hold, a deep core
laser or a long scanner. **RANKS AND GEAR** on the YOUR SHIP page shows where
you stand. The board also has mining orders and charting jobs for anyone.

## Other ships and the law

- Tap any ship outside the station to see who it is. Tap it again to let it go.
- Every ship belongs to a faction. Aim assist only helps against a bystander you
  have picked yourself.
- One stray hit gets a warning. More is an attack, and destroying a ship is far
  worse: both put a bounty on you and lower your standing.
- Kestrel is the Combine's. Its patrol gives you ten seconds to pay, then fires.
  Pay, run or fight. Kestrel won't dock you until the bounty is paid.
- Picket Rock belongs to the Drift Clans and does not care about that bounty.
- Below -30 standing a place pays less, charges more and gives you no jobs.
- YOUR SHIP in the station menu shows your standing with the five factions.
- Pirates keep their distance from both stations. Arm and fly out to meet them.
- The rules are in `scripts/law.gd`; `tools/bubble/run.gd` balances them.

## Traders and pirates

- Four haulers carry goods from where they are cheap to where they are dear.
  The system map shows them as dots, and the TRADE monitor lists their cargo.
- Pirates and raiders catch some of them part of the way. When that happens in
  your system, there is an even chance the ship calls MAYDAY: point at the red
  mark, cruise, and drive the pirates off. Its owners pay you.
- A ship nobody helps usually never arrives, leaving that good short and dear at
  its destination. More call for help where a war party is hunting.
- You can rob a hauler yourself. Destroy it and nobody knows; if it gets away it
  reports you when it reaches port.
- The rules are in `scripts/trade.gd`.

Green circle: where the ship is really going. Amber arrow: your course.

## Super cruise

- Get clear of the station and tap CRUISE. The drive takes 3 seconds to catch.
  DROP OUT ends it at any time.
- There is no top speed: throttle up to keep gaining, leave the lever in the
  middle to hold, pull it down to brake.
- The drive slows itself for whatever is dead ahead and stops short of it.
- AUTOPILOT flies to the place, brakes in time and lines you up. Drag to take
  the ship back.
- Point the nose at Tallow or Cinder before tapping CRUISE to fly up to them.
- Everything orbits at its true speed, by the calendar on your phone: a low
  station circles in about two hours, a moon in days or weeks, a planet in
  months or years. Orbits are a little oval and tilted. Worlds spin, moons keep
  one face to their planet, and Sol's planets are where they are today.
- The drive will not run close to a station or while pirates are near, and
  pirates can pull you out of it. Guns are locked in cruise.
- The rules are in `scripts/cruise.gd`, the orbits in `scripts/star_system.gd`,
  and the planet, moon and stars are painted by `scripts/sky_3d.gd`.
  `tools/cruise/run.gd` flies the autopilot 200 times.

## The galaxy and its gates

A new game makes a galaxy of 600 star systems, 300 of them settled. The near real
stars sit in their real places. You start at Kestrel in the Meridian Combine's
capital system.

- **MAP** (top right) opens the star map, docked or flying. Drag to turn it, pinch
  or use + and - to zoom, tap a star. A tap or swipe up on the dashboard's MAP
  page opens it too. The ship flies on while you look.
- Settled systems are coloured by faction and joined by gates. **SET COURSE** on
  one, then fly (or cruise) to your system's gate and through the ring. A course
  several jumps long is taken one gate at a time.
- Every system has its own stations, outposts, sun, planets, owner and prices:
  one to three stations with a hangar and one to three small outposts in rocks,
  about 500 and 400 in all. Eight are great hubs (the five capitals, Sol and busy
  crossroads) with deeper shelves and better pay. About twenty systems hide a
  pirates' den, which you only learn of over a drink at an outpost there.
- Systems are full size. Suns, planets and moons have real radii and real
  distances (Sol is laid out as it is), closer in round dim stars and far wider
  round bright ones. Stations are tens to thousands of light seconds apart, and there is one gate for each linked system: fly into a gate
  and you come out at the one leading back.
- Tap a planet, moon, the sun, a station or the gate out of the window to set
  course for it.
- Tap the **NAV** monitor for a list of everything in the system, and tap a place
  to set your course. A long trip takes about three minutes on autopilot; a far
  companion star can be the better part of an hour. `tools/cruise/run.gd` flies 200 of them.
- Stars come in sixteen kinds at their real size, from city-sized pulsars to red
  supergiants wider than the orbit of Mars, with close and wide double stars.
  Their storms churn and throw up loops of fire, and a
  pulsar's beams sweep round, lighting the cockpit as they pass. The map gives a star the mark of its kind once you or one of the powers has
  been there. `tools/stars/kinds.py` takes the known ones from the HYG catalogue.
- The real nebulae are in the sky, in their real directions: a faint patch from
  far off, a great soft cloud of colour up close and all round you inside.
- Real black holes can be visited, quiet ones and feeding ones with glowing
  discs. They bend the light round them and pull the ship in. Come too close and you are
  swallowed, unharmed, and come out at some star within 300 light years. Close up you can
  read one for data that sells at a station, pick rare finds from the wrecks
  there (listed on NAV), or jump from deep in its pull and be slung up to 300
  light years along your course.
- Stars without gates are reached by jump drive: up to 17 light years at a time,
  burning fuel from a 50 light year tank. Set a course, line the nose up with the
  star marked in the window, tap **JUMP** and hold the line for ten seconds while
  the drive charges. Turning away, coming under fire or a second tap stops it,
  and costs nothing. You arrive beside the sun. The map shows the reach of one
  jump as a ring, and plots a way through gates and jumps.
- Looking toward a sun, its whole face blazes, long rays stream off it and its light
  falls on the cockpit (`scripts/glare.gd`).
- Orange, yellow and white suns give fuel: hang close and the ship scoops it up.
  Station mechanics sell it. Stuck with nowhere to scoop, call a tug from the map.
- About 98% of stars can be reached. `tools/jumps/run.gd` measures it over 200 galaxies.
- **SYSTEM MAP** (on the star map, for the system picked) draws it as a line: the
  sun, the planets going out with their moons below, stations beside what they
  circle, and the gates at the end. Tap anything and the GPS leads there; in
  another system it sets the course and finds the place on arrival. The drawing
  is `scripts/system_map.gd`.

## Trading, jobs and upgrades

- Two places: Kestrel Station, which orbits the planet Tallow, and the small
  outpost Picket Rock, which orbits the moon Cinder. They are millions of
  kilometres apart and always moving. Super cruise between them. At Picket
  Rock, request docking and come close slowly.
- MARKET: twelve goods whose prices follow stock, four units a tap. A green price
  is something made here, an orange one something wanted. Medicine spoils,
  crystals crack when hit, stims are illegal at Kestrel.
- JOB BOARD: hauling, timed medicine runs and pirate hunts, as many as you like.
- BAR: a price tip about the other place. YOUR SHIP: upgrades and START OVER.
- Pirates may lie in wait between the two, more likely the richer the hold. Arm
  and fight, or outrun them.
- Repairs and missiles cost money. Losing the ship loses the cargo.
- Progress is saved on the phone.

The rules are in `scripts/economy.gd`. `tools/loop/run.gd` plays the loop and
the ambushes 500 times each to balance them.

## Where goods come from

Every port in the galaxy has its own shelves, and nothing refills by itself.
Farms, mines, gas skimmers and crystal diggings produce raw goods; smelters,
fuel plants, chip works, hull yards, machine shops, armouries, labs and stills
turn them into the rest; people and stations use them up. Freighters carry
goods between systems, but not to powers at war with their owner. Every miner and
freighter is a ship with an owner, a job and a load: what a lost ship carried never
arrives, and its owner takes a while to get another. `scripts/industry.gd` says what is made where,
`scripts/market.gd` runs it, and `tools/economy/run.gd` checks many galaxies.

Stations with smelters or fuel plants look like refineries, and those with other
works like factories. Some systems also have a wharf (sells small and medium
ships), a shipyard (large and capital ships), an equipment dock (cheaper
upgrades), a trading station (keeps every good) or a defence station (pirate
bands stay out). Hubs sell every size. The models are in
`scripts/models/stations/`.

The cockpit is a pixel art picture (`art/cockpit.png`) rendered from a 3D model;
`tools/cockpit_art` rebuilds it. `scripts/cockpit.gd` holds where things are on it.

A ship you buy has its power's cockpit for its size, a bridge on a capital ship, with the
screens in the power's colours. The small ships' are all different, each with its own window,
throttle and dashboard (`tools/faction_cockpits`); where things are on them is in
`scripts/cockpit_layouts.gd`. The bigger ones (`tools/cockpit_art/hulls.py`) have the
instruments where the first cockpit has them. The debug menu's LOOK AT COCKPIT steps
through all of them.

## Your company

- COMPANY at any station sells miners and traders, each with a captain. They run
  in the same economy as everyone else's and send you their profit; a captain
  who brings in many loads gets harder to catch. A lost ship stays lost.
- You can put a station of your own anywhere in any system (COMPANY, BUILD A
  STATION). It starts as a building site: goods are hauled in, then the work takes
  two hours, also with the game closed.
- MODULES snaps factories, hangars (more ships), habitats (rent) and defences on
  to it. Raiders warn you before they come, and never while the game is closed.
- The powers build in their own time too, and found new stations when theirs are
  full.
- Raiders take a loaded ship's cargo and run it to a den to sell (or, in a war
  raid, to their own capital). Catch that ship and the cargo is yours.
- The powers live on what they trade, and only a little on their people.
- Sink three of a power's ships and its patrols hunt you until you pay.

## Jobs

A station's job board lists work by sort: courier, hunting, scanning and retrieval.
Tap one to read it, then decline it or accept it and set the GPS. Docking pays
nothing by itself: open the job board and press COMPLETE JOB. Jobs pay credits and
reputation. There is no limit on how many you take, though a delivery needs room in the
hold. Some also pay a named rare find or a few trade goods, shown before you accept. The rules are in
`scripts/economy.gd`.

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
player: the five factions, their wars and breakaways, and the Tharn. The game
uses its stars and starting borders; its wars are not playing out in it yet. One step is
one game month, and a seed always gives the same history.

    godot --headless --path . -s tools/galaxy/run.gd -- --from=40000 --count=500
    godot --headless --path . -s tools/galaxy/run.gd -- --story=40050
    godot --headless --path . -s tests/test_galaxy.gd

Attack fleets are objects that travel between two stars, so the game can later
show one as real ships. Trade and convoys are not modelled yet: each faction
pools what its systems produce.
