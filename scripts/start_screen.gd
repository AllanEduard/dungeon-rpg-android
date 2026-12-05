extends Control

const UiSkin = preload("res://scripts/ui_skin.gd")
const Art = preload("res://scripts/rpg_art.gd")
const Rules = preload("res://scripts/rules.gd")
const LOGO = preload("res://assets/branding/logo-transparent.png")
const EMBLEM = preload("res://assets/branding/emblem.png")
const GOLD := Color("#c8a66a")
const PAPER := Color("#e7d8b8")
const NIGHT := Color("#141419")
const CARD := Color("#292b35")
const MAX_NAME := 24

@onready var backdrop: Control = $Backdrop

var ui
var page := ""
var page_back := Callable()
var body: Control
var version_label: Label
var feedback: Label
var transition: ColorRect
var name_entry: LineEdit
var choice := ""
var creation_slot := 0
var class_buttons: Dictionary = {}
var detail: VBoxContainer
var create_button: Button
var return_slot := 0
var loading := false

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UiSkin.THEME
	resized.connect(fit)

func fit() -> void:
	if not is_instance_valid(body):
		return
	var safe: Rect2 = ui.safe_viewport()
	if page == "menu":
		body.size = Vector2(minf(458, safe.size.x - 32), minf(504, safe.size.y - 22))
		body.position = (safe.get_center() - body.size * 0.5).round()
	else:
		body.size = safe.size
		body.position = safe.position
	if is_instance_valid(version_label):
		version_label.position = (safe.end - version_label.get_minimum_size() - Vector2(17, 9)).round()

func replace_page(id: String, back_action: Callable) -> Control:
	show()
	if is_instance_valid(body):
		remove_child(body)
		body.queue_free()
	if is_instance_valid(version_label):
		remove_child(version_label)
		version_label.queue_free()
	version_label = null
	feedback = null
	page = id
	page_back = back_action
	# Settings and dialogs use the existing modal overlay above this screen.
	backdrop.detailed = id == "menu"
	body = VBoxContainer.new() if id == "menu" else PanelContainer.new()
	body.name = id.capitalize()
	add_child(body)
	fit()
	return body

func back() -> bool:
	if not loading and page_back.is_valid():
		page_back.call()
	return true

func show_menu() -> void:
	var column: VBoxContainer = replace_page("menu", ui.request_title_quit)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 5)
	var logo := UiSkin.image(LOGO, 0)
	logo.accessibility_name = "Beneath the Village"
	logo.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(logo)
	var actions := VBoxContainer.new()
	actions.custom_minimum_size.x = 236
	actions.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	actions.add_theme_constant_override("separation", 5)
	column.add_child(actions)
	var latest := latest_slot()
	for entry in [
		["Continue", "play", load_slot.bind(latest), latest > 0, latest > 0],
		["Start Game", "guild_combat", show_slots, true, false],
		["Settings", "settings", ui.start_settings, true, false],
		["Credits", "book", ui.start_credits, true, false],
		["Exit Game", "door", ui.request_title_quit, true, false],
	]:
		var button := action(actions, entry[0], entry[1], entry[2], entry[3], entry[4])
		button.add_theme_constant_override("icon_max_width", 27)
		button.draw.connect(draw_menu_trim.bind(button))
	feedback = note(column)
	version_label = UiSkin.label("v%s" % ProjectSettings.get_setting("application/config/version"), 16, PAPER)
	version_label.add_theme_color_override("font_outline_color", NIGHT)
	version_label.add_theme_constant_override("outline_size", 5)
	add_child(version_label)
	fit()

func latest_slot() -> int:
	var latest := 0
	var stamp := -1
	for index in range(1, 4):
		var data: Dictionary = ui.game.read_character(index)
		if data.is_empty():
			continue
		var played: int = ui.game.saves.last_played_msec(data)
		if played > stamp:
			stamp = played
			latest = index
	return latest

func show_slots() -> void:
	var highlight := return_slot if return_slot > 0 else latest_slot()
	var column := sheet("slots", "Select Character", show_menu)
	var list := VBoxContainer.new()
	list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list.alignment = BoxContainer.ALIGNMENT_CENTER
	list.add_theme_constant_override("separation", 9)
	column.add_child(list)
	for index in range(1, 4):
		add_slot(list, index, index == highlight)
	var footer := HBoxContainer.new()
	column.add_child(footer)
	feedback = note(footer)

func add_slot(list: VBoxContainer, index: int, marked: bool) -> void:
	var data: Dictionary = ui.game.read_character(index)
	var occupied := not data.is_empty()
	var unreadable: bool = not occupied and ui.game.saves.has_files(index)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	list.add_child(row)
	var card := Button.new()
	card.name = "Slot%d" % index
	card.custom_minimum_size.y = 72
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	skin_button(card, marked, unreadable)
	row.add_child(card)
	var job: String = data.get("class", "")
	var name_text := character_name(data) if occupied else ("Unreadable Save" if unreadable else "Empty Slot")
	var description := "%s  ·  Level %d" % [job, data.level] if occupied else (
		"Delete this file to reuse the slot." if unreadable else "Create Character")
	card.accessibility_name = "Slot %d, %s, %s" % [index, name_text, description]
	if not unreadable:
		var select := load_slot.bind(index) if occupied else new_character.bind(index)
		card.pressed.connect(ui.click.bind(select))
	else:
		card.disabled = true
	var contents := HBoxContainer.new()
	contents.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	card.add_child(contents)
	contents.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	contents.offset_left = 12
	contents.offset_right = -12
	contents.add_theme_constant_override("separation", 11)
	var icon := Art.portrait(job) if occupied else symbol("alert" if unreadable else "plus")
	contents.add_child(UiSkin.image(icon, 54 if occupied else 24, 56))
	var labels := VBoxContainer.new()
	labels.alignment = BoxContainer.ALIGNMENT_CENTER
	labels.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	labels.add_theme_constant_override("separation", 1)
	contents.add_child(labels)
	var name_label := UiSkin.label(name_text, 24, PAPER)
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	labels.add_child(name_label)
	var role := HBoxContainer.new()
	labels.add_child(role)
	if occupied:
		role.add_child(UiSkin.image(Art.icon(ui.CLASS_ICONS[job]), 16, 17))
	role.add_child(UiSkin.label(description, 17, GOLD if not unreadable else UiSkin.BAD))
	var meta := VBoxContainer.new()
	meta.custom_minimum_size.x = 115
	meta.alignment = BoxContainer.ALIGNMENT_CENTER
	meta.add_theme_constant_override("separation", 1)
	contents.add_child(meta)
	meta.add_child(aligned("Slot %02d" % index, 15, GOLD, HORIZONTAL_ALIGNMENT_RIGHT))
	var played: int = ui.game.saves.last_played_msec(data) if occupied else 0
	if played > 0:
		var date := Time.get_date_string_from_unix_time(floori(played / 1000.0) + int(Time.get_time_zone_from_system().bias) * 60)
		meta.add_child(aligned("Last played", 13, UiSkin.MUTED, HORIZONTAL_ALIGNMENT_RIGHT))
		meta.add_child(aligned(date, 15, PAPER, HORIZONTAL_ALIGNMENT_RIGHT))
	if occupied or unreadable:
		var delete := action(row, "Delete", "delete", ui.confirm_character_deletion.bind(index, name_text), true, false, true)
		delete.custom_minimum_size = Vector2(99, 54)
		delete.add_theme_font_size_override("font_size", 17)
		delete.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		delete.accessibility_name = "Delete character in slot %d" % index
		delete.tooltip_text = "Delete slot %d" % index
	else:
		var spacer := Control.new()
		spacer.custom_minimum_size.x = 99
		row.add_child(spacer)

func new_character(index: int) -> void:
	choice = ""
	return_slot = index
	creation_slot = index
	var column := sheet("creation", "Create Character", show_slots)
	var form := HBoxContainer.new()
	form.add_theme_constant_override("separation", 16)
	form.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(form)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 1.5
	left.add_theme_constant_override("separation", 6)
	form.add_child(left)
	left.add_child(UiSkin.label("Character name", 17, GOLD))
	name_entry = LineEdit.new()
	name_entry.name = "CharacterName"
	name_entry.accessibility_name = "Character name"
	name_entry.placeholder_text = "Enter a name"
	name_entry.max_length = MAX_NAME
	name_entry.custom_minimum_size.y = 45
	name_entry.add_theme_font_size_override("font_size", 19)
	name_entry.add_theme_color_override("font_color", PAPER)
	var input_style := UiSkin.inset(Color("#1a1a22"), GOLD.darkened(0.38), 9)
	name_entry.add_theme_stylebox_override("normal", input_style)
	name_entry.text_changed.connect(func(_value): update_create_button())
	name_entry.text_submitted.connect(func(_value):
		name_entry.release_focus()
		hide_keyboard())
	left.add_child(name_entry)
	left.add_child(UiSkin.label("Choose a class", 17, GOLD))
	var classes := GridContainer.new()
	classes.columns = 3
	classes.add_theme_constant_override("h_separation", 6)
	classes.add_theme_constant_override("v_separation", 6)
	left.add_child(classes)
	class_buttons.clear()
	for job in ui.game.content.classes:
		var button := action(classes, job, ui.CLASS_ICONS[job], pick_class.bind(job))
		button.name = job
		button.custom_minimum_size = Vector2(86, 76)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.icon = Art.portrait(job)
		button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		button.alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.add_theme_font_size_override("font_size", 16)
		button.add_theme_constant_override("icon_max_width", 50)
		class_buttons[job] = button
	var dossier := PanelContainer.new()
	dossier.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dossier.add_theme_stylebox_override("panel", UiSkin.inset(Color("#171820"), GOLD.darkened(0.46), 10))
	form.add_child(dossier)
	detail = VBoxContainer.new()
	detail.add_theme_constant_override("separation", 5)
	dossier.add_child(detail)
	var footer := HBoxContainer.new()
	column.add_child(footer)
	feedback = note(footer)
	create_button = action(footer, "Create Character", "plus", create_character, false, true)
	pick_class(str(ui.game.content.classes.keys().front()))

func pick_class(job: String) -> void:
	choice = job
	for previous in detail.get_children():
		detail.remove_child(previous)
		previous.queue_free()
	for key in class_buttons:
		skin_button(class_buttons[key], key == choice)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 4)
	detail.add_child(header)
	header.add_child(UiSkin.image(Art.portrait(job), 76, 76))
	var identity := VBoxContainer.new()
	identity.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	identity.alignment = BoxContainer.ALIGNMENT_CENTER
	header.add_child(identity)
	var title_row := HBoxContainer.new()
	identity.add_child(title_row)
	title_row.add_child(UiSkin.image(Art.icon(ui.CLASS_ICONS[job]), 20, 20))
	title_row.add_child(UiSkin.title(job, 24, GOLD))
	var role := UiSkin.label(ui.CLASS_ROLES[job], 15, PAPER)
	role.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	identity.add_child(role)
	detail.add_child(HSeparator.new())
	for skill in ui.game.content.classes[job]:
		var line := HBoxContainer.new()
		detail.add_child(line)
		line.add_child(UiSkin.image(Art.icon(ui.SKILL_INFO[skill][0]), 20, 23))
		var label := UiSkin.label(skill, 16, PAPER)
		label.tooltip_text = ui.SKILL_INFO[skill][1]
		label.mouse_filter = Control.MOUSE_FILTER_PASS
		line.add_child(label)
	detail.add_child(HSeparator.new())
	var starting := {"level": 1, "attributes": {}}
	detail.add_child(UiSkin.label("Starting stats", 15, GOLD))
	detail.add_child(UiSkin.label("%d HP   ·   %d STA" % [Rules.max_hp(starting), Rules.max_stamina(starting)], 17, PAPER))
	update_create_button()

func update_create_button() -> void:
	create_button.disabled = choice.is_empty() or name_entry.text.strip_edges().is_empty()

func create_character() -> void:
	var chosen_name := name_entry.text.strip_edges()
	if chosen_name.is_empty() or choice.is_empty():
		return
	name_entry.release_focus()
	hide_keyboard()
	load_slot(creation_slot, choice, chosen_name)

func hide_keyboard() -> void:
	if DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD):
		DisplayServer.virtual_keyboard_hide()

func load_slot(index: int, job: String = "", chosen_name: String = "") -> void:
	if loading or index == 0:
		return
	loading = true
	focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	cover(NIGHT, 0.0)
	if DisplayServer.get_name() != "headless":
		await tween_alpha(transition, 1.0, 0.14).finished
	if not ui.game.select_slot(index, job, chosen_name):
		report(ui.game.message if not ui.game.message.is_empty() else "The character could not be loaded.")
	else:
		return_slot = 0
	if DisplayServer.get_name() != "headless":
		await tween_alpha(transition, 0.0, 0.23).finished
	if is_instance_valid(transition):
		transition.queue_free()
		transition = null
	loading = false
	focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED

func deleted(index: int) -> void:
	if not ui.game.saves.delete(index):
		report("The save could not be deleted. Check storage and try again.")
		return
	if ui.game.slot.get("slot") == index:
		ui.game.slot = {}
	return_slot = index
	show_slots()
	report("Slot %d cleared." % index)

func report(message: String) -> void:
	if is_instance_valid(feedback):
		feedback.text = message

func splash() -> void:
	if DisplayServer.get_name() == "headless":
		return
	loading = true
	focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	cover(NIGHT, 1.0)
	var splash_back := Control.new()
	splash_back.set_script(preload("res://scripts/startup_backdrop.gd"))
	splash_back.splash_only = true
	splash_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	transition.add_child(splash_back)
	splash_back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var mark := UiSkin.image(EMBLEM, 0)
	mark.modulate.a = 0.4 if OS.has_feature("android") else 0.0
	transition.add_child(mark)
	mark.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	mark.offset_left = -103
	mark.offset_right = 103
	mark.offset_top = -103
	mark.offset_bottom = 103
	var reveal := create_tween()
	reveal.tween_property(splash_back, "modulate:a", 1.0, 0.20).from(0.0)
	reveal.parallel().tween_property(mark, "modulate:a", 1.0, 0.29)
	reveal.tween_property(transition, "modulate:a", 0.0, 0.22)
	reveal.finished.connect(func():
		if is_instance_valid(transition):
			transition.queue_free()
			transition = null
		loading = false
		focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED)

func animate_page() -> void:
	if DisplayServer.get_name() == "headless":
		return
	body.modulate.a = 0.68
	tween_alpha(body, 1.0, 0.18)

func cover(tone: Color, alpha: float) -> void:
	if is_instance_valid(transition):
		transition.queue_free()
	transition = ColorRect.new()
	transition.color = tone
	transition.modulate.a = alpha
	transition.mouse_filter = Control.MOUSE_FILTER_STOP
	transition.z_index = 50
	ui.root.add_child(transition)
	transition.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func tween_alpha(target: Control, alpha: float, duration: float) -> Tween:
	var tween := target.create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(target, "modulate:a", alpha, duration)
	return tween

func sheet(id: String, title: String, back_action: Callable) -> VBoxContainer:
	var panel: PanelContainer = replace_page(id, back_action)
	panel.add_theme_stylebox_override("panel", UiSkin.inset(Color("#171820f7"), GOLD.darkened(0.30), 18))
	panel.draw.connect(func(): UiSkin.corners(panel, GOLD, 15))
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	panel.add_child(column)
	var header := HBoxContainer.new()
	column.add_child(header)
	var spacer := Control.new()
	spacer.custom_minimum_size.x = UiSkin.TOUCH_HEIGHT
	header.add_child(spacer)
	var heading := aligned(title, 32, GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	header.add_child(heading)
	var close := action(header, "×", "", back_action)
	close.custom_minimum_size.x = UiSkin.TOUCH_HEIGHT
	close.add_theme_font_size_override("font_size", 27)
	close.accessibility_name = "Back"
	close.tooltip_text = "Back"
	column.add_child(HSeparator.new())
	animate_page()
	return column

func action(parent: Container, title: String, icon: String, callback: Callable,
		enabled: bool = true, primary: bool = false, danger: bool = false) -> Button:
	var button := Button.new()
	button.name = title.replace(" ", "") if not title.is_empty() else "Delete"
	button.text = title
	if not icon.is_empty():
		button.icon = symbol(icon)
	button.expand_icon = true
	button.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT if not title.is_empty() else HORIZONTAL_ALIGNMENT_CENTER
	button.add_theme_constant_override("icon_max_width", 23)
	button.add_theme_font_size_override("font_size", 21)
	button.custom_minimum_size = Vector2(0, 48)
	button.disabled = not enabled
	skin_button(button, primary, danger)
	if DisplayServer.get_name() != "headless":
		button.button_down.connect(tint_button.bind(button, Color("#f2d9b8"), 0.07))
		button.button_up.connect(tint_button.bind(button, Color.WHITE, 0.11))
	button.pressed.connect(ui.click.bind(callback))
	parent.add_child(button)
	return button

func tint_button(button: Button, tint: Color, seconds: float) -> void:
	if button.has_meta("feedback_tween"):
		var previous: Tween = button.get_meta("feedback_tween")
		previous.kill()
	var animation := button.create_tween()
	animation.tween_property(button, "self_modulate", tint, seconds)
	button.set_meta("feedback_tween", animation)

func skin_button(button: Button, selected: bool, danger: bool = false) -> void:
	var accent := UiSkin.BAD.darkened(0.21) if danger else GOLD
	var fill := Color("#3c2528") if danger else (Color("#403229") if selected else CARD)
	for state in ["normal", "hover", "pressed", "disabled"]:
		var tone: Color = {"normal": fill, "hover": fill.lightened(0.09),
			"pressed": Color("#55402d"), "disabled": Color("#202129")}[state]
		var border := accent if selected or state in ["hover", "pressed"] else accent.darkened(0.33)
		if state == "disabled":
			border = accent.darkened(0.63)
		var style := UiSkin.box(tone, border, 5, 2 if selected or state == "pressed" else 1)
		style.set_content_margin(SIDE_LEFT, 12)
		style.set_content_margin(SIDE_RIGHT, 12)
		style.set_content_margin(SIDE_TOP, 4)
		style.set_content_margin(SIDE_BOTTOM, 4)
		button.add_theme_stylebox_override(state, style)
	button.add_theme_color_override("font_color", PAPER)
	button.add_theme_color_override("icon_disabled_color", Color(1, 1, 1, 0.45))

func draw_menu_trim(button: Button) -> void:
	var tone := GOLD.darkened(0.20) if not button.disabled else GOLD.darkened(0.63)
	UiSkin.corners(button, tone, 9)
	button.draw_line(Vector2(15, 4), Vector2(button.size.x - 15, 4), Color(tone, 0.42))
	button.draw_line(Vector2(15, button.size.y - 5), Vector2(button.size.x - 15, button.size.y - 5), Color(tone, 0.28))

func aligned(value: String, extent: int, color: Color, alignment: HorizontalAlignment) -> Label:
	var label := UiSkin.label(value, extent, color)
	label.horizontal_alignment = alignment
	return label

func note(parent: Container) -> Label:
	var label := aligned("", 15, GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	parent.add_child(label)
	return label

func symbol(id: String) -> Texture2D:
	var index := ["play", "plus", "back", "delete", "alert", "settings"].find(id)
	if index < 0:
		return Art.icon(id)
	var icon := AtlasTexture.new()
	icon.atlas = preload("res://assets/branding/symbols.png")
	icon.region = Rect2(index * 16, 0, 16, 16)
	return icon

func character_name(data: Dictionary) -> String:
	var value: Variant = data.get("name", "")
	return value if value is String and not value.strip_edges().is_empty() else "Adventurer"
