extends GridContainer

const UiSkin = preload("res://scripts/ui_skin.gd")
const CELL := Vector2(122, 118)
const GAP := 12

var cell_size := CELL
var gap := GAP
var column_limit := 8
var stretch_cards := false
var icon_height := 46.0
var content_alignment := BoxContainer.ALIGNMENT_CENTER

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	add_theme_constant_override("h_separation", gap)
	add_theme_constant_override("v_separation", gap)
	resized.connect(fit)
	call_deferred("fit")

func fit() -> void:
	columns = clampi(floori((size.x + gap) / (cell_size.x + gap)), 1, column_limit)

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
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	content.offset_left = 9
	content.offset_right = -9
	content.offset_top = 7
	content.offset_bottom = -7
	content.alignment = content_alignment
	content.add_theme_constant_override("separation", 4)
	button.add_child(content)
	var height := maxf(icon_height, 52.0) if portrait else icon_height
	var mount := PanelContainer.new()
	mount.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mount.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	mount.add_theme_stylebox_override("panel", UiSkin.box(UiSkin.RECESSED, accent.darkened(0.40), 4))
	mount.add_child(UiSkin.image(icon, height, height + 8))
	content.add_child(mount)
	var heading := UiSkin.label(title, 16)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(heading)
	if not caption.is_empty():
		var meta := UiSkin.label(caption, 14, accent if accent != UiSkin.LINE else UiSkin.MUTED)
		meta.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		meta.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		if caption_icon:
			meta.autowrap_mode = TextServer.AUTOWRAP_OFF
			var line := HBoxContainer.new()
			line.mouse_filter = Control.MOUSE_FILTER_IGNORE
			line.alignment = BoxContainer.ALIGNMENT_CENTER
			line.add_child(UiSkin.image(caption_icon, 16, 16))
			line.add_child(meta)
			content.add_child(line)
		else:
			content.add_child(meta)
	for detail in details:
		if detail is int:
			var coins := UiSkin.currency(detail, 13, 16)
			coins.alignment = BoxContainer.ALIGNMENT_CENTER
			content.add_child(coins)
			continue
		var line := UiSkin.label(detail, 13, UiSkin.TEXT)
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		content.add_child(line)
	if not enabled:
		content.modulate.a = 0.52
	content.minimum_size_changed.connect(func():
		button.custom_minimum_size.y = maxf(cell_size.y, content.get_combined_minimum_size().y + 16.0))
	button.pressed.connect(action)
	return button
