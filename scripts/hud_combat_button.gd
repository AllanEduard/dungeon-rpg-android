extends Button

const UiSkin = preload("res://scripts/ui_skin.gd")
const FACE := Color("#141820e8")
const GOLD := Color("#d9ac70")
const HOT := Color("#ffe4a2")
const BLUE := Color("#97d4f1")

var caption := ""
var glyph: Texture2D
var primary := false
var remaining := 0.0
var portion := 0.0
var state := ""
var active_effect := false
var finger_down := false

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	focus_mode = Control.FOCUS_NONE
	for style in ["normal", "hover", "pressed", "focus", "disabled"]:
		add_theme_stylebox_override(style, StyleBoxEmpty.new())
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)
	button_down.connect(queue_redraw)
	button_up.connect(queue_redraw)
	resized.connect(queue_redraw)

func _has_point(point: Vector2) -> bool:
	return point.distance_squared_to(size * 0.5) <= pow(minf(size.x, size.y) * 0.5, 2)

func contains_point(viewport_location: Vector2) -> bool:
	return _has_point(get_global_transform().affine_inverse() * viewport_location)

func set_content(label: String, texture: Texture2D) -> void:
	if caption == label and glyph == texture:
		return
	caption = label
	glyph = texture
	accessibility_name = label
	tooltip_text = label
	queue_redraw()

func set_state(seconds: float, duration: float, reason: String, active: bool) -> void:
	var fill := clampf(seconds / duration, 0.0, 1.0) if duration > 0.0 else 0.0
	if remaining == seconds and portion == fill and state == reason and active_effect == active:
		return
	remaining = seconds
	portion = fill
	var description := reason if not reason.is_empty() else ("Ready in %ds" % ceili(seconds) if seconds > 0.0 else "Ready")
	if active:
		description = "Active effect · " + description
	if tooltip_text != caption + " · " + description:
		tooltip_text = caption + " · " + description
	state = reason
	active_effect = active
	queue_redraw()

func set_finger_pressed(value: bool) -> void:
	if finger_down != value:
		finger_down = value
		queue_redraw()

func _draw() -> void:
	var center := size * 0.5
	var radius := minf(center.x, center.y) - 2.0
	if radius < 8.0:
		return
	var pressed := finger_down or is_pressed()
	var accent := BLUE if active_effect else HOT if pressed else GOLD
	if not state.is_empty() and not active_effect:
		accent = Color("#b77964") if state == "Low stamina" else Color("#777376")
	var bright := accent.lightened(0.18)
	var fill := Color("#503a28ed") if primary else FACE
	if pressed:
		fill = fill.lightened(0.15)
	draw_circle(center + Vector2(0, 3), radius + 2.0, Color("#080a0dbc"), true, -1.0, true)
	draw_circle(center, radius, fill, true, -1.0, true)
	draw_circle(center, radius - 5.0, Color("#a4784b21") if primary else Color("#5d5e7426"), true, -1.0, true)
	if portion > 0.0:
		var count := maxi(2, ceili(portion * 33))
		var wedge := PackedVector2Array([center])
		for index in count + 1:
			wedge.append(center + Vector2.from_angle(-PI * 0.5 + TAU * portion * index / count) * (radius - 3.0))
		draw_colored_polygon(wedge, Color("#080b13bf"))
		draw_arc(center, radius - 5.0, -PI * 0.5, -PI * 0.5 + TAU * portion, count, Color("#a6b3c6a6"), 2.4, true)
	draw_arc(center, radius, 0, TAU, 48, accent, 2.8 if primary else 1.7, true)
	draw_arc(center, radius - 4.0, 0, TAU, 44, Color(bright, 0.31), 1.0, true)
	draw_arc(center, radius - 1.0, -2.77, -0.40, 20, Color(bright, 0.78 if primary else 0.45), 1.2, true)
	if primary or active_effect:
		for side in [-1, 1]:
			var gem := center + Vector2(0, radius * side)
			draw_colored_polygon(PackedVector2Array([gem + Vector2(-5, 0), gem + Vector2(0, -3),
				gem + Vector2(5, 0), gem + Vector2(0, 3)]), accent)
	var icon_extent := roundf(radius * (0.91 if primary else 0.93))
	var icon_at := center + Vector2(0, -radius * 0.28 + (1.0 if pressed else 0.0))
	if glyph:
		draw_texture_rect(glyph, Rect2((icon_at - Vector2.ONE * icon_extent * 0.5).round(),
			Vector2.ONE * icon_extent), false, Color(1, 1, 1, 0.40 if remaining > 0.0 or not state.is_empty() else 1.0))
	if remaining > 0.0:
		line_centered(str(ceili(remaining)), icon_at.y + 6.0, 21 if primary else 18, UiSkin.TEXT)
	var font: Font = UiSkin.THEME.default_font
	var point := 22 if primary else 13 if radius > 32 else 11
	var lines := PackedStringArray([caption])
	if not primary and font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, point).x > size.x * 0.79:
		lines = caption.split(" ", false, 1)
	for index in lines.size():
		var baseline := center.y + radius * (0.53 if lines.size() == 1 else 0.32) + index * 12
		line_centered(lines[index], baseline, point, Color("#c3b8a6") if not state.is_empty() else UiSkin.TEXT)
	if not state.is_empty() and not primary and lines.size() == 1:
		line_centered(state, center.y + radius * 0.78, 9, Color("#f0ac8d") if state == "Low stamina" else Color("#b7b3b4"))

func line_centered(value: String, y: float, point: int, color: Color) -> void:
	var font: Font = UiSkin.THEME.default_font
	var at := Vector2(0, roundf(y))
	draw_string_outline(font, at, value, HORIZONTAL_ALIGNMENT_CENTER, size.x, point, 3, Color("#101016"))
	draw_string(font, at, value, HORIZONTAL_ALIGNMENT_CENTER, size.x, point, color)
