## Plays everything you hear: effects, the engine, and music that follows what is going on.
## The files in audio/ are synthesised by tools/sound/make.py.
class_name Sound
extends Node

const VOICES := 12
const FADE := 1.2          ## seconds to change from one piece of music to another
## How loud each effect is next to the others.
const LEVELS := {
	"gun": 0.35, "enemy_gun": 0.5, "missile": 0.7, "spark": 0.45, "blast": 0.8, "boom": 1.0,
	"shield_hit": 0.8, "hull_hit": 1.0, "shield_down": 0.7, "lost": 1.0, "alarm": 0.6, "warning": 0.7,
	"click": 0.7, "arm": 0.7, "disarm": 0.7, "target": 0.6, "cleared": 0.7, "deny": 0.7,
	"bump": 0.9, "dock": 0.8, "launch": 0.8, "repair": 0.7, "scan": 0.7, "scoop": 0.7,
}
## The shortest time between two of the same effect, so rapid fire doesn't pile up.
const GAPS := {"gun": 0.09, "enemy_gun": 0.08, "spark": 0.07, "bump": 0.25, "shield_hit": 0.08,
	"hull_hit": 0.1, "deny": 0.5}

var effects_volume := 0.8   ## 0 to 1
var music_volume := 0.6
var mood := ""              ## "flight", "fight", "hangar" or nothing
var played := {}            ## effect name -> times played, for tests

var _streams := {}
var _voices: Array[AudioStreamPlayer] = []
var _next := 0
var _engine: AudioStreamPlayer
var _drift: AudioStreamPlayer
var _laser: AudioStreamPlayer
var _music := {}            ## mood -> player
var _mix := {}              ## mood -> 0 to 1
var _last := {}             ## effect name -> when it last played
var _clock := 0.0


func _ready() -> void:
	# Many sounds at once would otherwise clip into a harsh crackle.
	AudioServer.add_bus_effect(0, AudioEffectHardLimiter.new())
	for name in LEVELS:
		_streams[name] = load("res://audio/%s.wav" % name)
	for i in VOICES:
		var voice := AudioStreamPlayer.new()
		add_child(voice)
		_voices.append(voice)
	_engine = _loop("engine")
	_drift = _loop("drift")
	_laser = _loop("laser")
	for name in ["flight", "fight", "hangar"]:
		_music[name] = _loop("music_" + name)
		_mix[name] = 0.0


func _loop(name: String) -> AudioStreamPlayer:
	var stream: AudioStreamWAV = load("res://audio/%s.wav" % name)
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_end = roundi(stream.get_length() * stream.mix_rate)
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.volume_linear = 0.0
	add_child(player)
	return player


## strength turns one playing down, for things far away.
func play(name: String, strength := 1.0, pitch := 1.0) -> void:
	if effects_volume <= 0.0 or strength <= 0.02:
		return
	if _clock - _last.get(name, -10.0) < GAPS.get(name, 0.0):
		return
	_last[name] = _clock
	played[name] = played.get(name, 0) + 1
	# Take a free voice, or else the one that has been going longest.
	var voice := _voices[_next]
	for i in VOICES:
		var candidate := _voices[(_next + i) % VOICES]
		if not candidate.playing:
			voice = candidate
			break
	_next = (_voices.find(voice) + 1) % VOICES
	voice.stream = _streams[name]
	voice.volume_linear = LEVELS[name] * strength * effects_volume
	voice.pitch_scale = pitch
	voice.play()


## The engine note follows the ship's speed (0 to 1); drifting adds a hiss.
func engine(running: bool, speed: float, throttle: float, drifting: bool) -> void:
	_level(_engine, (0.10 + 0.22 * throttle) * effects_volume if running else 0.0)
	_engine.pitch_scale = 0.7 + 0.8 * clampf(speed, 0.0, 1.5)
	_level(_drift, 0.3 * clampf(speed, 0.0, 1.0) * effects_volume if running and drifting else 0.0)


## The mining laser hums while it cuts, higher the hotter it runs.
func laser(on: bool, heat := 0.0) -> void:
	_level(_laser, 0.28 * effects_volume if on else 0.0)
	_laser.pitch_scale = 0.9 + 0.5 * heat


func _level(player: AudioStreamPlayer, volume: float) -> void:
	player.volume_linear = volume
	if volume > 0.0 and not player.playing:
		player.play()
	elif volume <= 0.0 and player.playing:
		player.stop()


func _process(delta: float) -> void:
	_clock += delta
	for name in _music:
		_mix[name] = move_toward(_mix[name], 1.0 if name == mood else 0.0, delta / FADE)
		_level(_music[name], _mix[name] * 0.55 * music_volume)
