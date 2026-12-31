extends Node
## Every sound except the music. Put a file named below in res://audio/ and it plays; until then
## it is silent. The game calls play() for ONCE sounds. LOOPS follow what is happening in the game.

const ONCE := ["cut", "leaf", "pray", "turn", "orb"]
const LOOPS := ["forest", "king", "rain_blessing", "rain_disaster", "wind_blessing", "wind_disaster",
	"sun_blessing", "sun_disaster", "earth_blessing", "earth_disaster"]
const TYPES := [".ogg", ".wav", ".mp3"]
const FADE := 0.3  # seconds for a loop to fade in or out

var players := {}  # by name, only the sounds that have a file
var levels := {}  # how far each loop has faded in, 0 to 1

@onready var game := get_parent()


func _ready() -> void:
	for sound: String in ONCE + LOOPS:
		for type: String in TYPES:
			var path := "res://audio/" + sound + type
			if ResourceLoader.exists(path):
				add(sound, load(path))
				break


func add(sound: String, stream: AudioStream) -> void:
	if sound in LOOPS and "loop" in stream:
		stream.loop = true  # no gap; .wav has no such switch, so _loop() restarts it instead
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.max_polyphony = 2  # so the second prayer doesn't cut off the first
	add_child(player)
	players[sound] = player


func play(sound: String) -> void:
	if sound in players:
		players[sound].play()


func _process(delta: float) -> void:
	# The forest holds its breath from the second prayer until you turn back.
	_loop("forest", game.picks[1] < 0 or game.turn != 1.0, delta)
	_loop("king", game.text_box.visible and game.line.visible_ratio < 1.0, delta)
	for god: String in game.gods:
		_loop(god + "_blessing", god in game.fx.blessed, delta)
		_loop(god + "_disaster", god in game.fx.angered or (god == "sun" and game.fx.fire), delta)


func _loop(sound: String, on: bool, delta: float) -> void:
	if sound not in players:
		return
	var player: AudioStreamPlayer = players[sound]
	levels[sound] = move_toward(levels.get(sound, 0.0), float(on), delta / FADE)
	player.volume_linear = levels[sound] * (1.0 - game.dark.color.a)  # fades with the screen
	if levels[sound] == 0.0:
		player.stop()
	elif not player.playing:
		player.play()
