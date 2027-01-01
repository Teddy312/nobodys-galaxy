## One warship of one navy. It was built somewhere at some time, and when it is gone
## its owner has to build another. No scene code here.
class_name Warship
extends RefCounted

enum Kind { CORVETTE, FRIGATE, CAPITAL }
const NAMES := ["CORVETTE", "FRIGATE", "CAPITAL SHIP"]
## Ships for each unit of strength. Navies are counted, fed and paid for in strength,
## so this sets how many hulls the same power amounts to.
const SCALE := 4
## How much one counts in a battle, and what it takes to build.
const STRENGTH := [1.0 / SCALE, 3.0 / SCALE, 9.0 / SCALE]
## What a yard lays down, in turn: mostly small ships, now and then a big one.
## How much each culture puts into big ships: they cost a lot and are very powerful,
## and how many a power has is its own choice. By Faction.Culture.
const PATTERNS := [
	[0, 0, 0, 1, 0, 0, 2, 0, 1, 0, 0],                  # Mandate: capital ships come first
	[0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 2],                  # Combine
	[0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 2],      # Clans: swarms, the odd big one
	[0, 0, 0, 1, 0, 0, 2, 0, 0, 0, 1],                  # Choir
	[0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 0, 2],            # Accord: few
]

var id := 0
var kind := 0
var yard := -1       ## the star it was built at
var month := 0       ## and when
var post := -1       ## the system it keeps watch in, while it is at home


static func total(list: Array) -> float:
	var out := 0.0
	for s: Warship in list:
		out += STRENGTH[s.kind]
	return out


## [corvettes, frigates, capital ships].
static func count(list: Array) -> Array:
	var out := [0, 0, 0]
	for s: Warship in list:
		out[s.kind] += 1
	return out


static func pack(list: Array) -> PackedInt32Array:
	var out := PackedInt32Array()
	for s: Warship in list:
		out.append_array(PackedInt32Array([s.id, s.kind, s.yard, s.month, s.post]))
	return out


## `stride` is the numbers kept for each ship: saves from before 0.94 had no post.
static func unpack(data: PackedInt32Array, stride := 5) -> Array[Warship]:
	var out: Array[Warship] = []
	for i in range(0, data.size(), stride):
		var s := Warship.new()
		s.id = data[i]
		s.kind = data[i + 1]
		s.yard = data[i + 2]
		s.month = data[i + 3]
		s.post = data[i + 4] if stride > 4 else -1
		out.append(s)
	return out
