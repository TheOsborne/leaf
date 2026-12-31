extends Node2D
## Everything the gods do behind the king, drawn in code. Each god has a blessing and a disaster.

const SCREEN := Vector2(1536, 1024)
const GROUND := 880.0

var blessed := []
var angered := []
var fire := false
var strength := 0.0
var time := 0.0


func play(good: Array, bad: Array, burning := false) -> void:
	blessed = good
	angered = bad
	fire = burning
	time = 0.0
	strength = 0.0
	create_tween().tween_property(self, "strength", 1.0, 1.2)


func stop() -> void:
	blessed = []
	angered = []
	fire = false
	strength = 0.0


## How far the screen should shake right now, in pixels.
func shake() -> Vector2:
	var power := 14.0 if "earth" in angered else (6.0 if "wind" in angered else 0.0)
	return Vector2(sin(time * 47.0), cos(time * 61.0)) * power * strength


func _process(delta: float) -> void:
	time += delta
	queue_redraw()


## A fixed random number from 0 to 1 for particle i, so particles need no stored state.
func rnd(i: int, salt: int) -> float:
	return fposmod(sin(i * 127.1 + salt * 311.7) * 43758.5453, 1.0)


func _draw() -> void:
	if strength == 0.0:
		return
	if "sun" in blessed: _sunbeams()
	if "sun" in angered: _scorch()
	if "earth" in blessed: _sprouts()
	if "earth" in angered: _rocks()
	if "rain" in blessed: _rain(140, 0.7)
	if "rain" in angered: _flood()
	if "wind" in blessed: _seeds()
	if "wind" in angered: _gale()
	if fire: _flames()


func _rain(count: int, alpha: float) -> void:
	for i in count:
		var y := fposmod(rnd(i, 1) + time * (1.0 + rnd(i, 2) * 0.5), 1.0) * 1100.0 - 60.0
		var at := Vector2(rnd(i, 3) * SCREEN.x, y)
		draw_line(at, at + Vector2(-6, 46), Color(0.7, 0.85, 0.95, alpha * strength), 4.0)


func _flood() -> void:
	_rain(260, 0.7)
	var level := lerpf(SCREEN.y, 640.0, strength)
	var water := PackedVector2Array()
	for x in range(-128, 1665, 64):  # wider than the screen, for when the view swings
		water.append(Vector2(x, level + sin(x * 0.012 + time * 3.0) * 16.0))
	water.append(Vector2(1664, 1100))  # below the waves, even at their lowest
	water.append(Vector2(-128, 1100))
	draw_colored_polygon(water, Color(0.2, 0.38, 0.45, 0.85))


func _sunbeams() -> void:
	for i in 5:
		var x := 150.0 + i * 260.0
		var alpha := (0.16 + 0.05 * sin(time * 1.5 + i)) * strength
		draw_colored_polygon(PackedVector2Array([Vector2(x - 260, 0), Vector2(x - 170, 0),
			Vector2(x + 380, SCREEN.y), Vector2(x + 180, SCREEN.y)]), Color(1.0, 0.88, 0.5, alpha))


func _scorch() -> void:
	draw_rect(Rect2(Vector2.ZERO, SCREEN).grow(128), Color(0.85, 0.3, 0.05, 0.45 * strength))
	_embers(90)


func _embers(count: int) -> void:
	for i in count:
		var y := SCREEN.y - fposmod(rnd(i, 4) + time * (0.25 + rnd(i, 5) * 0.3), 1.0) * SCREEN.y
		var x := rnd(i, 6) * SCREEN.x + sin(time * 2.0 + i) * 24.0
		draw_circle(Vector2(x, y), 3.0 + rnd(i, 7) * 4.0, Color(1.0, 0.65, 0.2, strength))


func _seeds() -> void:
	for i in 40:
		var x := fposmod(rnd(i, 8) + time * (0.1 + rnd(i, 9) * 0.12), 1.0) * 1636.0 - 50.0
		var at := Vector2(x, rnd(i, 10) * 820.0 + sin(time * 1.6 + i) * 30.0)
		var color := Color(0.94, 0.89, 0.75, strength)
		draw_line(at, at + Vector2(4, 22), color, 2.0)
		for spoke in 5:
			draw_line(at, at + Vector2.from_angle(PI + spoke * PI / 4.0) * 13.0, color, 1.5)


func _gale() -> void:
	for i in 70:
		var x := fposmod(rnd(i, 11) + time * (1.2 + rnd(i, 12)), 1.0) * 2200.0 - 400.0
		var at := Vector2(x, rnd(i, 13) * SCREEN.y)
		draw_line(at, at + Vector2(180 + rnd(i, 14) * 200, 10), Color(0.85, 0.9, 0.85, 0.5 * strength), 3.0)


func _sprouts() -> void:
	for i in 26:
		var tall := (50.0 + rnd(i, 15) * 130.0) * strength
		var root := Vector2((i + rnd(i, 16)) * 60.0, GROUND + rnd(i, 17) * 50.0)
		var tip := root + Vector2(sin(time + i) * 8.0, -tall)
		var color := Color("8fa85a")
		draw_line(root, tip, color, 6.0)
		draw_circle(tip + Vector2(-11, 0), 12.0 * strength, color)
		draw_circle(tip + Vector2(11, -5), 12.0 * strength, color)


func _rocks() -> void:
	for i in 26:
		var y := fposmod(rnd(i, 18) + time * (0.5 + rnd(i, 19) * 0.5), 1.0) * 1200.0 - 100.0
		var r := 14.0 + rnd(i, 20) * 34.0
		var rock := PackedVector2Array()
		for corner in 6:
			rock.append(Vector2(rnd(i, 21) * SCREEN.x, y)
				+ Vector2.from_angle(corner * TAU / 6.0 + time * 2.0 + i) * r * (0.75 + rnd(i, corner) * 0.25))
		draw_colored_polygon(rock, Color(0.32, 0.29, 0.24, strength))


func _flames() -> void:
	for layer in 3:
		var color: Color = [Color("8c2f14"), Color("d4621c"), Color("f0b545")][layer]
		for i in 25:
			var x := i * 64.0 + layer * 20.0
			var tall := (520.0 - layer * 150.0) * strength * (0.6 + 0.4 * sin(time * (5.0 + rnd(i, 22) * 4.0) + i * 2.0 + layer))
			draw_colored_polygon(PackedVector2Array([Vector2(x - 70, SCREEN.y),
				Vector2(x + sin(time * 4.0 + i) * 22.0, SCREEN.y - maxf(tall, 20.0)), Vector2(x + 70, SCREEN.y)]), color)
	_embers(60)
