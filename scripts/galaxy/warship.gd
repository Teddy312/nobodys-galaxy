## One warship of one navy. It was built somewhere at some time, and when it is gone
## its owner has to build another. No scene code here.
class_name Warship
extends RefCounted

enum Kind { CORVETTE, FRIGATE, CAPITAL }
const NAMES := ["CORVETTE", "FRIGATE", "CAPITAL SHIP"]
const STRENGTH := [1.0, 3.0, 9.0]   ## how much one counts in a battle, and what it takes to build
## What a yard lays down, in turn: mostly small ships, now and then a big one.
const PATTERN := [0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 2]

var id := 0
var kind := 0
var yard := -1       ## the star it was built at
var month := 0       ## and when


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
		out.append_array(PackedInt32Array([s.id, s.kind, s.yard, s.month]))
	return out


static func unpack(data: PackedInt32Array) -> Array[Warship]:
	var out: Array[Warship] = []
	for i in range(0, data.size(), 4):
		var s := Warship.new()
		s.id = data[i]
		s.kind = data[i + 1]
		s.yard = data[i + 2]
		s.month = data[i + 3]
		out.append(s)
	return out
