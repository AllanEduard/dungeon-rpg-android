extends Control

const VILLAGE = preload("res://assets/branding/night-village.png")
const FOG = preload("res://assets/branding/mist.png")
const GLOW = preload("res://assets/branding/torch-glow.png")
const NIGHT := Color("#141419")
const FLAME := Color("#e29748")
const TORCHES := [Vector2(0.121, 0.600), Vector2(0.297, 0.619)]
const WINDOWS := [Vector2(0.724, 0.493), Vector2(0.839, 0.435), Vector2(0.935, 0.435)]

var detailed := true
var splash_only := false
var elapsed := 0.0
var step := 0.0

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	elapsed += delta
	step += delta
	if step >= 1.0 / 24.0:
		step = 0.0
		queue_redraw()

func _draw() -> void:
	if splash_only:
		draw_splash()
		return
	var source := VILLAGE.get_size()
	var zoom := maxf(size.x / source.x, size.y / source.y)
	var art_size := (source * zoom).ceil()
	var scene := Rect2(((size - art_size) * Vector2(0.5, 0.18)).floor(), art_size)
	draw_rect(Rect2(Vector2.ZERO, size), NIGHT)
	draw_texture_rect(VILLAGE, scene, false)
	if detailed:
		for i in TORCHES.size():
			draw_flame(scene.position + TORCHES[i] * scene.size, zoom, i)
		for i in WINDOWS.size():
			var flicker := 0.095 + sin(elapsed * 3.1 + i * 2.4) * 0.055
			draw_light(scene.position + WINDOWS[i] * scene.size, 37.0 * zoom, flicker)
	var drift := sin(elapsed * 0.17) * 70.0
	var light := Color("#8e9eb3")
	light.a = 0.23 if detailed else 0.12
	draw_texture_rect(FOG, Rect2(Vector2(drift - 100.0, size.y * 0.62), Vector2(size.x + 200, size.y * 0.40)), false, light)
	embers(size * Vector2(0.24, 0.74), Vector2(190, 215), 17, 0.58)
	embers(size * Vector2(0.80, 0.64), Vector2(170, 110), 9, 0.34)
	if not detailed:
		draw_rect(Rect2(Vector2.ZERO, size), Color("#11131bc2"))

func draw_splash() -> void:
	var center := size * 0.5
	var warmth := 0.46 + sin(elapsed * 18.0) * 0.05
	draw_light(center + Vector2(0, 25), 395, warmth)
	embers(center + Vector2(0, 130), Vector2(450, 220), 23, 0.71)

func draw_flame(at: Vector2, zoom: float, index: int) -> void:
	var flicker := 0.16 + 0.09 * sin(elapsed * 16.9 + index * 3.2) + 0.05 * cos(elapsed * 24.7)
	draw_light(at, 82.0 * zoom, flicker)
	var at_px := at.round()
	var unit := maxf(1.0, zoom)
	draw_rect(Rect2(at_px, Vector2(2, 3) * unit), Color("#ffd8948c"))
	if sin(elapsed * 21.0 + index * 4.0) > 0.0:
		draw_rect(Rect2(at_px - Vector2(0, 3) * unit, Vector2(1, 3) * unit), Color("#ef9f516e"))

func draw_light(at: Vector2, extent: float, opacity: float) -> void:
	var square := Vector2.ONE * extent
	draw_texture_rect(GLOW, Rect2((at - square * 0.5).round(), square), false, Color(FLAME, opacity))

func embers(origin: Vector2, spread: Vector2, count: int, opacity: float) -> void:
	for i in count:
		var phase := fposmod(elapsed * (0.10 + (i % 4) * 0.016) + i * 0.162, 1.0)
		var x := (fposmod(i * 0.618, 1.0) - 0.5) * spread.x + phase * 33.0 + sin(elapsed * 1.6 + i) * 8.0
		var position := (origin + Vector2(x, -phase * spread.y)).round()
		var tone := Color(FLAME, sin(phase * PI) * opacity)
		draw_rect(Rect2(position, Vector2.ONE * (1.0 if i % 3 == 0 else 2.0)), tone)
