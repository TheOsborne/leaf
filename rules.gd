## The puzzle rules. check_puzzles.py has the same rules in Python: change both together.
## Moods are one letter per god, in puzzles.json order: C calm, W wrathful, J jealous.


## picks and cuts hold one entry per hand. A god index ^ 1 is its neighbor on the same branch.
static func resolve(gods: Array, moods: String, need: Array, picks: Array, cuts: Array) -> Dictionary:
	var blessed := []
	var angered := []
	for hand in 2:
		var pick: int = picks[hand]
		if cuts[hand] or moods[pick] != "W":
			blessed.append(gods[pick])
		else:
			angered.append(gods[pick])
		if not cuts[hand] and moods[pick ^ 1] == "J":
			angered.append(gods[pick ^ 1])
	var prayed := picks.map(func(p): return gods[p])
	var granted := need.all(func(god): return god in prayed)
	return {"ok": granted and angered.is_empty(), "blessed": blessed, "angered": angered}
