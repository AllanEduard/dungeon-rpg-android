extends GridContainer

const UiSkin = preload("res://scripts/ui_skin.gd")
const CELL := Vector2(112, 120)
const SERVICE_CELL := Vector2(124, 124)
const PORTRAIT_CELL := Vector2(122, 120)
const ICON_CELL := Vector2(68, 68)
const STORAGE_CELL := Vector2(88, 88)
const SUMMARY_CELL := Vector2(238, 112)
const GAP := 8
const COMPACT_TEXT_SIZE := 13

var cell_size := CELL
var gap := GAP
var column_limit := 8
var column_viewport: ScrollContainer
var stretch_cards := false
var icon_height := 36.0
var compact_tile_text := false
var height_update_pending := false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	add_theme_constant_override("h_separation", gap)
	if not has_theme_constant_override("v_separation"):
		add_theme_constant_override("v_separation", gap)
	if is_instance_valid(column_viewport):
		column_viewport.resized.connect(fit)
	else:
		resized.connect(fit)
	call_deferred("fit")

func fit() -> void:
	var width := size.x
	if is_instance_valid(column_viewport):
		width = column_viewport.size.x - column_viewport.get_v_scroll_bar().get_combined_minimum_size().x
	columns = clampi(floori((width + gap) / (cell_size.x + gap)), 1, column_limit)

func item_tile(icon: Texture2D, caption: String, badge: String, action: Callable,
		accent: Color, selected: bool = false) -> Button:
	var tile := Button.new()
	tile.custom_minimum_size = cell_size
	tile.mouse_filter = Control.MOUSE_FILTER_PASS
	tile.action_mode = BaseButton.ACTION_MODE_BUTTON_RELEASE
	tile.accessibility_name = caption if badge.is_empty() else "%s, %s" % [caption, badge]
	tile.tooltip_text = tile.accessibility_name
	UiSkin.button_styles(tile, accent, selected)
	add_child(tile)
	var sprite := UiSkin.image(icon, 0)
	tile.add_child(sprite)
	sprite.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 13)
	var status := UiSkin.label(badge, 13)
	status.name = "Status"
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	status.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	status.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	tile.add_child(status)
	status.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 5)
	tile.pressed.connect(action)
	return tile

func choice(title: String, icon: Texture2D, caption: String, action: Callable, enabled: bool,
		accent: Color, selected: bool, portrait: bool = false, details: Array = [], caption_icon: Texture2D = null) -> Button:
	var button := Button.new()
	button.custom_minimum_size = cell_size
	if stretch_cards:
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.mouse_filter = Control.MOUSE_FILTER_PASS
	button.action_mode = BaseButton.ACTION_MODE_BUTTON_RELEASE
	var accessible := PackedStringArray([title])
	if not caption.is_empty():
		accessible.append(caption)
	for detail in details:
		if detail is String:
			accessible.append(detail)
	button.accessibility_name = ", ".join(accessible)
	button.tooltip_text = button.accessibility_name
	button.disabled = not enabled
	UiSkin.button_styles(button, accent, selected)
	add_child(button)
	var content := VBoxContainer.new()
	content.name = "CardContent"
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var horizontal_padding := 4 if compact_tile_text else 6
	var vertical_padding := 4 if compact_tile_text else 5
	button.add_child(content)
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	content.offset_left = horizontal_padding
	content.offset_right = -horizontal_padding
	content.offset_top = vertical_padding
	content.offset_bottom = -vertical_padding
	content.add_theme_constant_override("separation", 2 if compact_tile_text else 4)
	var height := maxf(icon_height, 52.0) if portrait else icon_height
	var mount := PanelContainer.new()
	mount.name = "Icon"
	mount.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mount.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	mount.add_theme_stylebox_override("panel", UiSkin.box(UiSkin.RECESSED, accent.darkened(0.40), 4))
	mount.add_child(UiSkin.image(icon, height, height + 8))
	content.add_child(mount)
	var heading := UiSkin.label(title, COMPACT_TEXT_SIZE if compact_tile_text else 16)
	heading.name = "Title"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if compact_tile_text:
		compact_label(heading)
	else:
		heading.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		heading.max_lines_visible = 2
		var font := UiSkin.THEME.default_font
		heading.custom_minimum_size.y = 2 * font.get_height(16) + UiSkin.THEME.get_constant("line_spacing", "Label")
	content.add_child(heading)
	if not caption.is_empty():
		var caption_size := COMPACT_TEXT_SIZE if compact_tile_text else 14
		var meta := UiSkin.label(caption, caption_size, accent if accent != UiSkin.LINE else UiSkin.MUTED)
		meta.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		if caption_icon:
			var line := HBoxContainer.new()
			line.mouse_filter = Control.MOUSE_FILTER_IGNORE
			line.alignment = BoxContainer.ALIGNMENT_CENTER
			line.add_child(UiSkin.image(caption_icon, 16, 16))
			line.add_child(meta)
			content.add_child(line)
		else:
			if compact_tile_text:
				compact_label(meta)
			else:
				meta.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			content.add_child(meta)
	var price: HBoxContainer
	for detail in details:
		if detail is int:
			price = UiSkin.currency(detail, 13, 12, false, 2)
			continue
		var line := UiSkin.label(detail, 13, UiSkin.TEXT)
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		content.add_child(line)
	if price != null:
		var spacer := Control.new()
		spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
		content.add_child(spacer)
		price.name = "Price"
		price.alignment = BoxContainer.ALIGNMENT_CENTER
		content.add_child(price)
		button.tooltip_text += "\n" + price.accessibility_name
	if not enabled:
		content.modulate.a = 0.52
	if not compact_tile_text:
		content.minimum_size_changed.connect(queue_card_height_update)
		queue_card_height_update()
	button.pressed.connect(action)
	return button

func queue_card_height_update() -> void:
	if not height_update_pending:
		height_update_pending = true
		update_card_heights.call_deferred()

func update_card_heights() -> void:
	height_update_pending = false
	var height := cell_size.y
	for card in get_children():
		var content := card.get_node_or_null("CardContent") as VBoxContainer
		if content != null:
			height = maxf(height, ceilf(content.get_combined_minimum_size().y + content.offset_top - content.offset_bottom))
	for card in get_children():
		if card.has_node("CardContent"):
			card.custom_minimum_size.y = height

func compact_label(label: Label) -> void:
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.resized.connect(fit_label_width.bind(label))

func fit_label_width(label: Label) -> void:
	var font := label.get_theme_font("font")
	var width := font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, COMPACT_TEXT_SIZE).x
	var point_size := clampi(floori(COMPACT_TEXT_SIZE * label.size.x / maxf(1.0, width)), 9, COMPACT_TEXT_SIZE)
	if point_size != label.get_theme_font_size("font_size"):
		label.add_theme_font_size_override("font_size", point_size)
