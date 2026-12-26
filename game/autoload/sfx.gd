extends Node
## Plays sounds by file name from assets/audio. A missing file is silent, not fatal.

const POOL := 12

var _cache := {}
var _players: Array[AudioStreamPlayer] = []
var _loops := {}
var _next := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in POOL:
		var player := AudioStreamPlayer.new()
		player.bus = "Effects"
		add_child(player)
		_players.append(player)


func play(sound: String, volume_db := 0.0, pitch := 1.0, spread := 0.0) -> void:
	var stream := _stream(sound)
	if stream == null:
		return
	var player := _players[_next]
	_next = (_next + 1) % POOL
	player.stream = stream
	player.volume_db = volume_db
	player.pitch_scale = maxf(0.05, pitch + randf_range(-spread, spread))
	player.play()


## Keep a loop running at a level between 0 and 1. It fades instead of cutting.
func loop(sound: String, level: float, bus := "Ambience", pitch := 1.0) -> void:
	if not _loops.has(sound):
		if level <= 0.001:
			return
		var stream := _stream(sound)
		if stream == null:
			return
		if stream is AudioStreamOggVorbis:
			(stream as AudioStreamOggVorbis).loop = true
		var player := AudioStreamPlayer.new()
		player.stream = stream
		player.bus = bus
		player.volume_db = -60.0
		add_child(player)
		player.play()
		_loops[sound] = {"player": player, "level": 0.0, "goal": 0.0}
	_loops[sound]["goal"] = clampf(level, 0.0, 1.0)
	(_loops[sound]["player"] as AudioStreamPlayer).pitch_scale = maxf(0.05, pitch)


func _process(delta: float) -> void:
	for entry: Dictionary in _loops.values():
		entry["level"] = move_toward(entry["level"], entry["goal"], delta * 1.6)
		var player: AudioStreamPlayer = entry["player"]
		player.volume_db = linear_to_db(maxf(entry["level"], 0.0005))
		player.stream_paused = entry["level"] <= 0.0005


func _stream(sound: String) -> AudioStream:
	if not _cache.has(sound):
		var file := "res://assets/audio/%s.ogg" % sound
		_cache[sound] = load(file) if ResourceLoader.exists(file) else null
	return _cache[sound]
