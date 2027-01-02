## What settlers call the systems they build in: each culture in its own way. The
## star keeps its real name underneath (see GalaxyMap.Star.title).
class_name SettlerNames
extends RefCounted

## A first and a last part for each culture, by Faction.Culture, and what goes between.
const PARTS := [
	# Solar Mandate: crown, army and victory.
	[["Regent's", "Victory", "Sovereign", "Valour", "Imperial", "Eagle's", "Legion", "Triumph", "Crown", "Marshal's", "Honour", "August"],
		["Reach", "Bastion", "Watch", "Gate", "Cross", "Standard", "Hold", "March"], " "],
	# Meridian Combine: ledgers and fair prospects.
	[["Profit's", "Charter", "Dividend", "Venture", "Bounty", "Surplus", "Equity", "Fortune", "Market", "Prospect", "Golden", "New"],
		["Point", "Exchange", "Landing", "Depot", "Crossing", "Quay", "Return", "Meridian"], " "],
	# Drift Clans: homes found after long travel.
	[["Long", "Last", "Lucky", "Broken", "Cold", "Tinker's", "Grandma's", "Patched", "Rusty", "Wanderer's", "Second", "Quiet"],
		["Haul", "Anchor", "Hearth", "Kettle", "Rest", "Berth", "Lantern", "Mooring"], " "],
	# The Choir: hymns.
	[["First", "Second", "Seventh", "Hushed", "Rising", "Endless", "Silver", "Ashen", "Hollow", "Deep", "Unbroken", "Evening"],
		["Canticle", "Vesper", "Psalm", "Refrain", "Antiphon", "Cadence", "Chorus", "Hymn"], " "],
	# Verdant Accord: growing things.
	[["Green", "Willow", "Fern", "Apple", "Hazel", "Moss", "Clover", "Alder", "Briar", "Heather", "Rowan", "Seed"],
		["Hollow", "Meadow", "Grove", "Haven", "Orchard", "Spring", "Field", "Dell"], " "],
]


## A name for a system, the same every time it is asked with the same history, and
## none of those already `taken`.
static func pick(history_seed: int, star: int, culture: int, taken: Array) -> String:
	var firsts: Array = PARTS[culture][0]
	var lasts: Array = PARTS[culture][1]
	var count := firsts.size() * lasts.size()
	var from := posmod(hash("%d name %d" % [history_seed, star]), count)
	var again := 1
	while true:
		for i in count:
			# 37 has nothing in common with the count, so every pair comes up once.
			var n := (from + i * 37) % count
			var name: String = firsts[n / lasts.size()] + PARTS[culture][2] + lasts[n % lasts.size()]
			if again > 1:
				name += " %d" % again
			if not taken.has(name):
				return name
		again += 1
	return ""
