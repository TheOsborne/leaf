extends Node2D
## The whole game: the king asks, you turn around and pray, you turn back and see what happened.
## Layout is in 1536 x 1024 screen pixels. Art can be any resolution: fit() scales it to size.

const Rules := preload("res://rules.gd")
const SCREEN := Vector2(1536, 1024)
const TURN_SCREENS := 3  # how much forest whips past between the king and the statue
const HANDS_AWAY := Vector2(-120, 950)  # where your hands wait, out of sight, while you face the king

const VEIN_TAPER := preload("res://vein_taper.tres")
const VEIN_BREAK := 10  # the path point where a vein snaps, on the wrist. A multiple of 10 keeps the twigs in place.
const KING_SIZE := Vector2(860, 860)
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

@onready var world: Node2D = $World
@onready var fx: Node2D = $World/King/Fx
@onready var king: Sprite2D = $World/King/KingSprite
@onready var text_box: Control = $World/King/TextBox
@onready var line: Label = $World/King/TextBox/Line
@onready var more: Polygon2D = $World/King/TextBox/More
@onready var orb: Label = $World/Statue/OrbView/Orb
@onready var orb_text: TextureRect = $World/Statue/OrbText
@onready var smoke: ColorRect = $World/Statue/Smoke
@onready var praying: Sprite2D = $Hands/Praying
@onready var hands: Array[Node2D] = [$Hands/LeftHand, $Hands/RightHand]
@onready var leaves: Array[Sprite2D] = [$World/King/Leaf1, $World/King/Leaf2, $World/King/Leaf3]
@onready var hands_root: Node2D = $Hands
@onready var whip: ColorRect = $Whip
@onready var dark: ColorRect = $Fade/Dark
@onready var sounds: Node = $Sounds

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
var last_turn := 0.0
var time := 0.0
var leaf_home := []
var king_home := Vector2.ZERO
var spot_power := 0.0  # how brightly the god under your hand is lit
var vein_lines := [[], []]  # per hand, one [arm line, praying line] pair per vein


func _ready() -> void:
	fit($World/King/Bg, SCREEN * 1.04)  # spare edge for when the screen shakes
	fit($World/Statue/Bg, SCREEN)
	fit($World/Statue/Grove, SCREEN)
	orb_text.texture = $World/Statue/OrbView.get_texture()
	_grow_forest()
	king_home = king.position
	for leaf in leaves:
		fit(leaf, LEAF_SIZE)
		leaf_home.append(leaf.position)
	for hand in 2:
		_make_veins(hand)
	add_child(preload("res://drums.gd").new())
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
	for thing: CanvasItem in [$World/King/Bg, $World/King/Sun, king] + leaves:
		thing.modulate = Color.WHITE
	for i in leaves.size():
		leaves[i].position = leaf_home[i]
	dark.color = Color.BLACK
	await fade(0.0, 3.0)

	for i in data.puzzles.size():
		round_index = i
		await play_round(data.puzzles[i])
		if is_over():
			await lose()
			return
	await win()


## Your last blood may be spent on the final round, but not before it.
func is_over() -> bool:
	var final_round: bool = round_index == data.puzzles.size() - 1
	return leaves_left == 0 or (veins[0] + veins[1] == 0 and not final_round)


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
	if not is_over():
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
	sounds.play("orb")
	orb.text = text
	orb_text.material.set_shader_parameter("reveal", 0.0)
	var appear := create_tween()
	appear.tween_property(smoke.material, "shader_parameter/surge", 1.0, 0.7)
	appear.tween_property(smoke.material, "shader_parameter/surge", 0.0, 1.8)
	appear.parallel().tween_property(orb_text.material, "shader_parameter/reveal", 1.0, 1.8)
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
	_look_at_point(get_viewport().get_mouse_position())  # the mouse may already rest on a god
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
	sounds.play("pray")
	active = -1


## Spend a vein: this hand can't be hurt this round. It can't be undone.
func cut() -> void:
	if cuts[active] or veins[active] == 0:
		return
	cuts[active] = true
	veins[active] -= 1
	var parts: Array = vein_lines[active][veins[active]][0].get_children()
	var sap: CPUParticles2D = hands[active].get_node("Sap")
	sap.position = parts[0].position + parts[0].points[VEIN_BREAK]
	sap.restart()
	sounds.play("cut")
	hands[active].modulate = Color(1.08, 1.06, 0.72)
	_show_veins()
	for half: Line2D in parts.slice(1):
		var recoil := create_tween().set_parallel().set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
		recoil.tween_property(half, "scale", half.scale, 0.8).from(Vector2.ONE)
		recoil.tween_property(half, "rotation", half.rotation, 0.8).from(0.0)


func drop_leaf() -> void:
	leaves_left -= 1
	sounds.play("leaf")
	var leaf := leaves[leaves_left]
	var fall := create_tween().set_parallel()
	fall.tween_property(leaf, "position", leaf.position + Vector2(-140, 1100), 2.2).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	fall.tween_property(leaf, "modulate", Color(0.7, 0.5, 0.3), 1.0)


func lose() -> void:
	outcome = "lost"
	var burning := randf() < 0.5
	var night := create_tween().set_parallel()
	for thing: CanvasItem in [$World/King/Bg, $World/King/Sun, king] + leaves:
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


## Whip round to the statue (1) or the king (0): lean back, snap, swing a little too far, settle.
func turn_to(side: float) -> void:
	var way := signf(side - turn)
	sounds.play("turn")
	var swing := create_tween()
	swing.tween_property(self, "turn", turn - way * 0.01, 0.11).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	swing.tween_property(self, "turn", side + way * 0.017, 0.36).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	swing.tween_property(self, "turn", side, 0.34).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	# Your hands are part of you, so they don't slide with the view: they drop away or swing up.
	var reach := create_tween()
	if side == 1.0:
		hands_root.position = HANDS_AWAY * Vector2(-1, 1)
		reach.tween_property(hands_root, "position", Vector2.ZERO, 0.6).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT).set_delay(0.3)
	else:
		reach.tween_property(hands_root, "position", HANDS_AWAY, 0.26).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await swing.finished


## Fills the space the view whips through: mirrored copies of the grove, darkening toward the
## statue, with near trunks and leaves that flash past. The leaves are what turn into speed streaks.
func _grow_forest() -> void:
	var between := $World/Between
	for tile in range(-1, TURN_SCREENS + 2):
		var trees := Sprite2D.new()
		trees.texture = $World/King/Bg.texture
		trees.flip_h = tile % 2 != 0
		trees.position = SCREEN * Vector2(tile + 0.5, 0.5)
		trees.modulate = Color.WHITE.lerp($World/Statue/Grove.modulate, clampf(tile / float(TURN_SCREENS), 0.0, 1.0))
		fit(trees, SCREEN)
		between.add_child(trees)
	for x: int in [1900, 2420, 2700, 3350, 3780, 4200]:
		var trunk := Polygon2D.new()
		var width := 90.0 + x % 170
		trunk.polygon = PackedVector2Array([Vector2(x, 0), Vector2(x + width, 0), Vector2(x + width + 50, SCREEN.y), Vector2(x - 50, SCREEN.y)])
		trunk.color = Color("152222")
		between.add_child(trunk)
	var random := RandomNumberGenerator.new()
	random.seed = 4  # the same forest every time
	for i in 70:
		var leaf := Sprite2D.new()
		leaf.texture = leaves[0].texture
		leaf.position = Vector2(random.randf_range(1900, 4250), random.randf_range(-20, SCREEN.y))
		leaf.rotation = random.randf_range(0, TAU)
		fit(leaf, LEAF_SIZE * random.randf_range(0.12, 0.42))
		leaf.modulate = [Color(1.0, 1.0, 1.0), Color(1.5, 1.4, 1.0), Color(1.6, 1.15, 0.7), Color(0.6, 0.75, 0.7)][i % 4]
		between.add_child(leaf)


func _show_whip(delta: float) -> void:
	var screens_per_second := (turn - last_turn) * TURN_SCREENS / delta
	last_turn = turn
	var smear := clampf(screens_per_second / 45.0, -0.4, 0.4)
	whip.visible = absf(smear) > 0.002
	whip.material.set_shader_parameter("smear", smear)
	whip.material.set_shader_parameter("bend", minf(absf(smear) * 1.4, 0.4))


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
	_show_whip(delta)
	var facing_king := turn == 0.0
	var facing_statue := turn == 1.0
	$World/Between.visible = not facing_king and not facing_statue
	$World/King.visible = not facing_statue
	$World/Statue.visible = not facing_king
	hands_root.visible = not facing_king
	world.position = Vector2(-SCREEN.x * TURN_SCREENS * turn, 0) + fx.shake() * clampf(1.0 - turn, 0.0, 1.0)
	for i in leaves.size():
		leaves[i].rotation = [-0.25, 0.0, 0.25][i] + sin(time * 0.8 + i * 2.0) * 0.04
	more.modulate.a = 0.6 + 0.4 * sin(time * 4.0)
	var stone: ShaderMaterial = $World/Statue/Bg.material
	var on_god := active >= 0 and aim >= 0
	if on_god:
		stone.set_shader_parameter("spot", GOD_AREA[aim].get_center() / SCREEN)
	spot_power = lerpf(spot_power, 0.35 if on_god else 0.0, 1.0 - exp(-8.0 * delta))
	stone.set_shader_parameter("spot_power", spot_power)
	if active >= 0:
		var target: Vector2 = TOUCH[aim] if aim >= 0 else HAND_REST[active]
		hands[active].position = hands[active].position.lerp(target, 1.0 - exp(-12.0 * delta))
		# The veins throb when the pointer is over the wrist: the only hint that you can cut.
		var throb := 1.0 + (0.8 + 0.5 * sin(time * 9.0) if over_wrist and not cuts[active] else 0.0)
		for pair in vein_lines[active]:
			for part: Line2D in pair[0].get_children():
				part.width = 9.0 * throb


## Three veins on each forearm, plus the same three on the praying hands.
func _make_veins(hand: int) -> void:
	for i in 3:
		var arm := _vein([Vector2(368, 600), Vector2(424, 690), Vector2(460, 790), Vector2(524, 900), Vector2(564, 1010), Vector2(624, 1130)], Vector2((i - 1) * 42, (i - 1) * -20) - PALM, 9.0)
		hands[hand].get_node("Veins").add_child(arm)
		var side := -1.0 if hand == 0 else 1.0
		var small := _vein([Vector2(70 * side, 285), Vector2(112 * side, 330), Vector2(150 * side, 390), Vector2(205 * side, 450), Vector2(250 * side, 520)], Vector2((14 + (i - 1) * 24) * side, (i - 1) * -16), 5.5)
		praying.get_node("Veins").add_child(small)
		vein_lines[hand].append([arm, small])


## A vein that wanders. Its children are the whole vein, then the two halves it snaps into. White, so modulate colors all of it.
func _vein(points: Array, offset: Vector2, width: float) -> Node2D:
	var path := PackedVector2Array()
	for i in points.size() - 1:
		var from: Vector2 = points[i]
		for step in 6:
			var wander := Vector2(sin((path.size() + offset.x) * 0.9) * width * 0.4, 0)
			path.append(offset + wander + from.cubic_interpolate(points[i + 1], points[maxi(i - 1, 0)], points[mini(i + 2, points.size() - 1)], step / 6.0))
	var vein := Node2D.new()
	vein.add_child(_stem(path, width, path[0]))
	var hand_half := _stem(path.slice(0, VEIN_BREAK + 1), width, path[0])
	var arm_half := _stem(path.slice(VEIN_BREAK), width, path[-1])
	hand_half.rotation = 0.08
	arm_half.rotation = -0.04
	for half: Line2D in [hand_half, arm_half]:
		half.scale = Vector2.ONE * 0.82
		vein.add_child(half)
	return vein


## A leaf vein: it tapers, glows a little and sends twigs toward the hand. It shrinks and turns around its anchor.
func _stem(path: PackedVector2Array, width: float, anchor: Vector2) -> Line2D:
	path = Transform2D(0.0, -anchor) * path
	var stem := _strand(path, width)
	stem.position = anchor
	var glow := _strand(path, width * 2.8)
	glow.default_color = Color(1, 1, 1, 0.2)
	stem.add_child(glow)
	for i in range(5, path.size() - 1, 5):
		var up := (path[i - 4] - path[i]).normalized() * width
		var side := 1.0 if i % 2 else -1.0
		stem.add_child(_strand([path[i], path[i] + up.rotated(side * 0.6) * 3.0, path[i] + up.rotated(side * 0.4) * 6.0], width * 0.5))
	return stem


func _strand(path: PackedVector2Array, width: float) -> Line2D:
	var strand := Line2D.new()
	strand.points = path
	strand.width = width
	strand.width_curve = VEIN_TAPER
	strand.default_color = Color.WHITE
	strand.joint_mode = Line2D.LINE_JOINT_ROUND
	strand.begin_cap_mode = Line2D.LINE_CAP_ROUND
	strand.end_cap_mode = Line2D.LINE_CAP_ROUND
	return strand


func _show_veins() -> void:
	for hand in 2:
		for i in 3:
			var whole: bool = i < veins[hand]
			for vein: Node2D in vein_lines[hand][i]:
				vein.modulate = SAP if whole else SPENT
				for part in 3:
					vein.get_child(part).visible = whole == (part == 0)
			# The left hand has left the prayer once it starts choosing.
			vein_lines[hand][i][1].visible = hand == 1 or praying.texture == HANDS_PRAYING
