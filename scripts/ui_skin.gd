extends RefCounted

const Equipment = preload("res://scripts/equipment.gd")
const THEME = preload("res://assets/ui/village_theme.tres")
const GOLD := Color("#c8a66a")
const TEXT := Color("#e6d8b5")
const MUTED := Color("#adaab1")
const LINE := Color("#776144")
const PANEL := Color("#292b35")
const RECESSED := Color("#181b25")
const RAISED := Color("#2e333e")
const HEALTH := Color("#cf6863")
const STAMINA := Color("#86bd83")
const GOOD := Color("#79c779")
const BAD := Color("#efa099")
const DANGER := Color("#a94b4b")
const RARITY := [Color("#c3c2b8"), Color("#9ab87d"), Color("#79adce"), Color("#bc96d7"), Color("#e1b76c"), Color("#e98e87")]
const TOUCH_HEIGHT := 48

static var button_cache := {}

static func _static_init() -> void:
	# Keep symbols absent from Flavia consistent across devices.
	var font: Font = THEME.default_font
	font.fallbacks = [ThemeDB.fallback_font]

static func box(fill: Color, border: Color, radius: int = 5, weight: int = 1) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(weight)
	style.set_corner_radius_all(radius)
	return style

static func inset(fill: Color, border: Color = LINE, margin: float = 12.0) -> StyleBoxFlat:
	var style := box(fill, border, 6)
	for side in [SIDE_TOP, SIDE_BOTTOM, SIDE_LEFT, SIDE_RIGHT]:
		style.set_content_margin(side, margin)
	return style

static func button_styles(button: Button, accent: Color = LINE, selected: bool = false, primary: bool = false) -> void:
	if accent == LINE and not selected and not primary:
		return
	var key := [accent, selected, primary]
	if not button_cache.has(key):
		var fill := Color("#40292f") if primary and accent == DANGER else (
			Color("#4d3e28") if primary else (Color("#40382c") if selected else PANEL))
		button_cache[key] = {
			"normal": box(fill, accent if selected or primary else accent.darkened(0.30), 6, 2 if selected else 1),
			"hover": box(fill.lightened(0.09), accent.lightened(0.15), 6),
			"pressed": box(Color("#513c2c"), GOLD, 6, 2),
			"disabled": box(Color("#24262c"), accent.darkened(0.58), 6),
		}
	for state in button_cache[key]:
		button.add_theme_stylebox_override(state, button_cache[key][state])

static func label(value: String, point_size: int, tone: Color = TEXT) -> Label:
	var result := Label.new()
	result.text = value
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	result.add_theme_font_size_override("font_size", point_size)
	result.add_theme_color_override("font_color", tone)
	return result

static func title(value: String, point_size: int = 25, tone: Color = GOLD) -> Label:
	return label(value, point_size, tone)

static func stat_line(parent: Container, caption: String, minimum_height: int = 29) -> Array[Label]:
	var line := HBoxContainer.new()
	line.custom_minimum_size.y = minimum_height
	line.add_theme_constant_override("separation", 0)
	parent.add_child(line)
	var name := label(caption, 15)
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(name)
	var base := label("", 15)
	line.add_child(base)
	var bonus := label("", 15, GOOD)
	line.add_child(bonus)
	return [base, bonus]

static func bonus_text(value: int) -> String:
	return "(%+d)" % value if value != 0 else ""

static func equipment_stats(parent: Container, piece: Dictionary, primary_name: String) -> void:
	var primary := stat_line(parent, primary_name, 0)
	primary[0].text = str(Equipment.primary_value(piece))
	var stats := HBoxContainer.new()
	parent.add_child(stats)
	for keys in Equipment.STAT_COLUMNS:
		var column := VBoxContainer.new()
		column.add_theme_constant_override("separation", 2)
		column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		stats.add_child(column)
		for stat in keys:
			var line := stat_line(column, "LUCK" if stat == "LUK" else stat, 0)
			line[0].text = str(Equipment.substat(piece, stat))
			line[1].text = bonus_text(piece.get("advance_bonus", {}).get(stat, 0))

static func image(texture: Texture2D, height: float, width: float = 0.0) -> TextureRect:
	var result := TextureRect.new()
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	result.texture = texture
	result.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	result.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	result.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	result.custom_minimum_size = Vector2(width, height)
	return result

static func corners(surface: Control, tone: Color = GOLD, extent: float = 10.0) -> void:
	var inside := Rect2(Vector2.ONE * 5, surface.size - Vector2.ONE * 10)
	for direction in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
		var origin := Vector2(inside.position.x if direction.x > 0.0 else inside.end.x,
			inside.position.y if direction.y > 0.0 else inside.end.y)
		var horizontal: Vector2 = extent * Vector2(direction.x, 0)
		var vertical: Vector2 = extent * Vector2(0, direction.y)
		surface.draw_polyline(PackedVector2Array([origin + horizontal, origin, origin + vertical]), Color(tone, 0.72))
		var mark: Vector2 = origin + direction * 3.5
		surface.draw_rect(Rect2(mark - Vector2.ONE, Vector2.ONE * 2), Color(tone, 0.88))

const Art = preload("res://scripts/rpg_art.gd")
const COIN_ICONS := ["gold_coin", "silver_coin", "bronze_coin"]
const COIN_NAMES := ["gold", "silver", "bronze"]

static func currency(amount: int, point_size: int = 15, extent: float = 19.0, show_zero: bool = false,
		spacing: int = 8) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", spacing)
	update_currency(row, amount, point_size, extent, show_zero)
	return row

static func update_currency(row: HBoxContainer, amount: int, point_size: int, extent: float, show_zero: bool = false) -> void:
	for previous in row.get_children():
		row.remove_child(previous)
		previous.queue_free()
	@warning_ignore("integer_division")
	var denominations := [amount / 100, (amount % 100) / 10, amount % 10]
	var spoken := PackedStringArray()
	for index in denominations.size():
		if not show_zero and denominations[index] == 0 and (amount != 0 or index != 2):
			continue
		var group := HBoxContainer.new()
		group.mouse_filter = Control.MOUSE_FILTER_IGNORE
		group.add_theme_constant_override("separation", mini(4, row.get_theme_constant("separation")))
		row.add_child(group)
		group.add_child(image(Art.icon(COIN_ICONS[index]), extent, extent))
		var count := label(str(denominations[index]), point_size)
		count.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		group.add_child(count)
		spoken.append("%d %s" % [denominations[index], COIN_NAMES[index]])
	row.accessibility_name = ", ".join(spoken)
	row.tooltip_text = row.accessibility_name
