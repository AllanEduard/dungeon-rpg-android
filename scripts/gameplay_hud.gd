extends RefCounted

const Expeditions = preload("res://scripts/expeditions.gd")
const Items = preload("res://scripts/consumables.gd")
const Rules = preload("res://scripts/rules.gd")
const Achievements = preload("res://scripts/achievements.gd")
const UiSkin = preload("res://scripts/ui_skin.gd")
const CombatButton = preload("res://scripts/hud_combat_button.gd")
const Art = preload("res://scripts/rpg_art.gd")
const Maze = preload("res://scripts/maze.gd")
const PAPER := UiSkin.GOLD

const PanelNavigation = preload("res://scripts/panel_navigation.gd")

var ui
var navigation: PanelNavigation

const JOY := Vector2(90, 450)
const JOY_RADIUS := 66.0
# Entries are measured from the lower-right safe corner.
const COMBAT_LAYOUT := {
	"Attack": [Vector2(76, 76), 112.0],
	"Skill 1": [Vector2(198, 62), 78.0],
	"Skill 2": [Vector2(183, 153), 78.0],
	"Dodge": [Vector2(72, 201), 76.0],
	"Block": [Vector2(271, 171), 58.0]
}
const MENU_TOUCH := ["Pause", "Map", "Interact"]
const PROFILE_SIZE := Vector2(178, 72)
const DUNGEON_PROFILE_HEIGHT := 94.0
const ALLY_PANEL_WIDTH := 174.0
const HUD_GAP := 8.0
const HOTBAR_CELL := 48
const HOTBAR_GAP := 5

class QuickSlot extends Button:
	var art := TextureRect.new()
	var quantity := UiSkin.label("", 12)
	var cooldown := UiSkin.label("", 10, UiSkin.GOLD)
	var slot_marked := false
	var normal := UiSkin.box(Color("#1b1b22e6"), Color("#877154"), 7)
	var muted := UiSkin.box(Color("#13171dd1"), Color("#6e5c47"), 7)
	var highlight := UiSkin.box(Color("#493627f5"), Color("#ffdb8d"), 7, 2)

	func _ready() -> void:
		custom_minimum_size = Vector2.ONE * HOTBAR_CELL
		focus_mode = Control.FOCUS_NONE
		add_theme_stylebox_override("normal", normal)
		add_theme_stylebox_override("disabled", muted)
		add_theme_stylebox_override("pressed", highlight)
		add_theme_stylebox_override("hover", normal)
		add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		art.position = Vector2(5, 0)
		art.size = Vector2(38, 33)
		add_child(art)
		quantity.size = Vector2(HOTBAR_CELL, 16)
		quantity.position.y = 30
		quantity.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		quantity.clip_text = true
		add_child(quantity)
		cooldown.position = Vector2(28, 1)
		add_child(cooldown)

	func update_stack(icon: Texture2D, count: String, seconds: String, usable: bool) -> void:
		art.texture = icon
		quantity.text = count
		cooldown.text = seconds
		disabled = not usable
		art.modulate.a = 1.0 if usable else 0.56
		quantity.modulate.a = 1.0 if usable else 0.66

	func set_marked(value: bool) -> void:
		if value == slot_marked:
			return
		slot_marked = value
		add_theme_stylebox_override("normal", highlight if value else normal)
		add_theme_stylebox_override("disabled", highlight if value else muted)

var overlay: Control
var status: Label
var health_text: Label
var hud_wallet: HBoxContainer
var hud_money := -1
var stamina_text: Label
var ward_text: Label
var hud_plate := UiSkin.box(Color("#181c23dc"), Color("#a9885e"), 7)
var hotbar_plate := UiSkin.box(Color("#10141cda"), Color("#a68b60"), 9)
var hud_dim_plate := UiSkin.box(Color("#171a20c5"), Color("#6e5b42"), 6)
var heart_icon := Art.icon("heart")
var stamina_icon := Art.icon("stamina")
var shield_icon := Art.icon("shield")
var map_points := PackedVector2Array()
var map_center := Vector2i(-100, -100)
var map_revealed := -1
var map_maze: DungeonMaze
var teleport_flash: ColorRect
var place_text: Label
var portrait: TextureRect
var portrait_class := ""
var hud_origin := Vector2(18, 17)
var view_safe := Rect2(0, 0, 960, 540)
var joy_center := JOY
var joy_radius := JOY_RADIUS
var control_origins := {}
var combat_presses := {}
var hotbar_highlight := -1
var hotbar_highlight_until := 0
var skills_checked_at := -1.0
var skills_checked_for := ""
var skill_can_cast := true
var profile_target: Button
var hotbar := GridContainer.new()
var quick_buttons: Array[QuickSlot] = []
var quick_icons := {}
var notice_coins: HBoxContainer
var hud_taps := {}
var notice: Label
var party_toggle := Button.new()
var main_party_scroll := ScrollContainer.new()
var party_scroll := ScrollContainer.new()
var main_party_list: VBoxContainer
var other_party_list: VBoxContainer
var party_expanded := false
var party_raid_id := ""
var party_roster: Array = []
var party_meters: Array[Dictionary] = []
var touch := -1
var buttons := {}
var achievement_toast: PanelContainer
var toast_until := 0

func _init(interface) -> void:
	ui = interface
	navigation = interface.navigation

func initialize() -> void:
	overlay = Control.new()
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.root.add_child(overlay)
	overlay.draw.connect(draw_controls)
	portrait = TextureRect.new()
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.size = Vector2(39, 45)
	ui.root.add_child(portrait)
	status = UiSkin.label("", 17, PAPER)
	ui.root.add_child(status)
	health_text = UiSkin.label("", 13, UiSkin.TEXT)
	ui.root.add_child(health_text)
	hud_wallet = navigation.currency_row(0, 13, 16)
	ui.root.add_child(hud_wallet)
	stamina_text = UiSkin.label("", 12, UiSkin.MUTED)
	ui.root.add_child(stamina_text)
	ward_text = UiSkin.label("", 12, UiSkin.GOLD)
	ui.root.add_child(ward_text)
	place_text = UiSkin.label("", 15, PAPER)
	place_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	place_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	place_text.size = Vector2(356, 30)
	ui.root.add_child(place_text)
	main_party_list = prepare_party_panel(main_party_scroll, "Player party")
	other_party_list = prepare_party_panel(party_scroll, "Other expedition parties")
	ui.root.add_child(party_toggle)
	party_toggle.hide()
	UiSkin.button_styles(party_toggle)
	party_toggle.pressed.connect(func():
		party_expanded = not party_expanded
		refresh())
	notice = UiSkin.label("", 15, UiSkin.TEXT)
	notice.size = Vector2(360, 27)
	notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	notice.add_theme_color_override("font_shadow_color", Color.BLACK)
	notice.add_theme_constant_override("shadow_offset_y", 2)
	ui.root.add_child(notice)
	notice_coins = navigation.currency_row(0, 14, 19)
	notice_coins.alignment = BoxContainer.ALIGNMENT_CENTER
	ui.root.add_child(notice_coins)
	for key in COMBAT_LAYOUT:
		var action := CombatButton.new()
		action.primary = key == "Attack"
		ui.root.add_child(action)
		action.set_content(key, Art.icon("combat:" + key.to_lower()) if key in ["Attack", "Dodge", "Block"] else null)
		action.pressed.connect(ui.game.controls.bind(key))
		buttons[key] = action
	for spec in [
		["Interact", Vector2(838, 239), Vector2(108, 42), "door"],
		["Map", Vector2(837, 14), Vector2(49, 48), "map"],
		["Pause", Vector2(898, 14), Vector2(49, 48), "pause"]]:
		var name_text: String = spec[0]
		var button := Button.new()
		button.tooltip_text = name_text
		button.accessibility_name = name_text
		button.icon = Art.icon(spec[3])
		button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER
		button.add_theme_constant_override("icon_max_width", 23)
		button.add_theme_font_size_override("font_size", 14)
		button.focus_mode = Control.FOCUS_NONE
		UiSkin.button_styles(button, UiSkin.GOLD)
		control_origins[name_text] = spec[1]
		button.size = spec[2]
		button.pressed.connect(ui.game.controls.bind(name_text))
		ui.root.add_child(button)
		buttons[name_text] = button
	profile_target = Button.new()
	profile_target.accessibility_name = "Open character profile"
	profile_target.tooltip_text = "Character profile"
	profile_target.flat = true
	profile_target.focus_mode = Control.FOCUS_NONE
	profile_target.size = PROFILE_SIZE
	profile_target.pressed.connect(ui.character.open_profile.bind(navigation.close_panel))
	ui.root.add_child(profile_target)
	hotbar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hotbar.add_theme_constant_override("h_separation", HOTBAR_GAP)
	hotbar.add_theme_constant_override("v_separation", HOTBAR_GAP)
	ui.root.add_child(hotbar)
	for item in Rules.QUICK_ITEMS:
		quick_icons[item] = Art.icon(Art.item_icon(item))
	for index in Rules.HOTBAR_SIZE:
		var quick := QuickSlot.new()
		quick.pressed.connect(activate_quick_slot.bind(index))
		hotbar.add_child(quick)
		quick_buttons.append(quick)
	teleport_flash = ColorRect.new()
	teleport_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	teleport_flash.hide()
	ui.root.add_child(teleport_flash)
	teleport_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func layout_hud() -> void:
	if not is_instance_valid(status):
		return
	view_safe = ui.safe_viewport()
	hud_origin = view_safe.position + Vector2(14, 14)
	portrait.position = hud_origin + Vector2(4, 6)
	status.position = hud_origin + Vector2(45, 1)
	health_text.position = hud_origin + Vector2(59, 25)
	hud_wallet.position = hud_origin + Vector2(45, 52)
	stamina_text.position = hud_origin + Vector2(59, 49)
	ward_text.position = hud_origin + Vector2(148, 25)
	locus_layout()
	notice.position = Vector2(view_safe.get_center().x - notice.size.x * 0.5, view_safe.end.y - 66)
	notice_coins.position = notice.position + Vector2(0, 27)
	notice_coins.size.x = notice.size.x
	for key in MENU_TOUCH:
		var pos: Vector2 = control_origins[key]
		pos.x += view_safe.end.x - 960
		pos.y += view_safe.position.y if key in ["Pause", "Map"] else view_safe.end.y - 540
		buttons[key].position = pos
	profile_target.position = hud_origin
	layout_combat(view_safe)
	navigation.fit_panel()

func layout_combat(safe: Rect2) -> void:
	var scale := clampf(minf(safe.size.x / 900.0, safe.size.y / 480.0), 0.73, 1.0)
	joy_radius = JOY_RADIUS * scale
	joy_center = Vector2(safe.position.x + JOY.x * scale, safe.end.y + (JOY.y - 540) * scale)
	for key in COMBAT_LAYOUT:
		var spec: Array = COMBAT_LAYOUT[key]
		var button: Button = buttons[key]
		button.size = Vector2.ONE * roundf(spec[1] * scale)
		button.position = (safe.end - Vector2(spec[0]) * scale - button.size * 0.5).round()
	buttons["Interact"].position = ((safe.end - Vector2(66, 283) * scale) - buttons["Interact"].size * 0.5).round()
	layout_party_panels(safe)
	var bar_left := joy_center.x + joy_radius + 14.0
	var bar_right: float = buttons["Skill 1"].position.x - 14.0
	var full_width := HOTBAR_CELL * Rules.HOTBAR_SIZE + HOTBAR_GAP * (Rules.HOTBAR_SIZE - 1)
	hotbar.columns = Rules.HOTBAR_SIZE if bar_right - bar_left >= full_width else 4
	var width := (HOTBAR_CELL + HOTBAR_GAP) * hotbar.columns - HOTBAR_GAP
	var height := HOTBAR_CELL if hotbar.columns == Rules.HOTBAR_SIZE else HOTBAR_CELL * 2 + HOTBAR_GAP
	if hotbar.columns == 4:
		bar_right = minf(bar_right, buttons["Skill 2"].position.x - 14.0)
	hotbar.size = Vector2(width, height)
	var left := clampf(safe.get_center().x - width * 0.5, bar_left, maxf(bar_left, bar_right - width))
	hotbar.position = Vector2(roundf(left), safe.end.y - height - 19)

func prepare_party_panel(scroll: ScrollContainer, caption: String) -> VBoxContainer:
	scroll.accessibility_name = caption
	scroll.scroll_deadzone = 10
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.add_theme_stylebox_override("panel", UiSkin.inset(Color("#181c23ee"), UiSkin.LINE, 8))
	ui.root.add_child(scroll)
	scroll.hide()
	var list := VBoxContainer.new()
	list.mouse_filter = Control.MOUSE_FILTER_PASS
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 5)
	scroll.add_child(list)
	return list

func layout_party_panels(safe: Rect2) -> void:
	main_party_scroll.position = hud_origin + Vector2(0, DUNGEON_PROFILE_HEIGHT + HUD_GAP)
	party_toggle.size = Vector2(146, 44)
	party_toggle.position = Vector2(safe.end.x - 154, safe.position.y + 166)
	party_scroll.position = Vector2(party_toggle.position.x - ALLY_PANEL_WIDTH - HUD_GAP, safe.position.y + 76)
	fit_party_panels()
	# Short safe areas can put the contextual action in the same row as the toggle.
	var interact: Button = buttons["Interact"]
	if interact.get_rect().intersects(party_toggle.get_rect()):
		interact.position.x = party_scroll.position.x - interact.size.x - HUD_GAP

func fit_party_panels() -> void:
	var padding := party_scroll.get_theme_stylebox("panel").get_minimum_size().y
	var left_limit := maxf(0.0, joy_center.y - joy_radius - HUD_GAP - main_party_scroll.position.y)
	var right_limit := maxf(0.0, buttons["Dodge"].position.y - HUD_GAP - party_scroll.position.y)
	main_party_scroll.size = Vector2(PROFILE_SIZE.x, minf(left_limit, main_party_list.get_combined_minimum_size().y + padding))
	party_scroll.size = Vector2(ALLY_PANEL_WIDTH, minf(right_limit, other_party_list.get_combined_minimum_size().y + padding))

func locus_layout() -> void:
	var wide: bool = ui.game.world == "Dungeon"
	place_text.size = Vector2(290.0 if wide else 142.0, 26.0)
	place_text.position = Vector2(view_safe.get_center().x - place_text.size.x * 0.5, view_safe.position.y + 15.0)

func handle_input(event: InputEvent) -> void:
	if ui.game.blocked or ui.game.world == "Title" or ui.game.background or ui.start_screen.loading:
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			if press_hud(event.index, event.position):
				ui.get_viewport().set_input_as_handled()
		elif finish_hud_press(event.index, event.position, event.canceled):
			ui.get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		if combat_presses.has(event.index):
			var button: Button = combat_presses[event.index]
			button.set_finger_pressed(button.contains_point(event.position))
		elif hud_taps.has(event.index):
			if Vector2(hud_taps[event.index].origin).distance_to(event.position) > 14.0:
				hud_taps[event.index].button = null
		elif event.index == touch:
			update_joy(event.position)
		else:
			return
		ui.get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.device == InputEvent.DEVICE_ID_EMULATION and (hud_tap_target(event.position) != null
				or gameplay_button_at(event.position) or on_joystick(event.position) or touch >= 0
				or (hotbar.visible and hotbar.get_global_rect().has_point(event.position))):
			ui.get_viewport().set_input_as_handled()
			return
		if event.pressed and touch == -1 and on_joystick(event.position):
			touch = -2
			update_joy(event.position)
		elif not event.pressed and touch == -2:
			release_joystick()
	elif event is InputEventMouseMotion and touch == -2:
		update_joy(event.position)

func on_joystick(location: Vector2) -> bool:
	return joy_center.distance_squared_to(location) <= joy_radius * joy_radius

func press_hud(finger: int, at: Vector2) -> bool:
	var target := hud_tap_target(at)
	if target != null or (hotbar.visible and hotbar.get_global_rect().has_point(at)):
		hud_taps[finger] = {"button": target, "origin": at}
		return true
	if touch == -1 and on_joystick(at):
		touch = finger
		update_joy(at)
		return true
	var key := combat_button_at(at)
	if key.is_empty():
		return false
	var action: Button = buttons[key]
	combat_presses[finger] = action
	action.set_finger_pressed(true)
	ui.game.controls(key)
	return true

func finish_hud_press(finger: int, at: Vector2, canceled: bool) -> bool:
	if combat_presses.has(finger):
		var action: Button = combat_presses[finger]
		combat_presses.erase(finger)
		action.set_finger_pressed(combat_presses.values().has(action))
		return true
	if hud_taps.has(finger):
		var press: Dictionary = hud_taps[finger]
		hud_taps.erase(finger)
		var target: Button = press.button
		if not canceled and target != null and target.visible and not target.disabled and target.get_global_rect().has_point(at):
			target.pressed.emit()
		return true
	if finger == touch:
		release_joystick()
		return true
	return false

func combat_button_at(location: Vector2) -> String:
	for key in COMBAT_LAYOUT:
		var button: Button = buttons[key]
		if button.visible and button.contains_point(location):
			return key
	return ""

func hud_tap_target(location: Vector2) -> Button:
	if party_toggle.visible and party_toggle.get_global_rect().has_point(location):
		return party_toggle
	if profile_target.visible and profile_target.get_global_rect().has_point(location):
		return profile_target
	for key in MENU_TOUCH:
		var menu_button: Button = buttons[key]
		if menu_button.visible and menu_button.get_global_rect().has_point(location):
			return menu_button
	if hotbar.visible:
		for button in quick_buttons:
			if button.get_global_rect().has_point(location):
				return button
	return null

func gameplay_button_at(location: Vector2) -> bool:
	return not combat_button_at(location).is_empty()

func activate_quick_slot(index: int) -> void:
	if ui.game.world != "Dungeon" or ui.game.blocked or ui.game.background or ui.game.save_blocked:
		return
	var item: String = Rules.hotbar(ui.game.slot)[index]
	var previous: int = ui.game.slot.items.get(item, 0)
	use_raid_item(item)
	if ui.game.slot.items.get(item, 0) < previous:
		hotbar_highlight = index
		hotbar_highlight_until = Time.get_ticks_msec() + 720
	refresh()

func refresh_hotbar() -> void:
	var assignments := Rules.hotbar(ui.game.slot)
	for index in Rules.HOTBAR_SIZE:
		var item: String = assignments[index]
		var button := quick_buttons[index]
		if item.is_empty():
			button.update_stack(null, "·", "", false)
			button.set_marked(false)
			button.accessibility_name = "Empty slot %d" % (index + 1)
			button.tooltip_text = button.accessibility_name
			continue
		var count: int = ui.game.slot.items.get(item, 0)
		var problem: String = ui.game.combat.quick_item_problem(item)
		var cooldown := ceili(ui.game.combat.player.potion - ui.game.active_time) if Items.HEALING.has(item) else 0
		var size_mark: String = item.left(1) if Items.HEALING.has(item) else ""
		var casting: String = ui.game.combat.casting
		var active := (item == Items.RETURN and casting == "Return") or (item == Items.FEATHER and not casting.is_empty() and casting != "Return")
		var immune: bool = item == Items.SUPERIOR and ui.game.combat.player.get("recovery", {}).get("effect", "") == "superior" and ui.game.combat.immune_remaining(ui.game.combat.player) > 0.0
		button.update_stack(quick_icons[item], "%s×%d" % [size_mark, count],
			"%ds" % cooldown if count > 0 and cooldown > 0 else "", problem.is_empty())
		button.set_marked(active or immune or (index == hotbar_highlight and Time.get_ticks_msec() < hotbar_highlight_until))
		if active:
			button.cooldown.text = "%ds" % maxi(1, ceili(ui.game.combat.cast_until - ui.game.active_time))
		button.accessibility_name = "%s, %d remaining" % [item, count]
		button.tooltip_text = button.accessibility_name + (" · " + problem if not problem.is_empty() else "")

func update_joy(position: Vector2) -> void:
	var offset := position - joy_center
	var length := offset.length()
	var deadzone := joy_radius * 0.09
	var travel := joy_radius * 0.68
	var magnitude := clampf((length - deadzone) / (travel - deadzone), 0.0, 1.0)
	ui.game.direction = offset.normalized() * magnitude

func release_joystick() -> void:
	touch = -1
	ui.game.direction = Vector2.ZERO

func release_touch() -> void:
	release_joystick()
	for action in combat_presses.values():
		action.set_finger_pressed(false)
	combat_presses.clear()
	hud_taps.clear()

func refresh_combat(job: String) -> void:
	var now: float = ui.game.active_time
	var combat = ui.game.combat
	var actor: Dictionary = combat.player
	var blocked_reason := "Unavailable" if ui.game.save_blocked or ui.game.background else ""
	buttons["Attack"].set_state(maxf(0.0, actor.ready[0] - now), combat.ATTACK_DELAY, blocked_reason, false)
	var dodge_reason := "Low stamina" if combat.stamina < combat.DODGE_COST else blocked_reason
	var block_reason := "Low stamina" if combat.stamina < combat.BLOCK_COST else blocked_reason
	buttons["Dodge"].set_state(maxf(0.0, actor.get("dodge_ready", 0.0) - now), combat.DODGE_COOLDOWN, dodge_reason, actor.dodge > now)
	buttons["Block"].set_state(0.0, 0.0, block_reason, actor.guard > now)
	if skills_checked_for != job or skills_checked_at < 0.0 or now < skills_checked_at or now - skills_checked_at >= 0.12:
		skills_checked_for = job
		skills_checked_at = now
		skill_can_cast = combat.player_skill_available(job)
	for index in [1, 2]:
		var name_text: String = ui.game.content.classes[job][index - 1]
		var action: Button = buttons["Skill %d" % index]
		action.set_content(name_text, Art.icon(ui.SKILL_INFO[name_text][0]))
		var remaining := maxf(0.0, actor.ready[index] - now)
		var reason := blocked_reason
		if reason.is_empty() and remaining == 0.0 and not skill_can_cast:
			reason = "No ally" if job == "Cleric" else "No target"
		var active: bool = actor.get("skill_effects", {}).get(index, 0.0) > now
		action.set_state(remaining, combat.SKILL_DELAYS[job][index - 1], reason, active)

func refresh() -> void:
	if is_instance_valid(achievement_toast) and Time.get_ticks_msec() >= toast_until:
		clear_achievement_toast()
	var flash: float = (ui.game.teleport_until - Time.get_ticks_msec()) / 420.0
	teleport_flash.visible = flash > 0.0
	if teleport_flash.visible:
		teleport_flash.color = Color(0.48, 0.74, 0.93, flash * 0.48)
	var in_game: bool = ui.game.world != "Title"
	var dungeon: bool = ui.game.world == "Dungeon"
	hotbar.visible = dungeon and not ui.game.blocked
	profile_target.visible = in_game and not ui.game.blocked
	if hotbar.visible:
		refresh_hotbar()
	notice.position.y = hotbar.position.y - 34 if hotbar.visible else view_safe.end.y - 58
	notice_coins.position.y = notice.position.y + 22
	for key in buttons:
		buttons[key].visible = in_game and not ui.game.blocked and (key in ["Interact", "Pause"] or dungeon)
	buttons["Block"].visible = buttons["Block"].visible and ui.game.slot.get("class") == "Guardian"
	if in_game and not ui.game.blocked:
		var target: Dictionary = ui.game.interaction_target()
		buttons["Interact"].visible = not target.is_empty()
		if not target.is_empty():
			buttons["Interact"].text = target.label
			buttons["Interact"].accessibility_name = target.label
	notice.visible = in_game and not ui.game.blocked
	notice.text = ui.game.message if Time.get_ticks_msec() < ui.game.message_until else ""
	notice_coins.visible = notice.visible and not notice.text.is_empty() and ui.game.message_amount >= 0
	if notice_coins.visible and notice_coins.get_meta("amount", -1) != ui.game.message_amount:
		navigation.fill_currency(notice_coins, ui.game.message_amount, 14, 19)
		notice_coins.set_meta("amount", ui.game.message_amount)
	status.visible = in_game and not ui.game.blocked
	portrait.visible = status.visible
	health_text.visible = status.visible
	hud_wallet.visible = status.visible
	stamina_text.visible = dungeon and status.visible
	ward_text.visible = false
	place_text.visible = status.visible
	wallet_layout(dungeon)
	refresh_party_panels(dungeon and not ui.game.blocked)
	if in_game:
		var location: String = ui.game.world
		if ui.game.world == "Interior":
			location = ui.game.content.buildings[ui.game.building]
		if dungeon:
			var left := maxf(0.0, Rules.GRACE - ui.game.slot.raid.elapsed)
			var timer := "%02d:%02d" % [floori(ceili(left) / 60.0), ceili(left) % 60] if left > 0.0 else "%.2f× corruption" % ui.game.combat.multiplier()
			if ui.game.slot.raid.cleared:
				timer = "Dungeon cleared · Exit open" if ui.game.slot.raid.floor == 4 else "Stairs open"
			location = "%s  ·  %s F%d  ·  %s" % [ui.game.content.levels[ui.game.slot.raid.floor][0],
				ui.game.content.difficulties[ui.game.slot.raid.difficulty], ui.game.slot.raid.floor + 1, timer]
			var stamina: float = ui.game.combat.stamina
			stamina_text.text = "%d / %d STA" % [ceili(stamina), ceili(Rules.max_stamina(ui.game.slot))]
			var immune: float = ui.game.combat.immune_remaining(ui.game.combat.player)
			ward_text.visible = status.visible and immune > 0.0
			if ward_text.visible:
				ward_text.text = "%ds" % ceili(immune)
			if not ui.game.blocked:
				refresh_combat(ui.game.slot["class"])
		var bronze: int = ui.game.slot.bronze + ui.game.slot.raid.get("coins", 0)
		var job: String = ui.game.slot["class"]
		if portrait_class != job:
			portrait_class = job
			portrait.texture = Art.portrait(job)
		status.text = "%s  Lv %d" % [job, ui.game.slot.level]
		health_text.text = "%d / %d HP" % [ceili(ui.game.slot.hp), ceili(Rules.max_hp(ui.game.slot))]
		if bronze != hud_money:
			hud_money = bronze
			navigation.fill_currency(hud_wallet, bronze, 13, 16)
		if place_text.text != location:
			place_text.text = location
			locus_layout()
	overlay.queue_redraw()

func refresh_party_panels(show_panels: bool) -> void:
	main_party_scroll.visible = show_panels
	if not show_panels:
		party_toggle.hide()
		party_scroll.hide()
		return
	var raid: Dictionary = ui.game.slot.raid
	if party_raid_id != raid.id:
		party_raid_id = raid.id
		party_expanded = false
		main_party_scroll.scroll_vertical = 0
		party_scroll.scroll_vertical = 0
	var contracts := {}
	for entry in ui.game.slot.contracts:
		contracts[entry.id] = entry
	var groups: Dictionary = raid.get("groups", {})
	var roster := []
	for id in [Expeditions.MAIN] + groups.keys().filter(func(key): return key != Expeditions.MAIN):
		var group: Dictionary = groups.get(id, {})
		var members: Array = group.get("members", []).filter(func(member): return contracts.has(member))
		var main: bool = id == Expeditions.MAIN
		if not main and members.is_empty():
			continue
		var leader: String = "" if main else ui.game.combat.groups.get(id, {}).get("leader", group.get("leader", ""))
		if main:
			members.push_front("")
		elif leader in members:
			members.erase(leader)
			members.push_front(leader)
		roster.append([id, group.get("name", Expeditions.party_name(ui.game.slot, id)), leader, members])
	if roster != party_roster:
		party_roster = roster
		rebuild_party_panels(ui.game.slot.get("name", "Adventurer"))
	party_toggle.visible = roster.size() > 1
	party_toggle.text = "%d %s  %s" % [roster.size() - 1, "party" if roster.size() == 2 else "parties", "−" if party_expanded else "+"]
	party_toggle.accessibility_name = "Hide other expedition parties" if party_expanded else "Show other expedition parties"
	party_scroll.visible = party_toggle.visible and party_expanded
	var max_hp := ceili(Rules.max_hp(ui.game.slot))
	for entry in party_meters:
		if not entry.main and not party_scroll.visible:
			continue
		var hp: float = ui.game.slot.hp if entry.member.is_empty() else contracts[entry.member].hp
		var bar: ProgressBar = entry.bar
		bar.max_value = max_hp
		bar.value = ceili(hp)

func rebuild_party_panels(player_name: String) -> void:
	party_meters.clear()
	for list in [main_party_list, other_party_list]:
		for child in list.get_children():
			list.remove_child(child)
			child.queue_free()
	for group in party_roster:
		var main: bool = group[0] == Expeditions.MAIN
		var list := main_party_list if main else other_party_list
		var section := VBoxContainer.new() if main else navigation.inset_column(list, UiSkin.RECESSED, 0.0, 6.0)
		if main:
			list.add_child(section)
		section.mouse_filter = Control.MOUSE_FILTER_PASS
		section.add_theme_constant_override("separation", 4)
		var heading := UiSkin.title(group[1], 15)
		heading.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		section.add_child(heading)
		for member in group[3]:
			var row := VBoxContainer.new()
			row.mouse_filter = Control.MOUSE_FILTER_PASS
			row.add_theme_constant_override("separation", 1)
			section.add_child(row)
			var leader: bool = member == group[2]
			var name_text: String = player_name if member.is_empty() else member
			var label := UiSkin.label(name_text + (" · Leader" if leader else ""), 13)
			label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			row.add_child(label)
			var bar := navigation.progress_meter(0, 1, UiSkin.HEALTH)
			bar.accessibility_name = name_text + " health"
			row.add_child(bar)
			party_meters.append({"member": member, "bar": bar, "main": main})
	fit_party_panels()

func announce_achievements(ids: Array) -> void:
	clear_achievement_toast()
	var entry := Achievements.find(ids.front())
	if entry.is_empty():
		return
	achievement_toast = PanelContainer.new()
	achievement_toast.z_index = 20
	achievement_toast.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	achievement_toast.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	achievement_toast.add_theme_stylebox_override("panel", UiSkin.inset(Color("#203028"), UiSkin.GOOD, 9))
	ui.root.add_child(achievement_toast)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 9)
	achievement_toast.add_child(row)
	row.add_child(UiSkin.image(Art.icon(entry[4]), 30, 32))
	var copy := VBoxContainer.new()
	row.add_child(copy)
	copy.add_child(UiSkin.title("Achievement earned" if ids.size() == 1 else "%d achievements earned" % ids.size(), 16, UiSkin.GOOD))
	var title_text: String = entry[1]
	if ids.size() > 1:
		title_text += " + %d more" % (ids.size() - 1)
	copy.add_child(UiSkin.label(title_text, 14))
	achievement_toast.reset_size()
	achievement_toast.position = Vector2(view_safe.end.x - achievement_toast.size.x - 19, view_safe.position.y + 68)
	toast_until = Time.get_ticks_msec() + 3600

func clear_achievement_toast() -> void:
	if is_instance_valid(achievement_toast):
		achievement_toast.hide()
		achievement_toast.queue_free()
		achievement_toast = null

func wallet_layout(dungeon: bool) -> void:
	profile_target.size = Vector2(PROFILE_SIZE.x, DUNGEON_PROFILE_HEIGHT if dungeon else PROFILE_SIZE.y)
	hud_wallet.position.y = hud_origin.y + (74 if dungeon else 52)

func draw_controls() -> void:
	if ui.game.world == "Title" or ui.game.blocked:
		return
	var trim := Color("#b2986e")
	var player_plate := Rect2(hud_origin, profile_target.size)
	overlay.draw_style_box(hud_plate, player_plate)
	overlay.draw_rect(Rect2(hud_origin + Vector2(6, 6), Vector2(35, 43)), Color("#4e424c79"))
	overlay.draw_string(UiSkin.THEME.default_font, hud_origin + Vector2(164, 13), "›", HORIZONTAL_ALIGNMENT_LEFT, -1, 19, PAPER)
	overlay.draw_style_box(hud_dim_plate if ui.game.world != "Dungeon" else hud_plate, place_text.get_rect())
	draw_joystick(trim)
	if ui.game.world == "Dungeon" and hotbar.visible:
		var bar := hotbar.get_rect().grow(6.0)
		overlay.draw_rect(Rect2(bar.position + Vector2(1, 4), bar.size), Color("#080a0c80"))
		overlay.draw_style_box(hotbar_plate, bar)
	var hp: float = ui.game.combat.shown_hp(ui.game.combat.player, ui.game.slot.hp) if ui.game.world == "Dungeon" else ui.game.slot.hp
	overlay.draw_texture_rect(heart_icon, Rect2(hud_origin + Vector2(45, 28), Vector2(12, 12)), false)
	hud_bar(Rect2(hud_origin + Vector2(45, 43), Vector2(122, 4)), hp / Rules.max_hp(ui.game.slot), UiSkin.HEALTH)
	if ui.game.world == "Dungeon":
		var max_stamina := Rules.max_stamina(ui.game.slot)
		overlay.draw_texture_rect(stamina_icon, Rect2(hud_origin + Vector2(45, 51), Vector2(12, 12)), false)
		hud_bar(Rect2(hud_origin + Vector2(45, 66), Vector2(122, 4)), ui.game.combat.stamina / max_stamina, UiSkin.STAMINA)
		if ward_text.visible:
			overlay.draw_texture_rect(shield_icon, Rect2(hud_origin + Vector2(135, 28), Vector2(12, 12)), false)
		if not ui.game.combat.casting.is_empty():
			var channel_at := Vector2(view_safe.get_center().x - 112, hotbar.position.y - 68)
			var casting: String = ui.game.combat.casting
			var label := "Returning" if casting == "Return" else "Reviving " + casting
			var seconds := maxf(0.0, ui.game.combat.cast_until - ui.game.active_time)
			overlay.draw_style_box(hud_plate, Rect2(channel_at, Vector2(224, 34)))
			overlay.draw_string(UiSkin.THEME.default_font, channel_at + Vector2(10, 17), "%s  %.1fs" % [label, seconds],
				HORIZONTAL_ALIGNMENT_LEFT, -1, 13, PAPER)
			hud_bar(Rect2(channel_at + Vector2(9, 22), Vector2(206, 5)), ui.game.combat.cast_fraction(),
				Color("#87b6ec") if casting == "Return" else Color("#ed9952"))
		draw_minimap()

func draw_joystick(trim: Color) -> void:
	var radius := joy_radius - 1.0
	var held := touch != -1
	var accent := Color("#ffe3a0") if held else Color("#bc9a69")
	overlay.draw_circle(joy_center + Vector2(0, 4), radius + 2.0, Color("#080b10a6"), true, -1.0, true)
	overlay.draw_circle(joy_center, radius, Color("#151a23c2"), true, -1.0, true)
	overlay.draw_circle(joy_center, radius - 5.0, Color("#2427366e"), true, -1.0, true)
	overlay.draw_arc(joy_center, radius, 0, TAU, 52, accent, 2.15, true)
	overlay.draw_arc(joy_center, radius - 5, 0, TAU, 48, Color(trim, 0.26), 1.0, true)
	for compass in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		var mark: Vector2 = joy_center + compass * (radius - 11.0)
		var side: Vector2 = compass.orthogonal() * 4.2
		var active_direction: bool = ui.game.direction.dot(compass) > 0.40
		overlay.draw_colored_polygon(PackedVector2Array([mark, mark - compass * 6.0 + side,
			mark - compass * 4.0, mark - compass * 6.0 - side]), accent if active_direction else Color(trim, 0.73))
	var knob: Vector2 = joy_center + ui.game.direction * radius * 0.58
	overlay.draw_circle(knob + Vector2(0, 2), radius * 0.34 + 2.0, Color("#0e0d16b0"), true, -1.0, true)
	overlay.draw_circle(knob, radius * 0.34, Color("#a17b4cee") if held else Color("#7c6446ce"), true, -1.0, true)
	overlay.draw_arc(knob, radius * 0.34, 0, TAU, 32, accent, 1.6, true)
	overlay.draw_arc(knob, radius * 0.29, -2.88, -0.45, 16, Color(accent, 0.56), 1.0, true)

func draw_minimap() -> void:
	var sc := Vector2(view_safe.end.x - 72, view_safe.position.y + 120)
	var player_tile := Maze.tile_at(ui.game.pos)
	if map_maze != ui.game.maze or map_center != player_tile or map_revealed != ui.game.revealed.size():
		map_maze = ui.game.maze
		map_center = player_tile
		map_revealed = ui.game.revealed.size()
		map_points.clear()
		for dy in range(-14, 15):
			for dx in range(-14, 15):
				if ui.game.revealed.has(player_tile + Vector2i(dx, dy)):
					map_points.append(Vector2(dx, dy) * 3.0)
	overlay.draw_style_box(hud_dim_plate, Rect2(sc - Vector2(44, 44), Vector2(88, 88)))
	var passage_color: Color = ui.game.view.FLOOR_ACCENTS[ui.game.slot.raid.floor]
	for offset in map_points:
		overlay.draw_rect(Rect2(sc + offset, Vector2(3, 3)), passage_color)
	overlay.draw_circle(sc, 3, PAPER)

func hud_bar(bounds: Rect2, fraction: float, color: Color) -> void:
	overlay.draw_rect(bounds.grow(1), Color("#1a161a"))
	overlay.draw_rect(bounds, Color("#403136"))
	overlay.draw_rect(Rect2(bounds.position, Vector2(bounds.size.x * clampf(fraction, 0.0, 1.0), bounds.size.y)), color)

func use_raid_item(item: String, from_inventory: bool = false) -> void:
	if ui.game.world != "Dungeon" or not Rules.QUICK_ITEMS.has(item):
		return
	var problem: String = ui.game.combat.quick_item_problem(item)
	if not problem.is_empty():
		if from_inventory:
			navigation.message_in_panel(problem)
		else:
			ui.game.notify_user(problem)
		return
	if item == "Scroll of Return":
		request_return()
	elif ui.game.combat.use_quick_item(item):
		if from_inventory:
			if item == "Phoenix Feather":
				navigation.close_panel()
			else:
				ui.bag.inventory()
	elif from_inventory:
		navigation.message_in_panel(ui.game.message)

func request_return() -> void:
	if ui.game.world != "Dungeon" or ui.game.save_blocked:
		return
	var problem: String = ui.game.combat.quick_item_problem(Items.RETURN)
	var owned: int = ui.game.slot.items.get(Items.RETURN, 0)
	var description := "Extract your party after 5 seconds. Movement or damage interrupts the channel.\n\nReturn scrolls carried: %d" % owned
	if is_instance_valid(navigation.panel):
		navigation.show_confirmation("Use Return Scroll?", description, "Start return", start_confirmed_return, problem, "scroll")
	else:
		navigation.standalone_confirmation("Use Return Scroll?", description, "Start return", start_confirmed_return, "scroll", problem)

func start_confirmed_return() -> void:
	if ui.game.world != "Dungeon" or not ui.game.combat.quick_item_problem("Scroll of Return").is_empty():
		return
	navigation.close_panel()
	ui.game.combat.start_return()
