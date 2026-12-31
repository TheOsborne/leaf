extends Node
## The music: a recorded heartbeat and two drums made in code. It only watches the game it is a child of:
## fewer veins = faster, fewer leaves = more drums, silence before each verdict.

# Nine beats cut from "Heart Beating" by michorvath, CC0: https://freesound.org/s/273150/
const HEARTBEATS := [
	preload("res://audio/heart_1.wav"),
	preload("res://audio/heart_2.wav"),
	preload("res://audio/heart_3.wav"),
	preload("res://audio/heart_4.wav"),
	preload("res://audio/heart_5.wav"),
	preload("res://audio/heart_6.wav"),
	preload("res://audio/heart_7.wav"),
	preload("res://audio/heart_8.wav"),
	preload("res://audio/heart_9.wav"),
]
const RATE := 44100
const STEPS := 8  # steps in a bar, two per beat
const BONE_CHANCE := [0.0, 0.2, 0.5, 0.3, 0.0, 0.6, 0.3, 0.5]  # per step, so it never loops

var hearts := HEARTBEATS.map(_player)
var drum := _player(_drum(1.6, 125.0, 52.0, 3.6, 0.3))
var bone := _player(_drum(0.12, 940.0, 720.0, 45.0, 0.35))

var beat := 0  # the last heartbeat used, so none plays twice in a row
var step := 0
var wait := 0.0  # seconds until the next step
var held := false  # true from the second prayer until the king shows the result
var slowing := 1.0  # grows after a loss, until the heart stops

@onready var game := get_parent()


func _process(delta: float) -> void:
	var holding: bool = game.picks[1] >= 0 and game.turn > 0.0
	if held and not holding:
		_hit(drum, -2.0, 0.8)
		step = 0
		wait = 1.6
	held = holding
	if held:
		return
	wait -= delta
	if wait > 0.0:
		return
	if game.outcome == "lost":
		slowing *= 1.12
	elif game.outcome == "":
		slowing = 1.0
	if slowing > 3.0:
		return
	wait = 60.0 / bpm() / 2.0 * slowing * randf_range(0.97, 1.03)
	_play_step()
	step = (step + 1) % STEPS


## 54 with all six veins, 104 on the last one.
func bpm() -> float:
	return 114.0 - 10.0 * clampi(game.veins[0] + game.veins[1], 1, 6)


func _play_step() -> void:
	var facing_statue: bool = game.turn > 0.5
	if step % 4 == 0:
		beat = (beat + randi_range(1, hearts.size() - 1)) % hearts.size()
		_hit(hearts[beat], -1.0 if facing_statue else -5.0, 1.0)
	if facing_statue or game.outcome != "":
		return
	var danger: int = 3 if game.round_index == 9 else 3 - game.leaves_left
	if danger >= 1 and (step == 0 or step == 5):
		_hit(drum, -7.0, 1.0 if step == 0 else 1.2)
	if danger >= 2 and randf() < BONE_CHANCE[step]:
		_hit(bone, randf_range(-20.0, -13.0), 1.0)
	if danger >= 3 and step == 7:
		_hit(drum, -9.0, 1.35)


func _hit(player: AudioStreamPlayer, volume: float, pitch: float) -> void:
	player.volume_db = volume + randf_range(-1.0, 1.0)
	player.pitch_scale = pitch * randf_range(0.97, 1.03)
	player.play()


func _player(sound: AudioStreamWAV) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.stream = sound
	player.max_polyphony = 4
	add_child(player)
	return player


## A skin drum: a falling tone, an overtone so laptop speakers can carry it, and a short slap of noise.
func _drum(seconds: float, from_hz: float, to_hz: float, decay: float, slap: float) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	var count := int(seconds * RATE)
	bytes.resize(count * 2)
	var phase := 0.0
	var noise := 0.0
	for i in count:
		var t := float(i) / RATE
		phase += TAU * lerpf(to_hz, from_hz, exp(-t * 28.0)) / RATE
		noise = lerpf(noise, randf_range(-1.0, 1.0), 0.25)
		var tone := (sin(phase) + 0.45 * sin(phase * 2.3) * exp(-t * 9.0)) * exp(-t * decay)
		var ends := minf(t * 500.0, 1.0) * minf((seconds - t) * 50.0, 1.0)  # no clicks
		var level := tanh((tone + noise * slap * 3.0 * exp(-t * 70.0)) * 1.4) * ends
		bytes.encode_s16(i * 2, int(level * 30000.0))
	var sound := AudioStreamWAV.new()
	sound.format = AudioStreamWAV.FORMAT_16_BITS
	sound.mix_rate = RATE
	sound.data = bytes
	return sound
