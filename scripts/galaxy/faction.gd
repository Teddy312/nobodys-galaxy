## One power in the galaxy: one of the five, or a breakaway from one of them.
class_name Faction
extends RefCounted

enum Culture { MANDATE, COMBINE, CLANS, CHOIR, ACCORD }

const NAMES := ["Solar Mandate", "Meridian Combine", "Drift Clans", "the Choir", "Verdant Accord"]

## What each culture is good and bad at.
##   attack, defence  how much a ship counts
##   growth           how fast people multiply
##   reach            systems it can govern before the far ones grow restless
##   war              how readily it starts a fight
##   explore          how often it sends an expedition into the dark
##   heed             how likely it is to take an ancient warning seriously
const TRAITS := {
	Culture.MANDATE: {attack = 1.20, defence = 1.05, growth = 1.0, reach = 26.0, war = 0.070, explore = 0.020, heed = 0.45},
	Culture.COMBINE: {attack = 0.95, defence = 1.0, growth = 1.0, reach = 18.0, war = 0.012, explore = 0.030, heed = 0.40},
	Culture.CLANS: {attack = 1.18, defence = 1.0, growth = 0.98, reach = 21.0, war = 0.040, explore = 0.045, heed = 0.80},
	Culture.CHOIR: {attack = 1.20, defence = 1.20, growth = 0.50, reach = 18.0, war = 0.018, explore = 0.020, heed = 0.65},
	Culture.ACCORD: {attack = 0.75, defence = 1.05, growth = 1.15, reach = 26.0, war = 0.007, explore = 0.015, heed = 0.85},
}

var id: int
var name: String
var culture: Culture
var capital: int
var money := 100.0
var trade := -1.0         ## its share of all that is traded, or -1 while nobody has counted
var navy: Array[Warship] = []   ## the warships at home
var ships := 0.0          ## and what they count for, kept in step with `navy`
var hired := 0.0          ## mercenaries, Combine only
var away := 0.0           ## what the ships out with attack fleets count for
var supply := 1.0         ## share of what its yards ask for that reaches them
var points := 0.0         ## work done on the ship now on the slips
var built := 0            ## ships it has ever built
var lost := 0             ## and lost
var build_rate := 0.0     ## strength a turn its yards are wanted to build
var hunger := 0.0         ## 0 fed, 1 starving
var alive := true
var parent := -1          ## who it broke away from
var founded := 0          ## month
var wars := {}            ## other faction id -> War
var truce := {}           ## other faction id -> month it runs out
var believed := {}        ## other faction id -> the strength it thinks they have
var peak := 0             ## most systems ever held


func trait_of(key: String) -> float:
	return TRAITS[culture][key]


func strength() -> float:
	return ships + hired + away
