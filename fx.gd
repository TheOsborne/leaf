extends Node2D
## Everything the gods do behind the king, painted in art/fx and moved in code. Each god has a blessing and a disaster.

const SCREEN := Vector2(1536, 1024)
const GROUND := 880.0
const RAINDROP := preload("res://art/fx/raindrop.png")
const WATER := preload("res://art/fx/water.png")
const SUNBEAMS := preload("res://art/fx/sunbeams.png")
const SCORCH := preload("res://art/fx/scorch.png")
const EMBER := preload("res://art/fx/ember.png")
const FLAME := preload("res://art/fx/flame.png")
const SEED := preload("res://art/fx/seed.png")
const GUST := preload("res://art/fx/gust.png")
const PLANTS := [preload("res://art/fx/sprout.png"), preload("res://art/fx/sprout_2.png")]
const ROCK := preload("res://art/fx/rock.png")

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


## Draws a picture `width` pixels wide (negative mirrors it), held at `pivot`: 0,0 is its top left, 1,1 its bottom right.
func _stamp(picture: Texture2D, at: Vector2, width: float, tilt: float, color: Color,
		pivot := Vector2(0.5, 0.5), stretch := 1.0, lean := 0.0) -> void:
	var size := width / picture.get_width()
	draw_set_transform_matrix(Transform2D(tilt, Vector2(size, absf(size) * stretch), lean, at))
	draw_texture(picture, -picture.get_size() * pivot, color)
	draw_set_transform_matrix(Transform2D.IDENTITY)


func _rain(count: int, alpha: float) -> void:
	for i in count:
		var y := fposmod(rnd(i, 1) + time * (1.0 + rnd(i, 2) * 0.5), 1.0) * 1100.0 - 60.0
		_stamp(RAINDROP, Vector2(rnd(i, 3) * SCREEN.x, y), 12.0 + rnd(i, 23) * 10.0, 0.13, Color(1, 1, 1, alpha * strength))


func _flood() -> void:
	_rain(260, 0.8)
	for layer in 2:
		var level := lerpf(SCREEN.y + 40.0, 590.0 + layer * 90.0, strength) + sin(time * 1.7 + layer * 2.0) * 14.0
		var drift := fposmod(time * (70.0 if layer else -45.0), WATER.get_width())
		for copy in range(-2, 2):  # wider than the screen, for when the view swings
			draw_texture(WATER, Vector2(drift + copy * WATER.get_width(), level), Color.WHITE if layer else Color(0.72, 0.8, 0.82))


func _sunbeams() -> void:
	draw_texture_rect(SUNBEAMS, Rect2(Vector2.ZERO, SCREEN).grow(24), false, Color(1, 1, 1, (0.88 + 0.12 * sin(time * 1.5)) * strength))


func _scorch() -> void:
	draw_texture_rect(SCORCH, Rect2(Vector2.ZERO, SCREEN).grow(24), false, Color(1, 1, 1, (0.92 + 0.08 * sin(time * 7.0)) * strength))
	_embers(90)


func _embers(count: int) -> void:
	for i in count:
		var y := SCREEN.y - fposmod(rnd(i, 4) + time * (0.25 + rnd(i, 5) * 0.3), 1.0) * SCREEN.y
		var x := rnd(i, 6) * SCREEN.x + sin(time * 2.0 + i) * 24.0
		_stamp(EMBER, Vector2(x, y), 14.0 + rnd(i, 7) * 22.0, 0.0, Color(1, 1, 1, strength))


func _seeds() -> void:
	for i in 40:
		var x := fposmod(rnd(i, 8) + time * (0.1 + rnd(i, 9) * 0.12), 1.0) * 1636.0 - 50.0
		var at := Vector2(x, rnd(i, 10) * 820.0 + sin(time * 1.6 + i) * 30.0)
		_stamp(SEED, at, 32.0 + rnd(i, 24) * 34.0, 0.35 + sin(time * 1.3 + i) * 0.25, Color(1, 1, 1, strength))


func _gale() -> void:
	for i in 14:
		var x := fposmod(rnd(i, 11) + time * (0.7 + rnd(i, 12) * 0.6), 1.0) * 2900.0 - 700.0
		var at := Vector2(x, (i + rnd(i, 13)) * SCREEN.y / 14.0)
		_stamp(GUST, at, 460.0 + rnd(i, 14) * 560.0, 0.05, Color(1, 1, 1, strength), Vector2(0.5, 0.5), -1.0 if i % 2 else 1.0)


func _sprouts() -> void:
	for i in 26:
		var tall := 110.0 + rnd(i, 15) * 150.0
		var root := Vector2((i + rnd(i, 16)) * 60.0, GROUND + rnd(i, 17) * 50.0)
		_stamp(PLANTS[i % 2], root, tall * 0.5 * (1.0 if rnd(i, 25) > 0.5 else -1.0), 0.0, Color.WHITE,
			Vector2(0.5, 1.0), maxf(strength, 0.01), sin(time + i) * 0.06)


func _rocks() -> void:
	for i in 26:
		var y := fposmod(rnd(i, 18) + time * (0.5 + rnd(i, 19) * 0.5), 1.0) * 1200.0 - 100.0
		_stamp(ROCK, Vector2(rnd(i, 21) * SCREEN.x, y), (40.0 + rnd(i, 20) * 90.0) * (1.0 if i % 2 else -1.0), time * 2.0 + i, Color(1, 1, 1, strength))


func _flames() -> void:
	for layer in 2:
		for i in 10:
			var x := i * 180.0 - 60.0 + layer * 90.0
			var tall := strength * (1.0 + 0.16 * sin(time * (5.0 + rnd(i, 22) * 4.0) + i * 2.0 + layer))
			_stamp(FLAME, Vector2(x, SCREEN.y + 30.0), (430.0 - layer * 110.0) * (1.0 if (i + layer) % 2 else -1.0), 0.0,
				Color.WHITE if layer else Color(1.0, 0.85, 0.75), Vector2(0.5, 1.0), maxf(tall, 0.05), sin(time * 4.0 + i) * 0.09)
	_embers(60)
