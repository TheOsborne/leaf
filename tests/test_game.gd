extends SceneTree
## Checks the rules, then plays whole games with real clicks. Run:
## godot --headless --path . --script tests/test_game.gd

const Rules := preload("res://rules.gd")
const Sounds := preload("res://sounds.gd")
const GODS := ["rain", "wind", "sun", "earth"]
var game: Node
var heard := {}  # every sound that has played, by name


func check(ok: bool, what: String) -> void:
	if not ok:
		printerr("FAILED: ", what)
		quit(1)


func click(at: Vector2) -> void:
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.position = at
		root.push_input(event, true)


## plan(game) returns {picks, cuts} for the current round.
func play(plan: Callable) -> Dictionary:
	game = load("res://main.tscn").instantiate()
	# Moods are random and some draws can't be won, so always use each puzzle's easiest one.
	for puzzle in game.data.puzzles:
		var easiest: Array = puzzle.moods.duplicate()
		easiest.sort_custom(func(a, b): return best(puzzle.need, a).cuts.count(true) < best(puzzle.need, b).cuts.count(true))
		puzzle.moods = [easiest[0]]
	root.add_child(game)
	await process_frame
	add_stand_ins()
	var give_up := Time.get_ticks_msec() + 20000
	while game.outcome == "" and Time.get_ticks_msec() < give_up:
		if game.active < 0:
			click(Vector2(768, 100))
		else:
			var hand: int = game.active
			var move: Dictionary = plan.call(game)
			if move.cuts[hand]:
				click(game.WRIST[hand].get_center())
			click(game.TOUCH[move.picks[hand]])
		await process_frame
		check_arms()
		check_veins()
		listen()
	var end := {"outcome": game.outcome, "round": game.round_index + 1, "leaves": game.leaves_left, "veins": game.veins}
	game.queue_free()
	await process_frame
	return end


## The test must not depend on which audio files exist, so every sound is a second of silence.
func add_stand_ins() -> void:
	var second := PackedByteArray()
	second.resize(44100)
	for sound: String in Sounds.ONCE + Sounds.LOOPS:
		var silence := AudioStreamWAV.new()
		silence.data = second
		game.sounds.add(sound, silence)


func listen() -> void:
	for sound: String in game.sounds.players:
		if game.sounds.players[sound].playing:
			heard[sound] = true


## The games above never anger every god, so show all four disasters at once, then end them.
func check_disasters() -> void:
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	add_stand_ins()
	game.fx.play([], GODS)
	for frame in 3:
		await process_frame
	listen()
	game.fx.stop()
	await create_timer(Sounds.FADE * 2.0).timeout
	for god: String in GODS:
		check(not game.sounds.players[god + "_disaster"].playing, "the %s disaster sound stops" % god)
	game.queue_free()
	await process_frame


## Each arm is cut off where its picture ends. That edge must always be below the screen.
func check_arms() -> void:
	for arm: Sprite2D in [game.praying, game.hands[0].get_node("Art"), game.hands[1].get_node("Art")]:
		if arm.is_visible_in_tree():
			var bottom: float = (arm.global_transform * arm.get_rect().end).y
			check(bottom >= game.SCREEN.y, "%s shows its cut end at y = %d" % [arm.get_path(), bottom])


## A spent vein is two halves with a gap between them. The rest are whole.
func check_veins() -> void:
	for hand in 2:
		for i in 3:
			for vein: Node2D in game.vein_lines[hand][i]:
				var parts := vein.get_children()
				var whole: bool = i < game.veins[hand]
				if game.turn > 0.0:  # facing the king, the hands are out of sight
					check(parts.map(func(part): return part.visible) == [whole, not whole, not whole], "vein %d of hand %d breaks when it is spent" % [i, hand])
				else:
					var gap: float = (parts[1].transform * parts[1].points[-1]).distance_to(parts[2].transform * parts[2].points[0])
					check(gap > 20.0, "the halves of a vein end up apart")


## The picks that solve a puzzle with the fewest cuts.
func best(need: Array, moods: String) -> Dictionary:
	for cuts in [[false, false], [true, false], [false, true], [true, true]]:
		for left in 2:
			for right in [2, 3]:
				if Rules.resolve(GODS, moods, need, [left, right], cuts).ok:
					return {"picks": [left, right], "cuts": cuts}
	return {}


func best_now(g: Node) -> Dictionary:
	return best(g.data.puzzles[g.round_index].need, g.moods)


func _initialize() -> void:
	var none := [false, false]
	var r := Rules.resolve(GODS, "JWCC", ["rain"], [0, 2], none)
	check(r.ok and r.angered.is_empty(), "praying to a jealous god is safe")
	r = Rules.resolve(GODS, "JWCC", ["wind"], [1, 2], none)
	check(not r.ok and r.angered == ["wind", "rain"], "wrath and a skipped jealous god both strike")
	r = Rules.resolve(GODS, "JWCC", ["wind"], [1, 2], [true, false])
	check(r.ok and r.blessed == ["wind", "sun"], "a cut calms the whole branch")
	r = Rules.resolve(GODS, "CCCC", ["rain"], [1, 2], [true, true])
	check(not r.ok and r.angered.is_empty(), "a cut does not fix the wrong god")

	Engine.time_scale = 25.0
	var end := await play(best_now)
	print("best play: ", end)
	check(end.outcome == "won" and end.round == 10 and end.leaves == 3, "best play wins with every leaf")
	end = await play(func(_g): return {"picks": [1, 3], "cuts": none})
	print("always wind and earth: ", end)
	check(end.outcome == "lost" and end.leaves == 0, "losing three leaves ends the game")
	end = await play(func(g): return {"picks": best_now(g).picks, "cuts": [true, true]})
	print("always cutting: ", end)
	check(end.outcome == "lost" and end.round == 3 and end.veins == [0, 0], "running out of veins ends the game")
	end = await play(func(g): return {"picks": best_now(g).picks, "cuts": [true, true] if g.round_index == 0 else best_now(g).cuts})
	print("last veins in the last round: ", end)
	check(end.outcome == "won" and end.veins == [0, 0], "spending the last veins in the last round still wins")
	await check_disasters()
	for sound: String in Sounds.ONCE + Sounds.LOOPS:
		check(sound in heard, "the %s sound plays" % sound)
	await process_frame  # a failed check has quit by now, so "done" means all passed
	print("done")
	quit()
