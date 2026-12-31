extends Node2D
## The whole game: the king asks, you turn around and pray, you turn back and see what happened.
## Layout is in 1536 x 1024 screen pixels. Art can be any resolution: fit() scales it to size.

const Rules := preload("res://rules.gd")
const SCREEN := Vector2(1536, 1024)

const KING_SIZE := Vector2(614, 614)
const LEAF_SIZE := Vector2(512, 768)
const PRAYING_SIZE := Vector2(512, 512)
const HAND_SIZE := Vector2(1024, 1536)  # before the hand node's own 60% scale
const PALM := Vector2(320, 300)  # where the palm is in the left hand images

# Per god, in puzzles.json order. TOUCH is where the palm lands: below the face in statue.png.
const TOUCH := [Vector2(331, 385), Vector2(348, 780), Vector2(1205, 375), Vector2(1205, 775)]
const GOD_AREA := [Rect2(170, 20, 360, 425), Rect2(110, 455, 375, 400), Rect2(1040, 20, 340, 425), Rect2(1052, 455, 375, 400)]
const HAND_REST := [Vector2(490, 680), Vector2(1046, 680)]
const WRIST := [Rect2(490, 820, 210, 204), Rect2(836, 820, 210, 204)]

const SAP := Color("8fc436")
const SPENT := Color("4a4030")

const KING_ART := {
	"idle": preload("res://art/king_idle.png"),
	"talk": preload("res://art/king_talk.png"),
	"pleased": preload("res://art/king_pleased.png"),
	"angry": preload("res://art/king_angry.png"),
}
const HANDS_PRAYING := preload("res://art/hands_praying.png")
const RIGHT_PRAYING := preload("res://art/right_praying.png")
const LEFT_HOVER := preload("res://art/left_hover.png")
const LEFT_TOUCH := preload("res://art/left_touch.png")
const WIND_SOUND := "res://audio/wind.ogg"  # plays on a loop once this file exists

@onready var world: Node2D = $World
@onready var fx: Node2D = $World/King/Fx
@onready var king: Sprite2D = $World/King/KingSprite
@onready var text_box: Control = $World/King/TextBox
@onready var line: Label = $World/King/TextBox/Line
@onready var more: Polygon2D = $World/King/TextBox/More
@onready var orb: Label = $World/Statue/Orb
@onready var smoke: ColorRect = $World/Statue/Smoke
@onready var praying: Sprite2D = $World/Statue/Praying
@onready var hands: Array[Node2D] = [$World/Statue/LeftHand, $World/Statue/RightHand]
@onready var leaves: Array[Sprite2D] = [$World/King/Leaf1, $World/King/Leaf2, $World/King/Leaf3]
@onready var dark: ColorRect = $Fade/Dark

var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://puzzles.json"))
var gods: Array = data.gods

var round_index := 0
var moods := ""
var leaves_left := 0
var veins := [0, 0]
var picks := [-1, -1]
var cuts := [false, false]
var outcome := ""  # "won" or "lost" once a game ends

var active := -1  # the hand that is choosing, or -1
var aim := -1  # the god it hovers over, or -1
var over_wrist := false
var clicked := false
var turn := 0.0  # 0 faces the king, 1 faces the statue
var time := 0.0
var leaf_home := []
var king_home := Vector2.ZERO
var vein_lines := [[], []]  # per hand, one [arm line, praying line] pair per vein


func _ready() -> void:
	fit($World/King/Bg, SCREEN * 1.04)  # spare edge for when the screen shakes
	fit($World/Statue/Bg, SCREEN)
	fit($World/Statue/Grove, SCREEN)
	king_home = king.position
	for leaf in leaves:
		fit(leaf, LEAF_SIZE)
		leaf_home.append(leaf.position)
	for hand in 2:
		_make_veins(hand)
	if ResourceLoader.exists(WIND_SOUND):
		var wind := AudioStreamPlayer.new()
		wind.stream = load(WIND_SOUND)
		wind.finished.connect(wind.play)
		add_child(wind)
		wind.play()
	while true:
		await play_game()


func play_game() -> void:
	outcome = ""
	leaves_left = int(data.leaves)
	veins = [int(data.veins_per_hand), int(data.veins_per_hand)]
	fx.stop()
	text_box.hide()
	king.position = king_home
	set_king("idle")
	for thing: CanvasItem in [$World/King/Bg, king] + leaves:
		thing.modulate = Color.WHITE
	for i in leaves.size():
		leaves[i].position = leaf_home[i]
	dark.color = Color.BLACK
	await fade(0.0, 3.0)

	for i in data.puzzles.size():
		round_index = i
		await play_round(data.puzzles[i])
		if leaves_left == 0 or veins[0] + veins[1] == 0:
			await lose()
			return
	await win()


func play_round(puzzle: Dictionary) -> void:
	moods = puzzle.moods.pick_random()
	picks = [-1, -1]
	cuts = [false, false]
	await king_says(puzzle.king)
	await wait_click()
	text_box.hide()

	_ready_hands()
	await turn_to(1.0)
	await orb_says(puzzle.orb)
	for hand in 2:
		await choose(hand)
	await pause(0.9)

	var result := Rules.resolve(gods, moods, puzzle.need, picks, cuts)
	fx.play(result.blessed, result.angered)
	set_king("pleased" if result.ok else "angry")
	await turn_to(0.0)
	orb.text = ""
	if not result.ok:
		await pause(0.8)
		drop_leaf()
	await pause(1.6)
	if leaves_left > 0 and veins[0] + veins[1] > 0:
		await wait_click()
		fx.stop()


func king_says(text: String) -> void:
	line.text = text
	line.visible_ratio = 0.0
	more.hide()
	text_box.show()
	clicked = false
	var typing := create_tween()
	typing.tween_property(line, "visible_ratio", 1.0, text.length() * 0.045)
	while typing.is_running() and not clicked:
		set_king("talk" if fmod(time, 0.24) < 0.12 else "idle")
		await get_tree().process_frame
	typing.kill()
	line.visible_ratio = 1.0
	more.show()
	set_king("idle")


func orb_says(text: String) -> void:
	orb.text = text
	orb.material.set_shader_parameter("reveal", 0.0)
	var appear := create_tween()
	appear.tween_property(smoke.material, "shader_parameter/surge", 1.0, 0.7)
	appear.tween_property(smoke.material, "shader_parameter/surge", 0.0, 1.8)
	appear.parallel().tween_property(orb.material, "shader_parameter/reveal", 1.0, 1.8)
	await appear.finished


## Let one hand choose a god. The other hand keeps praying, or stays on its god.
func choose(hand: int) -> void:
	aim = -1
	over_wrist = false
	hands[hand].position = HAND_REST[hand] + Vector2(0, 420)
	hands[hand].show()
	praying.texture = RIGHT_PRAYING
	fit(praying, PRAYING_SIZE)
	praying.visible = hand == 0
	active = hand
	_show_veins()
	while active == hand:
		await get_tree().process_frame


func _ready_hands() -> void:
	praying.texture = HANDS_PRAYING
	fit(praying, PRAYING_SIZE)
	praying.show()
	for hand in 2:
		hands[hand].hide()
		hands[hand].modulate = Color.WHITE
		_set_hand_art(hand, LEFT_HOVER)
	_show_veins()


func _input(event: InputEvent) -> void:
	var press: bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT
	if active < 0:
		if press or event.is_action_pressed("ui_accept"):
			clicked = true
	elif press:
		_look_at_point(event.position)
		if over_wrist:
			cut()
		elif aim >= 0:
			pray()
	elif event is InputEventMouseMotion:
		_look_at_point(event.position)
	elif event.is_action_pressed("ui_up"):
		aim = active * 2
	elif event.is_action_pressed("ui_down"):
		aim = active * 2 + 1
	elif event.is_action_pressed("ui_accept") and aim >= 0:
		pray()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_C:
		cut()


func _look_at_point(point: Vector2) -> void:
	aim = -1
	for god in [active * 2, active * 2 + 1]:
		if GOD_AREA[god].has_point(point):
			aim = god
	over_wrist = WRIST[active].has_point(point)


func pray() -> void:
	picks[active] = aim
	_set_hand_art(active, LEFT_TOUCH)
	active = -1


## Spend a vein: this hand can't be hurt this round. It can't be undone.
func cut() -> void:
	if cuts[active] or veins[active] == 0:
		return
	cuts[active] = true
	veins[active] -= 1
	hands[active].get_node("Sap").restart()
	hands[active].modulate = Color(1.08, 1.06, 0.72)
	_show_veins()


func drop_leaf() -> void:
	leaves_left -= 1
	var leaf := leaves[leaves_left]
	var fall := create_tween().set_parallel()
	fall.tween_property(leaf, "position", leaf.position + Vector2(-140, 1100), 2.2).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	fall.tween_property(leaf, "modulate", Color(0.7, 0.5, 0.3), 1.0)


func lose() -> void:
	outcome = "lost"
	var burning := randf() < 0.5
	var night := create_tween().set_parallel()
	for thing: CanvasItem in [$World/King/Bg, king] + leaves:
		night.tween_property(thing, "modulate", Color(0.16, 0.18, 0.28), 1.6)
	await night.finished
	fx.play([], [] if burning else ["wind"], burning)
	await pause(1.6)
	if not burning:
		var blown := create_tween().set_parallel()
		for thing: Node2D in [king] + leaves:
			blown.tween_property(thing, "position:x", thing.position.x + 1900.0, 0.9).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_CUBIC)
		await blown.finished
	await fade(1.0, 1.8)
	await pause(2.0)


func win() -> void:
	outcome = "won"
	set_king("pleased")
	fx.play(gods, [])
	await pause(4.0)
	dark.color = Color("f0e4be", 0.0)
	await fade(1.0, 4.0)
	await wait_click()


func wait_click() -> void:
	clicked = false
	while not clicked:
		await get_tree().process_frame


func pause(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func fade(alpha: float, seconds: float) -> void:
	var tween := create_tween()
	tween.tween_property(dark, "color:a", alpha, seconds)
	await tween.finished


func turn_to(side: float) -> void:
	var tween := create_tween()
	tween.tween_property(self, "turn", side, 0.7).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	await tween.finished


func set_king(pose: String) -> void:
	king.texture = KING_ART[pose]
	fit(king, KING_SIZE)


func fit(sprite: Sprite2D, size: Vector2) -> void:
	var ratio := size / sprite.texture.get_size()
	sprite.scale = Vector2.ONE * maxf(ratio.x, ratio.y)


func _set_hand_art(hand: int, art: Texture2D) -> void:
	var sprite: Sprite2D = hands[hand].get_node("Art")
	sprite.texture = art
	sprite.position = -PALM
	fit(sprite, HAND_SIZE)


func _process(delta: float) -> void:
	time += delta
	$World/King.visible = turn < 1.0
	$World/Statue.visible = turn > 0.0
	world.position = Vector2(-SCREEN.x * turn, 0) + fx.shake() * (1.0 - turn)
	for i in leaves.size():
		leaves[i].rotation = [-0.25, 0.0, 0.25][i] + sin(time * 0.8 + i * 2.0) * 0.04
	more.modulate.a = 0.6 + 0.4 * sin(time * 4.0)
	if active >= 0:
		var target: Vector2 = TOUCH[aim] if aim >= 0 else HAND_REST[active]
		hands[active].position = hands[active].position.lerp(target, 1.0 - exp(-12.0 * delta))
		# The veins throb when the pointer is over the wrist: the only hint that you can cut.
		var throb := 1.0 + (0.8 + 0.5 * sin(time * 9.0) if over_wrist and not cuts[active] else 0.0)
		for pair in vein_lines[active]:
			pair[0].width = 13.0 * throb


## Three veins on each forearm, plus the same three on the praying hands.
func _make_veins(hand: int) -> void:
	for i in 3:
		var arm := _vein([Vector2(355, 545), Vector2(388, 640), Vector2(440, 740), Vector2(480, 850), Vector2(535, 960), Vector2(575, 1080)], Vector2(i * 48, i * -14) - PALM, 13.0)
		hands[hand].get_node("Veins").add_child(arm)
		var side := -1.0 if hand == 0 else 1.0
		var small := _vein([Vector2(70 * side, 285), Vector2(112 * side, 330), Vector2(150 * side, 390), Vector2(205 * side, 450), Vector2(250 * side, 520)], Vector2((14 + (i - 1) * 24) * side, (i - 1) * -16), 8.0)
		praying.get_node("Veins").add_child(small)
		vein_lines[hand].append([arm, small])


func _vein(points: Array, offset: Vector2, width: float) -> Line2D:
	var vein := Line2D.new()
	for point: Vector2 in points:
		vein.add_point(point + offset)
	vein.width = width
	vein.joint_mode = Line2D.LINE_JOINT_ROUND
	vein.begin_cap_mode = Line2D.LINE_CAP_ROUND
	vein.end_cap_mode = Line2D.LINE_CAP_ROUND
	return vein


func _show_veins() -> void:
	for hand in 2:
		for i in 3:
			for vein: Line2D in vein_lines[hand][i]:
				vein.default_color = SAP if i < veins[hand] else SPENT
			# The left hand has left the prayer once it starts choosing.
			vein_lines[hand][i][1].visible = hand == 1 or praying.texture == HANDS_PRAYING
