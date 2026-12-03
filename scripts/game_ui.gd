extends CanvasLayer

const Expeditions = preload("res://scripts/expeditions.gd")
const Items = preload("res://scripts/consumables.gd")

const Economy = preload("res://scripts/economy.gd")

const Rules = preload("res://scripts/rules.gd")
const HomeStorage = preload("res://scripts/home_storage.gd")
const MarketRules = preload("res://scripts/market.gd")
const Achievements = preload("res://scripts/achievements.gd")
const GuildRules = preload("res://scripts/guild.gd")
const UiSkin = preload("res://scripts/ui_skin.gd")
const ChoiceGrid = preload("res://scripts/ui_choice_grid.gd")
const CombatButton = preload("res://scripts/hud_combat_button.gd")
const Art = preload("res://scripts/rpg_art.gd")
const EDIT_ICON = preload("res://assets/edit.png")
const Maze = preload("res://scripts/maze.gd")
const Startup = preload("res://scenes/startup.tscn")
const INK := Color("#19171c")
const PAPER := UiSkin.GOLD
const MOSS := UiSkin.STAMINA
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
const PROFILE_SIZE := Vector2(222, 76)
const HOTBAR_CELL := 48
const HOTBAR_GAP := 5
const ATTRIBUTES := {
	"STR": "Strength", "VIT": "Vitality", "AGI": "Agility",
	"INT": "Intelligence", "END": "Endurance", "LUK": "Luck",
}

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

var game
var start_screen: Control
var confirmation: ColorRect
var quest_tab := "Available"
var root: Control
var panel: PanelContainer
var backdrop: ColorRect
var scroll: ScrollContainer
var stack: VBoxContainer
var body: HBoxContainer
var footer: HBoxContainer
var feedback: Label
var heading_text := ""
var bag_tab := "Equipment"
var storage_withdraw := false
var bag_filter := ""
var bag_order := "Name"
var selection := ""
var gear_context := ""
var gear_selection := ""
var rows: VBoxContainer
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
var sale_selection := {}
var sale_item := ""
var sale_quantity := 1
var sale_bulk := false
var sell_return: Callable
var notice_coins: HBoxContainer
var total_currency: HBoxContainer
var expedition_return: Callable
var recruit_catalog := Art.COMPANIONS.merged(Expeditions.REINFORCEMENTS)
var merchant_mode := ""
var merchant_selected := ""
var merchant_amount := 1
var merchant_timer: Label
var merchant_epoch := -1
var quantity_label: Label
var purchase_button: Button
var merchant_controls: VBoxContainer
var quantity_minus: Button
var quantity_plus: Button
var quantity_max: Button
var hud_taps := {}
var modal_back := Callable()
var profile_back := Callable()
var profile_slot := ""
var pending := {}
var pending_labels := {}
var pending_add := {}
var pending_remove := {}
var pending_summary: Label
var pending_preview: Label
var apply_points: Button
var requested_panel := Vector2(650, 443)
var notice: Label
var party_toggle := Button.new()
var party_scroll := ScrollContainer.new()
var party_expanded := false
var ally_status: Label
var touch := -1
var buttons := {}
var style: StyleBox
var shell_title: Label
var detail_pane: PanelContainer
var detail_action_row: VBoxContainer
var detail_fraction := 0.40
var profile_tab := "Profile"
var contract_filter := "All"
var contract_scroll := 0
var party_selected := ""
var quest_selected := ""
var quest_detail_open := false
var achievement_toast: PanelContainer
var toast_until := 0

const CLASS_ICONS := {"Warrior": "guild_combat", "Guardian": "shield", "Assassin": "dagger",
	"Ranger": "bow", "Mage": "staff", "Cleric": "heart"}
const CLASS_ACCENTS := {"Warrior": Color("#e38678"), "Guardian": Color("#96b8cd"), "Assassin": Color("#cb9bd9"),
	"Ranger": Color("#9cc787"), "Mage": Color("#86b8ef"), "Cleric": Color("#e8c072")}
const CLASS_ROLES := {
	"Warrior": "Fights at close range and deals melee damage.",
	"Guardian": "Draws nearby enemies and guards against incoming blows.",
	"Assassin": "Closes gaps quickly and strikes individual targets.",
	"Ranger": "Attacks from a distance with focused or area fire.",
	"Mage": "Deals ranged area damage and can slow enemies.",
	"Cleric": "Heals nearby allies and supports the party."
}
const SKILL_INFO := {
	"Whirlwind": ["combat:whirlwind", "Strike enemies around the warrior."],
	"Power Strike": ["combat:power_strike", "Deliver a heavy blow to one target."],
	"Taunt": ["combat:taunt", "Draw nearby enemies’ attacks for four seconds."],
	"Iron Defense": ["combat:iron_defense", "Reduce incoming damage for five seconds."],
	"Shadow Step": ["combat:shadow_step", "Dash toward the target and briefly evade damage."],
	"Fatal Strike": ["combat:fatal_strike", "Deliver a heavy strike to one target."],
	"Piercing Arrow": ["combat:piercing_arrow", "Fire through enemies in a line."],
	"Arrow Rain": ["combat:arrow_rain", "Damage enemies around the target."],
	"Fireball": ["combat:fireball", "Damage enemies around the target."],
	"Frost Nova": ["combat:frost_nova", "Launch an ice projectile that damages enemies around its impact and slows them for 3 seconds. Cooldown 10 seconds."],
	"Heal": ["combat:heal", "Restore health to a nearby wounded ally."],
	"Holy Sanctuary": ["combat:holy_sanctuary", "Restore health to nearby wounded allies."]
}
const QUEST_TITLES := {"Kills": "Dungeon Hunt", "Materials": "Goblin Ear Delivery",
	"Bosses": "Boss Bounty", "Corruption": "Corruption Hunt", "Clear": "Full Descent",
	"Speed": "Timed Descent", "Contracts": "Party Contract"}
const QUEST_ICONS := {"Kills": "guild_combat", "Materials": "ear", "Bosses": "crown",
	"Corruption": "rune", "Clear": "guild_dungeon", "Speed": "hourglass", "Contracts": "guild_party"}
const QUEST_CONDITIONS := {
	"Kills": "Eligible dungeon enemies count after you accept the quest.",
	"Materials": "Progress reflects Goblin Ears in your pack. Claiming uses five ears.",
	"Bosses": "Boss defeats count after you accept the quest.",
	"Corruption": "Only eligible defeats after corruption starts count.",
	"Clear": "Clear all five floors in one raid.",
	"Speed": "Clear all five floors. The timer counts active dungeon time.",
	"Contracts": "Finish a full raid with at least one companion and every starting contract intact."
}

func _init(owner) -> void:
	game = owner

func _ready() -> void:
	root = Control.new()
	root.theme = UiSkin.THEME
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	style = UiSkin.THEME.get_stylebox("panel", "PanelContainer")
	overlay = Control.new()
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(overlay)
	overlay.draw.connect(draw_controls)
	portrait = TextureRect.new()
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.size = Vector2(49, 56)
	root.add_child(portrait)
	status = UiSkin.label("", 17, PAPER)
	root.add_child(status)
	health_text = UiSkin.label("", 13, UiSkin.TEXT)
	root.add_child(health_text)
	hud_wallet = currency_row(0, 13, 16)
	root.add_child(hud_wallet)
	stamina_text = UiSkin.label("", 12, UiSkin.MUTED)
	root.add_child(stamina_text)
	ward_text = UiSkin.label("", 12, UiSkin.GOLD)
	root.add_child(ward_text)
	place_text = UiSkin.label("", 15, PAPER)
	place_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	place_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	place_text.size = Vector2(356, 30)
	root.add_child(place_text)
	ally_status = UiSkin.label("", 13, UiSkin.TEXT)
	root.add_child(party_toggle)
	party_toggle.hide()
	UiSkin.button_styles(party_toggle)
	party_toggle.pressed.connect(func():
		party_expanded = not party_expanded
		refresh())
	root.add_child(party_scroll)
	party_scroll.hide()
	party_scroll.add_theme_stylebox_override("panel", UiSkin.inset(UiSkin.RECESSED))
	party_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	party_scroll.add_child(ally_status)
	ally_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	notice = UiSkin.label("", 15, UiSkin.TEXT)
	notice.size = Vector2(470, 34)
	notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	notice.add_theme_color_override("font_shadow_color", Color.BLACK)
	notice.add_theme_constant_override("shadow_offset_y", 2)
	root.add_child(notice)
	notice_coins = currency_row(0, 14, 19)
	notice_coins.alignment = BoxContainer.ALIGNMENT_CENTER
	root.add_child(notice_coins)
	for key in COMBAT_LAYOUT:
		var action := CombatButton.new()
		action.primary = key == "Attack"
		root.add_child(action)
		action.set_content(key, Art.icon("combat:" + key.to_lower()) if key in ["Attack", "Dodge", "Block"] else null)
		action.pressed.connect(game.controls.bind(key))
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
		button.pressed.connect(game.controls.bind(name_text))
		root.add_child(button)
		buttons[name_text] = button
	profile_target = Button.new()
	profile_target.accessibility_name = "Open character profile"
	profile_target.tooltip_text = "Character profile"
	profile_target.flat = true
	profile_target.focus_mode = Control.FOCUS_NONE
	profile_target.size = PROFILE_SIZE
	profile_target.pressed.connect(open_profile.bind(close_panel))
	root.add_child(profile_target)
	hotbar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hotbar.add_theme_constant_override("h_separation", HOTBAR_GAP)
	hotbar.add_theme_constant_override("v_separation", HOTBAR_GAP)
	root.add_child(hotbar)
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
	root.add_child(teleport_flash)
	teleport_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	start_screen = Startup.instantiate()
	start_screen.ui = self
	root.add_child(start_screen)
	start_screen.hide()
	root.resized.connect(layout_hud)
	layout_hud()

func safe_viewport() -> Rect2:
	var size := get_viewport().get_visible_rect().size
	if not OS.has_feature("android"):
		return Rect2(Vector2.ZERO, size)
	var screen := Vector2(DisplayServer.screen_get_size())
	var actual := Rect2(DisplayServer.get_display_safe_area())
	if screen.x <= 0 or screen.y <= 0 or actual.size.x <= 0 or actual.size.y <= 0:
		return Rect2(Vector2.ZERO, size)
	var scale := size / screen
	return Rect2(actual.position * scale, actual.size * scale).intersection(Rect2(Vector2.ZERO, size))

func layout_hud() -> void:
	if not is_instance_valid(status):
		return
	view_safe = safe_viewport()
	hud_origin = view_safe.position + Vector2(14, 14)
	portrait.position = hud_origin + Vector2(4, 8)
	status.position = hud_origin + Vector2(55, 4)
	health_text.position = hud_origin + Vector2(73, 27)
	hud_wallet.position = hud_origin + Vector2(55, 52)
	stamina_text.position = hud_origin + Vector2(73, 47)
	ward_text.position = hud_origin + Vector2(183, 26)
	party_toggle.size = Vector2(146, 44)
	party_toggle.position = Vector2(view_safe.end.x - 154, view_safe.position.y + 165)
	party_scroll.position = party_toggle.position + Vector2(-77, 44)
	party_scroll.size = Vector2(223, minf(125, view_safe.size.y * 0.22))
	ally_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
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
	fit_panel()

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

func locus_layout() -> void:
	var wide: bool = game.world == "Dungeon"
	place_text.size = Vector2(383.0 if wide else 182.0, 32.0)
	place_text.position = Vector2(view_safe.get_center().x - place_text.size.x * 0.5, view_safe.position.y + 15.0)

func _input(event: InputEvent) -> void:
	if game.blocked or game.world == "Title" or game.background or start_screen.loading:
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			if press_hud(event.index, event.position):
				get_viewport().set_input_as_handled()
		elif finish_hud_press(event.index, event.position, event.canceled):
			get_viewport().set_input_as_handled()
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
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.device == InputEvent.DEVICE_ID_EMULATION and (hud_tap_target(event.position) != null
				or gameplay_button_at(event.position) or on_joystick(event.position) or touch >= 0
				or (hotbar.visible and hotbar.get_global_rect().has_point(event.position))):
			get_viewport().set_input_as_handled()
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
	game.controls(key)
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
	if game.world != "Dungeon" or game.blocked or game.background or game.save_blocked:
		return
	var item: String = Rules.hotbar(game.slot)[index]
	var previous: int = game.slot.items.get(item, 0)
	use_raid_item(item)
	if game.slot.items.get(item, 0) < previous:
		hotbar_highlight = index
		hotbar_highlight_until = Time.get_ticks_msec() + 720
	refresh()

func refresh_hotbar() -> void:
	var assignments := Rules.hotbar(game.slot)
	for index in Rules.HOTBAR_SIZE:
		var item: String = assignments[index]
		var button := quick_buttons[index]
		if item.is_empty():
			button.update_stack(null, "·", "", false)
			button.set_marked(false)
			button.accessibility_name = "Empty slot %d" % (index + 1)
			button.tooltip_text = button.accessibility_name
			continue
		var count: int = game.slot.items.get(item, 0)
		var problem: String = game.combat.quick_item_problem(item)
		var cooldown := ceili(game.combat.player.potion - game.active_time) if Items.HEALING.has(item) else 0
		var size_mark: String = item.left(1) if Items.HEALING.has(item) else ""
		var casting: String = game.combat.casting
		var active := (item == Items.RETURN and casting == "Return") or (item == Items.FEATHER and not casting.is_empty() and casting != "Return")
		var immune: bool = item == Items.SUPERIOR and game.combat.player.get("recovery", {}).get("effect", "") == "superior" and game.combat.immune_remaining(game.combat.player) > 0.0
		button.update_stack(quick_icons[item], "%s×%d" % [size_mark, count],
			"%ds" % cooldown if count > 0 and cooldown > 0 else "", problem.is_empty())
		button.set_marked(active or immune or (index == hotbar_highlight and Time.get_ticks_msec() < hotbar_highlight_until))
		if active:
			button.cooldown.text = "%ds" % maxi(1, ceili(game.combat.cast_until - game.active_time))
		button.accessibility_name = "%s, %d remaining" % [item, count]
		button.tooltip_text = button.accessibility_name + (" · " + problem if not problem.is_empty() else "")

func update_joy(position: Vector2) -> void:
	var offset := position - joy_center
	var length := offset.length()
	var deadzone := joy_radius * 0.09
	var travel := joy_radius * 0.68
	var magnitude := clampf((length - deadzone) / (travel - deadzone), 0.0, 1.0)
	game.direction = offset.normalized() * magnitude

func release_joystick() -> void:
	touch = -1
	game.direction = Vector2.ZERO

func release_touch() -> void:
	release_joystick()
	for action in combat_presses.values():
		action.set_finger_pressed(false)
	combat_presses.clear()
	hud_taps.clear()

func refresh_combat(job: String) -> void:
	var now: float = game.active_time
	var combat = game.combat
	var actor: Dictionary = combat.player
	var blocked_reason := "Unavailable" if game.save_blocked or game.background else ""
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
		var name_text: String = game.content.classes[job][index - 1]
		var action: Button = buttons["Skill %d" % index]
		action.set_content(name_text, Art.icon(SKILL_INFO[name_text][0]))
		var remaining := maxf(0.0, actor.ready[index] - now)
		var reason := blocked_reason
		if reason.is_empty() and remaining == 0.0 and not skill_can_cast:
			reason = "No ally" if job == "Cleric" else "No target"
		var active: bool = actor.get("skill_effects", {}).get(index, 0.0) > now
		action.set_state(remaining, combat.SKILL_DELAYS[job][index - 1], reason, active)

func refresh() -> void:
	if not is_instance_valid(root):
		return
	merchant_countdown()
	if is_instance_valid(achievement_toast) and Time.get_ticks_msec() >= toast_until:
		clear_achievement_toast()
	var flash: float = (game.teleport_until - Time.get_ticks_msec()) / 420.0
	teleport_flash.visible = flash > 0.0
	if teleport_flash.visible:
		teleport_flash.color = Color(0.48, 0.74, 0.93, flash * 0.48)
	var in_game: bool = game.world != "Title"
	var dungeon: bool = game.world == "Dungeon"
	hotbar.visible = dungeon and not game.blocked
	profile_target.visible = in_game and not game.blocked
	if hotbar.visible:
		refresh_hotbar()
	notice.position.y = hotbar.position.y - 34 if hotbar.visible else view_safe.end.y - 58
	notice_coins.position.y = notice.position.y + 22
	for key in buttons:
		buttons[key].visible = in_game and not game.blocked and (key in ["Interact", "Pause"] or dungeon)
	buttons["Block"].visible = buttons["Block"].visible and game.slot.get("class") == "Guardian"
	if in_game and not game.blocked:
		var target: Dictionary = game.interaction_target()
		buttons["Interact"].visible = not target.is_empty()
		if not target.is_empty():
			buttons["Interact"].text = target.label
			buttons["Interact"].accessibility_name = target.label
	notice.visible = in_game and not game.blocked
	notice.text = game.message if Time.get_ticks_msec() < game.message_until else ""
	notice_coins.visible = notice.visible and not notice.text.is_empty() and game.message_amount >= 0
	if notice_coins.visible and notice_coins.get_meta("amount", -1) != game.message_amount:
		fill_currency(notice_coins, game.message_amount, 14, 19)
		notice_coins.set_meta("amount", game.message_amount)
	status.visible = in_game and not game.blocked
	portrait.visible = status.visible
	health_text.visible = status.visible
	hud_wallet.visible = status.visible
	stamina_text.visible = dungeon and status.visible
	ward_text.visible = false
	place_text.visible = status.visible
	wallet_layout(dungeon)
	party_toggle.visible = dungeon and not game.blocked
	party_scroll.visible = party_toggle.visible and party_expanded
	if in_game:
		var location: String = game.world
		if game.world == "Interior":
			location = game.content.buildings[game.building]
		if dungeon:
			var left := maxf(0.0, Rules.GRACE - game.slot.raid.elapsed)
			var timer := "%02d:%02d" % [floori(ceili(left) / 60.0), ceili(left) % 60] if left > 0.0 else "%.2f× corruption" % game.combat.multiplier()
			if game.slot.raid.cleared:
				timer = "Dungeon cleared · Exit open" if game.slot.raid.floor == 4 else "Stairs open"
			location = "%s  ·  %s F%d  ·  %s" % [game.content.levels[game.slot.raid.floor][0],
				game.content.difficulties[game.slot.raid.difficulty], game.slot.raid.floor + 1, timer]
			var parties: Dictionary = game.slot.raid.get("groups", {})
			party_toggle.text = "%d %s  %s" % [parties.size(), "party" if parties.size() == 1 else "parties", "▴" if party_expanded else "▾"]
			if party_scroll.visible:
				var lines := PackedStringArray()
				for id in parties:
					var members := PackedStringArray(parties[id].members)
					var main: bool = id == Expeditions.MAIN
					var leader: String = "You" if main else game.combat.groups.get(id, {}).get("leader", "")
					var state: String = game.combat.groups.get(id, {}).get("status", game.command)
					for member in members:
						if game.combat.contract(game.slot, member).get("down", 0.0) > 0.0:
							state = "Member down"
					lines.append("%s · %s\nLeader: %s\n%s" % [parties[id].name, state, leader, ", ".join(members)])
				ally_status.text = "\n\n".join(lines)
			var stamina: float = game.combat.stamina
			stamina_text.text = "%d / %d STA" % [ceili(stamina), ceili(Rules.max_stamina(game.slot))]
			var immune: float = game.combat.immune_remaining(game.combat.player)
			ward_text.visible = status.visible and immune > 0.0
			if ward_text.visible:
				ward_text.text = "%ds" % ceili(immune)
			if not game.blocked:
				refresh_combat(game.slot["class"])
		var bronze: int = game.slot.bronze + game.slot.raid.get("coins", 0)
		var job: String = game.slot["class"]
		if portrait_class != job:
			portrait_class = job
			portrait.texture = Art.portrait(job)
		status.text = "%s  Lv %d" % [job, game.slot.level]
		health_text.text = "%d / %d HP" % [ceili(game.slot.hp), ceili(Rules.max_hp(game.slot))]
		if bronze != hud_money:
			hud_money = bronze
			fill_currency(hud_wallet, bronze, 13, 16)
		if place_text.text != location:
			place_text.text = location
			locus_layout()
	overlay.queue_redraw()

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
	root.add_child(achievement_toast)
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
	profile_target.size = Vector2(PROFILE_SIZE.x, 97 if dungeon else PROFILE_SIZE.y)
	hud_wallet.position.y = hud_origin.y + (72 if dungeon else 52)

func draw_controls() -> void:
	if game.world == "Title" or game.blocked:
		return
	var trim := Color("#b2986e")
	var player_plate := Rect2(hud_origin, profile_target.size)
	overlay.draw_style_box(hud_plate, player_plate)
	overlay.draw_rect(Rect2(hud_origin + Vector2(7, 8), Vector2(42, 53)), Color("#4e424c79"))
	overlay.draw_string(UiSkin.THEME.default_font, hud_origin + Vector2(202, 19), "›", HORIZONTAL_ALIGNMENT_LEFT, -1, 19, PAPER)
	overlay.draw_style_box(hud_dim_plate if game.world != "Dungeon" else hud_plate, place_text.get_rect())
	draw_joystick(trim)
	if game.world == "Dungeon" and hotbar.visible:
		var bar := hotbar.get_rect().grow(6.0)
		overlay.draw_rect(Rect2(bar.position + Vector2(1, 4), bar.size), Color("#080a0c80"))
		overlay.draw_style_box(hotbar_plate, bar)
	var hp: float = game.combat.shown_hp(game.combat.player, game.slot.hp) if game.world == "Dungeon" else game.slot.hp
	overlay.draw_texture_rect(heart_icon, Rect2(hud_origin + Vector2(54, 28), Vector2(15, 15)), false)
	hud_bar(Rect2(hud_origin + Vector2(55, 44), Vector2(154, 5)), hp / Rules.max_hp(game.slot), UiSkin.HEALTH)
	if game.world == "Dungeon":
		var max_stamina := Rules.max_stamina(game.slot)
		overlay.draw_texture_rect(stamina_icon, Rect2(hud_origin + Vector2(54, 48), Vector2(15, 15)), false)
		hud_bar(Rect2(hud_origin + Vector2(55, 65), Vector2(154, 4)), game.combat.stamina / max_stamina, UiSkin.STAMINA)
		if ward_text.visible:
			overlay.draw_texture_rect(shield_icon, Rect2(hud_origin + Vector2(168, 27), Vector2(14, 14)), false)
		if not game.combat.casting.is_empty():
			var channel_at := Vector2(view_safe.get_center().x - 112, hotbar.position.y - 68)
			var casting: String = game.combat.casting
			var label := "Returning" if casting == "Return" else "Reviving " + casting
			var seconds := maxf(0.0, game.combat.cast_until - game.active_time)
			overlay.draw_style_box(hud_plate, Rect2(channel_at, Vector2(224, 34)))
			overlay.draw_string(UiSkin.THEME.default_font, channel_at + Vector2(10, 17), "%s  %.1fs" % [label, seconds],
				HORIZONTAL_ALIGNMENT_LEFT, -1, 13, PAPER)
			hud_bar(Rect2(channel_at + Vector2(9, 22), Vector2(206, 5)), game.combat.cast_fraction(),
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
		var active_direction: bool = game.direction.dot(compass) > 0.40
		overlay.draw_colored_polygon(PackedVector2Array([mark, mark - compass * 6.0 + side,
			mark - compass * 4.0, mark - compass * 6.0 - side]), accent if active_direction else Color(trim, 0.73))
	var knob: Vector2 = joy_center + game.direction * radius * 0.58
	overlay.draw_circle(knob + Vector2(0, 2), radius * 0.34 + 2.0, Color("#0e0d16b0"), true, -1.0, true)
	overlay.draw_circle(knob, radius * 0.34, Color("#a17b4cee") if held else Color("#7c6446ce"), true, -1.0, true)
	overlay.draw_arc(knob, radius * 0.34, 0, TAU, 32, accent, 1.6, true)
	overlay.draw_arc(knob, radius * 0.29, -2.88, -0.45, 16, Color(accent, 0.56), 1.0, true)

func draw_minimap() -> void:
	var sc := Vector2(view_safe.end.x - 72, view_safe.position.y + 120)
	var player_tile := Maze.tile_at(game.pos)
	if map_maze != game.maze or map_center != player_tile or map_revealed != game.revealed.size():
		map_maze = game.maze
		map_center = player_tile
		map_revealed = game.revealed.size()
		map_points.clear()
		for dy in range(-14, 15):
			for dx in range(-14, 15):
				if game.revealed.has(player_tile + Vector2i(dx, dy)):
					map_points.append(Vector2(dx, dy) * 3.0)
	overlay.draw_style_box(hud_dim_plate, Rect2(sc - Vector2(44, 44), Vector2(88, 88)))
	for offset in map_points:
		overlay.draw_rect(Rect2(sc + offset, Vector2(3, 3)), Color("#8a967f"))
	overlay.draw_circle(sc, 3, PAPER)

func hud_bar(bounds: Rect2, fraction: float, color: Color) -> void:
	overlay.draw_rect(bounds.grow(1), Color("#1a161a"))
	overlay.draw_rect(bounds, Color("#403136"))
	overlay.draw_rect(Rect2(bounds.position, Vector2(bounds.size.x * clampf(fraction, 0.0, 1.0), bounds.size.y)), color)

func close_panel() -> void:
	detail_pane = null
	detail_action_row = null
	modal_back = Callable()
	dismiss_confirmation()
	if is_instance_valid(backdrop):
		backdrop.hide()
		backdrop.queue_free()
		backdrop = null
	if is_instance_valid(panel):
		panel.queue_free()
		panel.hide()
		panel = null
	game.blocked = false
	if is_instance_valid(start_screen):
		start_screen.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_INHERITED
		start_screen.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	release_touch()

func open_panel(heading: String, width: int = 650, height: int = 443) -> void:
	var updating := is_instance_valid(panel) and heading == heading_text
	var old_offset := scroll.scroll_vertical if is_instance_valid(scroll) and updating else 0
	close_panel()
	heading_text = heading
	game.blocked = true
	start_screen.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	start_screen.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	backdrop = ColorRect.new()
	backdrop.color = Color(0.035, 0.035, 0.055, 0.70)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	backdrop.mouse_force_pass_scroll_events = false
	root.add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel = PanelContainer.new()
	panel.add_theme_stylebox_override("panel", style)
	root.add_child(panel)
	var frame := panel
	frame.draw.connect(func(): UiSkin.corners(frame, UiSkin.GOLD.darkened(0.17)))
	requested_panel = Vector2(width, height)
	fit_panel()

	stack = VBoxContainer.new()
	stack.mouse_filter = Control.MOUSE_FILTER_PASS
	stack.add_theme_constant_override("separation", 11)
	panel.add_child(stack)
	shell_title = UiSkin.title(heading)
	shell_title.add_theme_font_size_override("font_size", 27)
	stack.add_child(shell_title)
	stack.add_child(HSeparator.new())
	body = HBoxContainer.new()
	body.mouse_filter = Control.MOUSE_FILTER_PASS
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 14)
	stack.add_child(body)
	scroll = scroll_list(body)
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows = VBoxContainer.new()
	rows.mouse_filter = Control.MOUSE_FILTER_PASS
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", 12)
	scroll.add_child(rows)
	footer = HBoxContainer.new()
	footer.mouse_filter = Control.MOUSE_FILTER_PASS
	footer.add_theme_constant_override("separation", 10)
	stack.add_child(footer)
	feedback = UiSkin.label("", 14, UiSkin.GOLD)
	feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	feedback.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(feedback)
	if not updating:
		panel.modulate.a = 0.84
		panel.create_tween().tween_property(panel, "modulate:a", 1.0, 0.14)
	if old_offset > 0:
		restore_scroll(scroll, old_offset)

func fit_panel() -> void:
	if not is_instance_valid(panel):
		return
	var extent := requested_panel.min(view_safe.size - Vector2(28, 28))
	if is_instance_valid(detail_pane):
		detail_pane.custom_minimum_size.x = clampf((extent.x - 54) * detail_fraction, 232, 445)
	panel.size = extent
	panel.position = (view_safe.get_center() - panel.size * 0.5).round()

func scroll_list(parent: Container) -> ScrollContainer:
	var result := ScrollContainer.new()
	result.scroll_deadzone = 12
	result.follow_focus = true
	result.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	result.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(result)
	return result

func restore_scroll(target: ScrollContainer, value: int) -> void:
	await get_tree().process_frame
	if is_instance_valid(target) and target == scroll:
		target.scroll_vertical = value

func info(line: String) -> void:
	var label := UiSkin.label(line, 15, UiSkin.MUTED)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rows.add_child(label)

func message_in_panel(line: String) -> void:
	if is_instance_valid(feedback):
		feedback.text = line
		feedback.tooltip_text = line

func click(action: Callable) -> void:
	game.audio.play_sound("select")
	action.call()

func click_for(owner: PanelContainer, action: Callable) -> void:
	if is_instance_valid(owner) and owner == panel and owner.is_visible_in_tree():
		click(action)

func button_on(parent: Container, label: String, action: Callable, enabled: bool = true, active: bool = false) -> Button:
	var button := Button.new()
	button.mouse_filter = Control.MOUSE_FILTER_PASS
	button.action_mode = BaseButton.ACTION_MODE_BUTTON_RELEASE
	button.text = label
	var label_width: float = UiSkin.THEME.default_font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1,
		UiSkin.THEME.default_font_size).x
	button.custom_minimum_size = Vector2(maxf(label_width + 24.0, 70.0), UiSkin.TOUCH_HEIGHT)
	button.tooltip_text = label
	button.disabled = not enabled
	button.pressed.connect(click_for.bind(panel, action))
	UiSkin.button_styles(button, UiSkin.GOLD if active else UiSkin.LINE, active, active)
	parent.add_child(button)
	return button

func back() -> bool:
	if dismiss_confirmation():
		return true
	if modal_back.is_valid():
		modal_back.call()
		return true
	return start_screen.visible and start_screen.back()

func option(label: String, action: Callable, enabled: bool = true) -> void:
	var fixed := label in ["Back", "Leave service", "Back to village", "Resume", "Cancel"]
	if fixed:
		modal_back = action
	button_on(footer if fixed else rows, label, action, enabled)

func grid() -> GridContainer:
	var result := ChoiceGrid.new()
	result.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_child(result)
	return result

func tile(deck: GridContainer, label: String, icon_id: String, caption: String, action: Callable,
		enabled: bool = true, accent: Color = UiSkin.LINE, selected: bool = false, portrait: bool = false, cost: int = -1) -> Button:
	var icon := Art.portrait(icon_id) if portrait else Art.icon(icon_id)
	return deck.choice(label, icon, caption, click_for.bind(panel, action), enabled, accent, selected, portrait, [cost] if cost >= 0 else [])

func top_row() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_theme_constant_override("separation", 8)
	stack.add_child(row)
	stack.move_child(row, body.get_index())
	return row

func title() -> void:
	close_panel()
	game.world = "Title"
	game.view.hide()
	start_screen.show_menu()
	start_screen.animate_page()
	refresh()

func start_settings() -> void:
	audio_settings(title)
	button_on(footer, "Controls", controls_help.bind(start_settings))

func start_credits() -> void:
	open_panel("Credits", 585, 330)
	illustrated_line(rows, "banner", "Beneath the Village", "An indie dungeon RPG by Allan Eduard Alibo Jr.", 28)
	illustrated_line(rows, "book", "Type and engine", "Flavia Regular by Rautan Studio. Built with Godot.", 28)
	option("Back", title)

func request_title_quit() -> void:
	var leave := func(): get_tree().quit()
	var prompt := "Close the game?"
	if is_instance_valid(panel):
		show_confirmation("Quit Beneath the Village?", prompt, "Quit", leave, "", "door")
	else:
		standalone_confirmation("Quit Beneath the Village?", prompt, "Quit", leave, "door")

func confirm_character_deletion(index: int, character: String) -> void:
	var name_text := character + " · Slot %d" % index
	standalone_confirmation("Delete this save?", name_text + "\nProgress in this slot will be permanently removed.",
		"Delete save", func():
			close_panel()
			start_screen.deleted(index), "chest")
	footer.get_child(1).grab_focus()

func controls_help(origin: Callable = Callable()) -> void:
	open_panel("Controls", 720, 452)
	for row in [
		["boots", "Move", "Drag the joystick. On keyboard, use WASD or the arrow keys."],
		["door", "Interact", "Use the contextual button at doors, shops, loot and stairs. Keyboard E."],
		["sword", "Combat", "Use Attack and your two class skills. Keyboard Space, Q and R. Shift dodges. Guardians can block with C."],
		["pack", "Items and profile", "Tap an assigned hotbar slot to use it. Tap the portrait to open your profile. F uses a potion."],
		["map", "Map and pause", "Use the map and pause buttons. Keyboard M and Escape."],
	]:
		illustrated_line(rows, row[0], row[1], row[2], 33)
	option("Back", origin if origin.is_valid() else title)

func class_picker(slot: int) -> void:
	start_screen.new_character(slot)

func confirm_altar() -> void:
	standalone_confirmation("Cursed Altar", "Guardians will appear, including an empowered foe. Defeat them to claim the altar’s boon.",
		"Activate altar", func(): close_panel(); game.encounter.activate_altar(), "rune")

func dungeon_gate() -> void:
	open_panel("Dungeon entrance", 800, 455)
	illustrated_line(rows, "rune", "Choose difficulty", "Find the boss on each floor. Corruption grows after 15 active minutes. Leaving the raid early without extracting counts as defeat.")
	var deck := grid()
	for index in game.content.difficulties.size():
		var chosen: bool = index == game.slot.difficulty
		var unlocked: bool = index <= game.slot.unlocked
		tile(deck, game.content.difficulties[index], ["sword", "shield", "fire", "rune", "crown"][index],
			"Selected" if chosen else ("Available" if unlocked else "Locked"), set_difficulty.bind(index),
			unlocked, UiSkin.GOLD if chosen else UiSkin.LINE, chosen)
	inspect_line(rows, "Return scrolls  %d     ·     Phoenix feathers  %d" % [
		game.slot.items.get(Items.RETURN, 0), game.slot.items.get(Items.FEATHER, 0)])
	var left: int = maxi(0, game.slot.available_at - game.time())
	option("Back", close_panel)
	button_on(footer, "Manage expedition", open_party.bind(dungeon_gate))
	button_on(footer, "Review departure" if left == 0 else "Resets in %ds" % left, confirm_expedition, left == 0, true)

func review_descent() -> void:
	var raid: Dictionary = game.slot.raid
	if raid.is_empty() or not raid.cleared or raid.floor >= 4:
		return
	open_panel("Floor %d cleared" % (raid.floor + 1), 605, 350)
	var seconds := floori(raid.total + raid.elapsed)
	inspect_line(rows, "%02d:%02d elapsed · %d deployed parties" % [floori(seconds / 60.0), seconds % 60, raid.groups.size()])
	inspect_line(rows, "Enemies grow stronger on the next floor.")
	inspect_line(rows, "Return scrolls  %d · Phoenix feathers  %d" % [game.slot.items.get(Items.RETURN, 0), game.slot.items.get(Items.FEATHER, 0)])
	option("Back", close_panel)
	button_on(footer, "Review status", open_profile.bind(review_descent))
	button_on(footer, "Descend to Floor %d" % (raid.floor + 2), func():
		close_panel()
		game.change_floor(), true, true)

func confirm_expedition() -> void:
	open_panel("Confirm expedition", 760, 487)
	var plan := Expeditions.plan(game.slot)
	var size := 1 + Expeditions.deployed(plan).size()
	inspect_line(rows, "%s  ·  %d deployed" % [game.content.difficulties[game.slot.difficulty], size], UiSkin.GOLD)
	if size > 1:
		info("Larger expeditions face more enemies and stronger bosses. Your deployment size stays fixed for all five floors.")
	for id in plan:
		var group: Dictionary = plan[id]
		var sheet := inset_column(rows)
		sheet.add_child(UiSkin.title(group.name, 17))
		var roster := PackedStringArray(group.members)
		if id == Expeditions.MAIN:
			roster.insert(0, "You")
		inspect_line(sheet, "%s · %d deployed" % ["Player-led" if id == Expeditions.MAIN else "Leader: " + str(group.get("leader", "")), roster.size()])
		inspect_line(sheet, ", ".join(roster))
	option("Back", dungeon_gate)
	button_on(footer, "Depart for dungeon", game.raid_entry, game.time() >= game.slot.available_at, true)

func set_difficulty(index: int) -> void:
	var next: Dictionary = game.slot.duplicate(true)
	next.difficulty = index
	if game.commit(next):
		dungeon_gate()

func pause_menu() -> void:
	open_panel("Paused", 718, 438 if game.world == "Dungeon" else 338)
	var actions := grid()
	tile(actions, "Adventurer’s pack", "pack", "", inventory)
	tile(actions, "Character profile", game.slot["class"], "", open_profile.bind(pause_menu), true, UiSkin.LINE, false, true)
	tile(actions, "Audio & graphics", "sliders", "", audio_settings.bind(pause_menu))
	tile(actions, "Controls", "book", "", controls_help.bind(pause_menu))
	if game.world == "Dungeon":
		tile(actions, "Map", "map", "", show_map.bind(pause_menu))
		tile(actions, "Return scroll", "scroll", "Channel for 5 seconds", request_return, game.slot.items.get("Scroll of Return", 0) > 0)
		tile(actions, "Leave raid", "door", "Counts as defeat", confirm_quit)
		info("Party orders")
		var orders := grid()
		var icons := {"Follow": "boots", "Engage": "sword", "Defend": "shield", "Retreat": "banner"}
		for order in icons:
			var active: bool = game.command == order
			tile(orders, order, icons[order], "Active" if active else "", game.set_command.bind(order), true, UiSkin.LINE, active)
	else:
		tile(actions, "Return to title", "door", "", title)
	option("Resume", close_panel)

func confirm_quit() -> void:
	var consequence := "Leaving counts as defeat. You lose 30% of the currency and materials acquired during this raid."
	var action := func(): game.finish_raid("Defeat")
	if is_instance_valid(panel):
		show_confirmation("Leave this raid?", consequence, "Leave raid", action, "", "door")
	else:
		standalone_confirmation("Leave this raid?", consequence, "Leave raid", action, "door")

func show_save_retry() -> void:
	open_panel("Save could not be written", 550, 230)
	illustrated_line(rows, "chest", "Check available storage", "Gameplay pauses until the save succeeds.")
	button_on(footer, "Retry save", game.try_retry, true, true)

func show_result(raid_materials: Dictionary = {}) -> void:
	var result: Dictionary = game.slot.last_result
	var outcome: String = {"Clear":"Completed", "Defeat":"Defeated", "Extracted":"Extracted"}.get(result.outcome, result.outcome)
	var tone := UiSkin.BAD if result.outcome == "Defeat" else UiSkin.GOLD
	open_panel(outcome + " · Raid summary", 800, 438)
	shell_title.add_theme_color_override("font_color", tone)
	var stats := HBoxContainer.new()
	stats.mouse_filter = Control.MOUSE_FILTER_PASS
	rows.add_child(stats)
	var seconds := floori(result.seconds)
	@warning_ignore("integer_division")
	var duration := "%dm %02ds" % [seconds / 60, seconds % 60]
	for detail in [["map", "Floor reached", str(result.floor)], ["crown", "Bosses", str(result.bosses)],
			["sword", "Enemies", str(result.kills)], ["hourglass", "Duration", duration]]:
		stat_card(stats, detail[0], detail[1], detail[2], tone)
	rows.add_child(UiSkin.title("Raid earnings", 19))
	var loot := HBoxContainer.new()
	loot.mouse_filter = Control.MOUSE_FILTER_PASS
	rows.add_child(loot)
	var retained := inset_column(loot)
	retained.add_child(UiSkin.label("Retained", 14, UiSkin.GOOD))
	retained.add_child(currency_row(result.coins, 16, 19))
	var lost := inset_column(loot)
	lost.get_parent().visible = result.lost_coins > 0 or not result.lost_materials.is_empty()
	lost.add_child(UiSkin.label("Lost", 14, UiSkin.BAD))
	lost.add_child(currency_row(result.lost_coins, 16, 19))
	for item in raid_materials:
		var kept: int = raid_materials[item] - result.lost_materials.get(item, 0)
		if kept > 0:
			value_line(retained, Art.item_icon(item), item, "×%d" % kept, UiSkin.TEXT, 14)
	if not result.lost_materials.is_empty():
		for item in result.lost_materials:
			value_line(lost, Art.item_icon(item), item, "×%d" % result.lost_materials[item], UiSkin.TEXT, 14)
	if not result.rescued.is_empty():
		illustrated_line(rows, "feather", "Rescued", ", ".join(result.rescued), 32)
	if not result.terminated.is_empty():
		illustrated_line(rows, "banner", "Returned to Guild", ", ".join(result.terminated), 32)
	modal_back = close_panel
	button_on(footer, "Back to village", close_panel, true, true)

func stat_card(parent: Container, icon: String, caption: String, value: String, tone: Color) -> void:
	var column := inset_column(parent)
	var meter := UiSkin.image(Art.icon(icon), 26)
	column.add_child(meter)
	var label := UiSkin.title(value, 23, tone)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(label)
	var meta := UiSkin.label(caption, 13, UiSkin.MUTED)
	meta.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(meta)

func inset_column(parent: Container, fill: Color = UiSkin.RECESSED, width: float = 0.0, margin: float = 12.0) -> VBoxContainer:
	var surface := PanelContainer.new()
	surface.custom_minimum_size.x = width
	surface.mouse_filter = Control.MOUSE_FILTER_PASS
	surface.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	surface.add_theme_stylebox_override("panel", UiSkin.inset(fill, UiSkin.LINE, margin))
	parent.add_child(surface)
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_PASS
	surface.add_child(column)
	return column

func illustrated_line(parent: Container, icon: String, heading: String, description: String, extent: float = 40.0) -> void:
	var line := HBoxContainer.new()
	line.mouse_filter = Control.MOUSE_FILTER_PASS
	line.add_theme_constant_override("separation", 12)
	parent.add_child(line)
	line.add_child(UiSkin.image(Art.icon(icon), extent, extent))
	var copy := VBoxContainer.new()
	copy.mouse_filter = Control.MOUSE_FILTER_PASS
	copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	copy.add_theme_constant_override("separation", 3)
	line.add_child(copy)
	if not heading.is_empty():
		copy.add_child(UiSkin.title(heading, 17))
	inspect_line(copy, description, UiSkin.TEXT)

func currency_row(bronze: int, point_size: int = 15, extent: float = 19.0) -> HBoxContainer:
	return UiSkin.currency(bronze, point_size, extent)

func fill_currency(row: HBoxContainer, bronze: int, point_size: int, extent: float) -> void:
	UiSkin.update_currency(row, bronze, point_size, extent)

func show_map(origin: Callable = Callable()) -> void:
	var raid: Dictionary = game.slot.raid
	var discovery: String = game.combat.pending_boss_alert
	open_panel("Boss chamber discovered" if not discovery.is_empty() else "Dungeon · Floor %d" % (raid.floor + 1), 924, 506)
	var top := top_row()
	var elapsed := int(raid.total + raid.elapsed)
	top.add_child(UiSkin.image(Art.icon("hourglass"), 24, 24))
	top.add_child(UiSkin.label("Elapsed %02d:%02d" % [floori(elapsed / 60.0), elapsed % 60], 16, UiSkin.GOLD))
	var floor_map := Control.new()
	floor_map.mouse_filter = Control.MOUSE_FILTER_PASS
	var waypoint := [Vector2i(-1, -1)]
	var press := [Vector2.INF]
	var projection := {"offset": Vector2.ZERO, "step": 1.0}
	floor_map.gui_input.connect(func(event: InputEvent):
		if not event is InputEventMouseButton or event.button_index != MOUSE_BUTTON_LEFT:
			return
		if event.pressed:
			press[0] = event.position
			return
		if event.position.distance_squared_to(press[0]) > 10.0 * 10.0:
			return
		var tile := Vector2i(((event.position - Vector2(projection.offset)) / float(projection.step)).floor())
		if game.revealed.has(tile) and game.maze.open.has(tile):
			waypoint[0] = tile
			floor_map.queue_redraw()
			floor_map.accept_event())
	floor_map.custom_minimum_size = Vector2(330, 290)
	floor_map.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	floor_map.draw.connect(func():
		var bounds := Rect2(Vector2(Maze.tile_at(game.pos)), Vector2.ONE)
		for tile in game.revealed:
			bounds = bounds.expand(Vector2(tile) + Vector2.ONE).expand(Vector2(tile))
		bounds = bounds.grow(3.0)
		var step := minf((floor_map.size.x - 8.0) / bounds.size.x, (floor_map.size.y - 8.0) / bounds.size.y)
		var offset := (floor_map.size - bounds.size * step) / 2 - bounds.position * step
		projection.offset = offset
		projection.step = step
		floor_map.draw_style_box(UiSkin.inset(UiSkin.RECESSED), Rect2(Vector2.ZERO, floor_map.size))
		for tile in game.revealed:
			var shade: Color = UiSkin.HEALTH.darkened(0.36) if game.maze.arena.has_point(tile) else Color("#776a54")
			floor_map.draw_rect(Rect2(offset + Vector2(tile) * step, Vector2.ONE * step), shade)
		if waypoint[0].x >= 0:
			map_marker(floor_map, offset + (Vector2(waypoint[0]) + Vector2.ONE / 2) * step, "+", UiSkin.GOLD)
		if game.revealed.has(game.maze.boss):
			map_marker(floor_map, offset + (Vector2(game.maze.boss) + Vector2.ONE / 2) * step, "!", UiSkin.BAD)
		map_marker(floor_map, offset + (Vector2(Maze.tile_at(game.pos)) + Vector2.ONE / 2) * step, "A", Expeditions.COLORS[0])
		var index := 1
		for group in game.combat.groups.values():
			if game.combat.party.has(group.leader):
				var point: Vector2 = game.combat.party[group.leader].pos
				var at := (Vector2(Maze.tile_at(point)) + Vector2.ONE / 2) * step
				map_marker(floor_map, offset + at, String.chr(65 + index), Expeditions.COLORS[index])
			index += 1)
	rows.add_child(floor_map)
	var pane := inspector("Expedition parties", "guild_party", false, 0.44, 32)
	if not discovery.is_empty():
		inspect_line(pane, "%s found the boss chamber and is holding outside." % discovery, UiSkin.BAD)
	var main: Array = raid.groups[Expeditions.MAIN].members
	inspect_line(pane, "A  ·  %s  ·  %d/%d active" % [Expeditions.party_name(game.slot, Expeditions.MAIN),
		1 + living_members(main), main.size() + 1], Expeditions.COLORS[0])
	var index := 1
	var party_names: Array = ["All parties"]
	var party_ids: Array = [""]
	for id in game.combat.groups:
		var group: Dictionary = game.combat.groups[id]
		var line := HBoxContainer.new()
		pane.add_child(line)
		var name_label := UiSkin.label("%s  ·  %s" % [String.chr(65 + index), group.name], 14, Expeditions.COLORS[index])
		name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(name_label)
		line.add_child(UiSkin.label("%s  ·  %d/%d" % [group.status, living_members(group.members), group.members.size()], 14))
		var total_hp := 0.0
		for member in group.members:
			total_hp += game.combat.contract(game.slot, member).get("hp", 0.0)
		pane.add_child(progress_meter(roundi(total_hp), int(Rules.max_hp(game.slot) * group.members.size())))
		party_names.append("%s · %s" % [String.chr(65 + index), group.name])
		party_ids.append(id)
		index += 1
	if not game.combat.groups.is_empty():
		var selected := [0]
		var orders := HBoxContainer.new()
		pane.add_child(orders)
		dropdown(orders, party_names, party_names.front(), func(value): selected[0] = party_names.find(value), 142)
		button_on(orders, "Orders", func():
			var destination := Maze.center_at(waypoint[0]) if waypoint[0].x >= 0 else Vector2.INF
			group_orders(party_ids[selected[0]], origin, destination))
		inspect_line(pane, "Tap an explored tile to set a waypoint for Rally or Engage.")
		button_on(footer, "Rally all parties", issue_group_order.bind("", "Rally"), true, true)
	if not discovery.is_empty():
		modal_back = continue_exploring
		button_on(footer, "Continue exploring", continue_exploring)
	else:
		option("Back", origin if origin.is_valid() else close_panel)

func map_marker(map: Control, at: Vector2, value: String, color: Color) -> void:
	map.draw_circle(at, 10.0, UiSkin.RECESSED)
	map.draw_circle(at, 8.5, color)
	map.draw_string(UiSkin.THEME.default_font, at + Vector2(-8, 4), value, HORIZONTAL_ALIGNMENT_CENTER, 16, 12, UiSkin.RECESSED)

func living_members(ids: Array) -> int:
	return ids.filter(func(id): return Expeditions.available(game.slot, id)).size()

func group_orders(id: String, origin: Callable, waypoint: Vector2) -> void:
	open_panel("Independent party orders", 674, 420)
	var deck := grid()
	var icons := ["map", "banner", "shield", "boots", "door", "sword"]
	for index in Expeditions.COMMANDS.size():
		var order: String = Expeditions.COMMANDS[index]
		tile(deck, order, icons[index], "To waypoint" if waypoint.is_finite() and order in ["Rally", "Engage"] else "", issue_group_order.bind(id, order, waypoint))
	option("Back", show_map.bind(origin))

func issue_group_order(id: String, order: String, waypoint: Vector2 = Vector2.INF) -> void:
	game.combat.command_groups(id, order, waypoint)
	continue_exploring()
	game.notify_user("Party order issued: " + order)

func continue_exploring() -> void:
	game.combat.pending_boss_alert = ""
	close_panel()

func inventory() -> void:
	open_panel("Adventurer’s pack", 930, 500)
	var headers := top_row()
	for tab in ["Equipment", "Inventory"]:
		button_on(headers, tab, choose_bag_tab.bind(tab), true, bag_tab == tab)
	var filters := top_row()
	var categories: Array = ["All slots"] + MarketRules.GEAR_SLOTS if bag_tab == "Equipment" else ["All items", "Consumables", "Materials"]
	var orders: Array = ["Name", "Rarity", "Tier"] if bag_tab == "Equipment" else ["Name", "Quantity"]
	filters.add_child(UiSkin.label("Filter", 13, UiSkin.MUTED))
	dropdown(filters, categories, bag_filter, change_bag_filter, 146)
	filters.add_child(UiSkin.label("Sort", 13, UiSkin.MUTED))
	dropdown(filters, orders, bag_order, change_bag_order, 112)
	if bag_tab == "Equipment":
		equipment_grid()
	else:
		button_on(filters, "Manage hotbar", choose_hotbar_slot.bind(""))
		items_grid()
	option("Back", pause_menu)

func dropdown(parent: Container, labels: Array, selected: String, on_change: Callable, width: int) -> void:
	var control := OptionButton.new()
	control.custom_minimum_size = Vector2(width, UiSkin.TOUCH_HEIGHT)
	control.fit_to_longest_item = false
	control.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	UiSkin.button_styles(control)
	for value in labels:
		control.add_item(value)
	var index := labels.find(selected)
	control.select(maxi(0, index))
	control.item_selected.connect(func(picked: int): on_change.call(labels[picked]))
	parent.add_child(control)

func choose_bag_tab(tab: String) -> void:
	if tab == "Attributes":
		open_profile(inventory, "Attributes")
		return
	if tab == bag_tab:
		return
	bag_tab = tab
	bag_filter = ""
	bag_order = "Name"
	selection = ""
	inventory()
	scroll.set_deferred("scroll_vertical", 0)

func change_bag_filter(filter: String) -> void:
	bag_filter = filter
	selection = ""
	inventory()
	scroll.set_deferred("scroll_vertical", 0)

func change_bag_order(order: String) -> void:
	bag_order = order
	inventory()
	scroll.set_deferred("scroll_vertical", 0)

func select_bag_item(id: String) -> void:
	selection = id
	inventory()

func inspector(title_value: String, icon_id: String = "", portrait: bool = false, width_fraction: float = 0.40,
		art_size: int = 58, fixed_actions: bool = false, accent: Color = UiSkin.GOLD) -> VBoxContainer:
	detail_pane = PanelContainer.new()
	detail_pane.mouse_filter = Control.MOUSE_FILTER_STOP
	detail_fraction = width_fraction
	detail_pane.custom_minimum_size.x = clampf((panel.size.x - 54) * width_fraction, 232, 445)
	detail_pane.add_theme_stylebox_override("panel", UiSkin.inset(UiSkin.RECESSED, accent.darkened(0.47)))
	body.add_child(detail_pane)
	var interior := VBoxContainer.new()
	interior.mouse_filter = Control.MOUSE_FILTER_PASS
	detail_pane.add_child(interior)
	var detail_scroll := scroll_list(interior)
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_PASS
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_scroll.add_child(column)
	var heading := HBoxContainer.new()
	heading.mouse_filter = Control.MOUSE_FILTER_PASS
	column.add_child(heading)
	if not icon_id.is_empty():
		var emblem := PanelContainer.new()
		emblem.mouse_filter = Control.MOUSE_FILTER_IGNORE
		emblem.add_theme_stylebox_override("panel", UiSkin.inset(UiSkin.RAISED, accent.darkened(0.22), 3))
		emblem.add_child(UiSkin.image(Art.portrait(icon_id) if portrait else Art.icon(icon_id), art_size, art_size))
		heading.add_child(emblem)
	var title_label := UiSkin.title(title_value, 19, accent)
	title_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_child(title_label)
	column.add_child(HSeparator.new())
	if fixed_actions:
		detail_action_row = VBoxContainer.new()
		detail_action_row.mouse_filter = Control.MOUSE_FILTER_PASS
		detail_action_row.add_theme_constant_override("separation", 6)
		interior.add_child(detail_action_row)
	return column

func inspect_line(column: Container, value: String, tone: Color = UiSkin.MUTED) -> void:
	var label := UiSkin.label(value, 14, tone)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(label)

func equipment_grid() -> void:
	var gear_list := owned_gear()
	gear_list = gear_list.filter(func(piece): return bag_filter in ["", "All slots"] or bag_filter == piece.slot)
	gear_list.sort_custom(func(a, b):
		if bag_order == "Rarity" and a.rarity != b.rarity:
			return a.rarity > b.rarity
		if bag_order == "Tier" and a.tier != b.tier:
			return a.tier > b.tier
		if a.slot != b.slot:
			return String(a.slot).naturalnocasecmp_to(b.slot) < 0
		if a.upgrade != b.upgrade:
			return a.upgrade > b.upgrade
		return String(a.id).naturalnocasecmp_to(b.id) < 0)
	var equipped_total: int = game.slot.equipped.size()
	info("%d / 8 equipped  ·  %d gear in pack" % [equipped_total, game.slot.gear.size()])
	if gear_list.is_empty():
		info("No gear matches this slot.")
		inspect_line(inspector("Equipment", "armor"), "Select a gear slot to view your pieces.")
		return
	var selected := pick(gear_list, selection)
	var deck := grid()
	for piece in gear_list:
		var equipped := equipped_item(piece)
		var caption := "Equipped · T%d" % piece.tier if equipped else rarity_name(piece) + " · T%d" % piece.tier
		tile(deck, gear_display_name(piece), Art.gear_art(piece), caption, select_bag_item.bind(piece.id),
			true, UiSkin.RARITY[piece.rarity], piece.id == selected.id)
	describe_gear(selected, "inventory")

func items_grid() -> void:
	var ids: Array = game.slot.items.keys()
	ids = ids.filter(func(id):
		return game.slot.items[id] > 0 and (bag_filter in ["", "All items"] or (game.content.items.has(id) == (bag_filter == "Consumables"))))
	ids.sort_custom(func(a, b):
		if bag_order == "Quantity" and game.slot.items[a] != game.slot.items[b]:
			return game.slot.items[a] > game.slot.items[b]
		return String(a).naturalnocasecmp_to(b) < 0)
	if ids.is_empty():
		option("Back", leave_quests)
		info("This category is empty.")
		inspect_line(inspector("Inventory", "pack"), "Select a category to view your items.")
		return
	var selected: String = selection if ids.has(selection) else ids[0]
	var deck := grid()
	for id in ids:
		var tone: Color = UiSkin.RARITY[Items.DEFINITIONS[id].rarity] if Items.DEFINITIONS.has(id) else UiSkin.LINE
		tile(deck, id, Art.item_icon(id), "×%d" % game.slot.items[id], select_bag_item.bind(id), true, tone, selected == id)
	var accent: Color = UiSkin.RARITY[Items.DEFINITIONS[selected].rarity] if Items.DEFINITIONS.has(selected) else UiSkin.GOLD
	var side := inspector(selected, Art.item_icon(selected), false, 0.40, 58, true, accent)
	if Items.DEFINITIONS.has(selected):
		inspect_line(side, game.content.rarities[Items.DEFINITIONS[selected].rarity], accent)
	value_line(side, "pack", "Carried", "×%d" % game.slot.items[selected])
	var assigned := Rules.hotbar(game.slot).find(selected)
	if assigned >= 0:
		value_line(side, "sliders", "Hotbar", "Slot %d" % (assigned + 1), UiSkin.GOOD)
	inspect_line(side, item_description(selected))
	if Rules.QUICK_ITEMS.has(selected):
		if game.world == "Dungeon":
			var problem: String = game.combat.quick_item_problem(selected)
			button_on(detail_action_row, "Use", use_raid_item.bind(selected, true), problem.is_empty(), true)
			if not problem.is_empty():
				inspect_line(side, problem)
		button_on(detail_action_row, "Assign to hotbar", choose_hotbar_slot.bind(selected))
	if game.world == "Interior" and game.building == MarketRules.item_merchant(selected) and game.pos.distance_to(game.NPC) < 65:
		button_on(detail_action_row, "Sell loot", begin_sell.bind(inventory))

func choose_hotbar_slot(item: String) -> void:
	open_panel("Assign " + item if not item.is_empty() else "Clear a hotbar slot", 640, 410)
	if item.is_empty():
		info("Tap an occupied slot to clear it.")
	else:
		info("Tap a slot to place this item. An already assigned item swaps slots.")
	var deck := grid()
	for index in Rules.HOTBAR_SIZE:
		var assigned: String = Rules.hotbar(game.slot)[index]
		tile(deck, "Slot %d" % (index + 1), "pack" if assigned.is_empty() else Art.item_icon(assigned),
			"Empty" if assigned.is_empty() else assigned, assign_quick_slot.bind(index, item), not item.is_empty() or not assigned.is_empty())
	option("Back", inventory)

func assign_quick_slot(index: int, item: String) -> void:
	var next: Dictionary = game.slot.duplicate(true)
	if Rules.assign_hotbar(next, index, item) and game.commit(next):
		inventory()

func item_description(id: String) -> String:
	return Items.description(id)

func open_profile(origin: Callable, tab: String = "Profile") -> void:
	profile_back = origin
	pending.clear()
	profile_tab = tab
	character_profile()

func switch_profile_tab(tab: String) -> void:
	if tab != profile_tab:
		profile_tab = tab
		character_profile()

func character_profile() -> void:
	open_panel("Character profile", 902, 510)
	var bar := top_row()
	for tab in ["Profile", "Attributes"]:
		button_on(bar, tab, switch_profile_tab.bind(tab), true, tab == profile_tab)
	pending_summary = UiSkin.title("", 16)
	pending_summary.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pending_summary.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	pending_summary.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bar.add_child(pending_summary)
	pending_summary.text = "%d points available" % remaining_points()
	option("Back", leave_profile)
	if profile_tab == "Attributes":
		build_allocation()
	else:
		pending_labels.clear()
		pending_add.clear()
		pending_remove.clear()
		apply_points = null
		build_profile()

func build_profile() -> void:
	var snapshot: Dictionary = game.slot
	var job: String = snapshot["class"]
	var overview := HBoxContainer.new()
	overview.mouse_filter = Control.MOUSE_FILTER_PASS
	overview.add_theme_constant_override("separation", 15)
	rows.add_child(overview)
	var identity := inset_column(overview, UiSkin.RECESSED, clampf(panel.size.x * 0.29, 212, 260))
	identity.get_parent().size_flags_horizontal = Control.SIZE_FILL
	identity.add_theme_constant_override("separation", 4)
	var preview := Control.new()
	preview.custom_minimum_size = Vector2(120, 78)
	preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	identity.add_child(preview)
	preview.draw.connect(func():
		var feet := Vector2(preview.size.x * 0.5, 66)
		game.view.update_equipment_index(snapshot)
		game.view.actor_sprite(feet, job, Vector2.DOWN, 0, 1.85, Color.WHITE, preview)
		game.view.draw_wearables(feet, Vector2.DOWN, 0, snapshot.equipped, job, 1.85, preview))
	var name_label := UiSkin.title(snapshot.get("name", "Adventurer"), 21)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	identity.add_child(name_label)
	var level_label := UiSkin.label("Level %d · %s" % [snapshot.level, job], 14, UiSkin.MUTED)
	level_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	identity.add_child(level_label)
	var stamina := Rules.max_stamina(snapshot)
	var current_stamina: float = game.combat.stamina if game.world == "Dungeon" else stamina
	character_meter(identity, "heart", "HP", snapshot.hp, Rules.max_hp(snapshot), UiSkin.HEALTH)
	character_meter(identity, "stamina", "Stamina", current_stamina, stamina, UiSkin.STAMINA)
	if game.world == "Dungeon":
		var active: PackedStringArray = game.combat.status_text(game.combat.player)
		if not active.is_empty():
			inspect_line(identity, " · ".join(active), UiSkin.GOLD)
	identity.add_child(UiSkin.label("%d / %d EXP" % [snapshot.xp, Rules.xp_target(snapshot.level)], 14, UiSkin.GOLD))
	identity.add_child(progress_meter(snapshot.xp, Rules.xp_target(snapshot.level)))
	for categories in [["Helmet", "Armor", "Gloves", "Boots"], ["Weapon", "Shield", "Ring", "Necklace"]]:
		var deck := ChoiceGrid.new()
		deck.column_limit = 2
		deck.stretch_cards = true
		deck.cell_size = Vector2(90, 97)
		deck.icon_height = 35
		deck.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		overview.add_child(deck)
		if categories[0] == "Helmet":
			overview.move_child(deck, 0)
		for category in categories:
			var gear := equipped_in(category)
			var empty := gear.is_empty()
			var icon: String = Art.gear_art({"slot": category, "class": job} if empty else gear)
			var caption: String = "Empty" if empty else "%s · T%d" % [rarity_name(gear), gear.tier]
			if not empty and gear.upgrade:
				caption += " +%d" % gear.upgrade
			var card := tile(deck, category, icon, caption, browse_profile_slot.bind(category, ""), true,
				UiSkin.LINE if empty else UiSkin.RARITY[gear.rarity], not empty)
			if empty:
				card.modulate = Color("#b2b2b2")
	var combat_stats := top_row()
	value_line(combat_stats, "sword", "Attack", str(roundi(game.combat.base_attack(snapshot, job, true))))
	value_line(combat_stats, "shield", "Defense", str(roundi(game.combat.defense_rating(snapshot))))

func character_meter(parent: Container, icon: String, label: String, value: float, maximum: float, tone: Color) -> void:
	value_line(parent, icon, label, "%d / %d" % [ceili(value), ceili(maximum)], UiSkin.TEXT, 13)
	parent.add_child(progress_meter(ceili(value), ceili(maximum), tone))

func value_line(parent: Container, icon: String, label: String, value: String, tone: Color = UiSkin.TEXT, font_size: int = 15) -> void:
	var line := HBoxContainer.new()
	line.mouse_filter = Control.MOUSE_FILTER_PASS
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_theme_constant_override("separation", 5)
	parent.add_child(line)
	line.add_child(UiSkin.image(Art.icon(icon), 18, 18))
	line.add_child(UiSkin.label(label, font_size, UiSkin.MUTED))
	var amount := UiSkin.label(value, font_size, tone)
	amount.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	line.add_child(amount)

func leave_profile() -> void:
	if not pending.is_empty():
		show_confirmation("Discard pending points?", "Your saved attributes stay as they are.",
			"Discard points", discard_profile, "", "sliders")
	else:
		discard_profile()

func discard_profile() -> void:
	pending.clear()
	if profile_back.is_valid():
		profile_back.call()
	else:
		close_panel()

func equipped_in(category: String) -> Dictionary:
	for gear in game.slot.gear:
		if gear.slot == category and equipped_item(gear):
			return gear
	return {}

func browse_profile_slot(category: String, id: String) -> void:
	profile_slot = category
	open_panel(category + " equipment", 810, 459)
	var current := equipped_in(category)
	info("Equipped: " + ("Empty" if current.is_empty() else MarketRules.gear_name(current, game.content)))
	if game.world == "Dungeon":
		info("Equipment can be changed in the village.")
	var gear_list: Array = owned_gear() + game.slot.overflow
	gear_list = gear_list.filter(func(gear): return gear.slot == category)
	if gear_list.is_empty():
		info("You do not own any items for this slot.")
	else:
		var selected := pick(gear_list, current.get("id", "") if id.is_empty() else id)
		var deck := grid()
		for piece in gear_list:
			var caption := "Equipped · T%d" % piece.tier if equipped_item(piece) else "Tier %d · Lv %d" % [piece.tier, piece.required]
			if game.slot.overflow.has(piece):
				caption = "At home · T%d" % piece.tier
			tile(deck, gear_display_name(piece), Art.gear_art(piece), caption,
				browse_profile_slot.bind(category, piece.id), true, UiSkin.RARITY[piece.rarity], piece.id == selected.id)
		describe_gear(selected, "profile")
	option("Back", character_profile)

func build_allocation() -> void:
	var editable: bool = game.slot.raid.is_empty()
	pending_labels.clear()
	pending_add.clear()
	pending_remove.clear()
	if not editable:
		info("Attribute changes are available in the village.")
	var columns := HBoxContainer.new()
	columns.mouse_filter = Control.MOUSE_FILTER_PASS
	rows.add_child(columns)
	var columns_content := [inset_column(columns), inset_column(columns)]
	var glyphs := ["sword", "heart", "boots", "book", "stamina", "spark"]
	for index in Rules.ATTRIBUTES.size():
		var stat: String = Rules.ATTRIBUTES[index]
		var line := HBoxContainer.new()
		line.mouse_filter = Control.MOUSE_FILTER_PASS
		line.add_theme_constant_override("separation", 6)
		line.custom_minimum_size.y = 49
		columns_content[index % 2].add_child(line)
		line.add_child(UiSkin.image(Art.icon(glyphs[index]), 24, 25))
		var name_label := UiSkin.label(ATTRIBUTES[stat], 15)
		name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(name_label)
		var value := UiSkin.label("", 16)
		value.custom_minimum_size.x = 65
		value.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		line.add_child(value)
		pending_labels[stat] = value
		if editable:
			var minus := button_on(line, "−", change_pending.bind(stat, -1))
			var plus := button_on(line, "+", change_pending.bind(stat, 1))
			minus.accessibility_name = "Undo pending " + ATTRIBUTES[stat]
			plus.accessibility_name = "Add " + ATTRIBUTES[stat]
			minus.custom_minimum_size = Vector2(48, 48)
			plus.custom_minimum_size = Vector2(48, 48)
			pending_remove[stat] = minus
			pending_add[stat] = plus
	var preview := inset_column(rows)
	preview.add_child(UiSkin.title("Stat preview", 18))
	pending_preview = UiSkin.label("", 14)
	pending_preview.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	preview.add_child(pending_preview)
	apply_points = null
	if editable:
		var reset_allowed: bool = game.world == "Interior" and game.building == 4
		var reset := button_on(footer, "Reset at Guild" if not reset_allowed else "Reset", reset_attributes.bind(true), reset_allowed)
		reset.tooltip_text = "Reset attributes at the Guild Hall"
		apply_points = button_on(footer, "Apply points", commit_allocation.bind(panel), false, true)
	refresh_allocation()

func remaining_points() -> int:
	var remaining: int = game.slot.points
	for amount in pending.values():
		remaining -= amount
	return remaining

func change_pending(stat: String, amount: int) -> void:
	if not game.slot.raid.is_empty() or not Rules.ATTRIBUTES.has(stat):
		return
	if amount == 1 and remaining_points() > 0:
		Rules.add(pending, stat, 1)
	elif amount == -1 and pending.get(stat, 0) > 0:
		Rules.add(pending, stat, -1)
	refresh_allocation()

func refresh_allocation() -> void:
	var remaining := remaining_points()
	pending_summary.text = "%d points available" % remaining
	for stat in Rules.ATTRIBUTES:
		var total: int = 10 + Rules.attribute(game.slot, stat)
		var added: int = pending.get(stat, 0)
		pending_labels[stat].text = str(total) if added == 0 else "%d → %d (+%d)" % [total, total + added, added]
		if pending_add.has(stat):
			pending_add[stat].disabled = remaining <= 0
			pending_remove[stat].disabled = added <= 0
	pending_preview.text = "Max HP %d  ·  Max stamina %d  ·  Attack %d  ·  Defense %d" % [
		Rules.max_hp(game.slot), Rules.max_stamina(game.slot),
		game.combat.base_attack(game.slot, game.slot["class"], true), game.combat.defense_rating(game.slot)]
	if not pending.is_empty():
		var preview: Dictionary = game.slot.duplicate()
		preview.attributes = game.slot.attributes.duplicate()
		for stat in pending:
			Rules.add(preview.attributes, stat, pending[stat])
		pending_preview.text += "\nAfter applying  ·  Max HP %d  ·  Max stamina %d  ·  Attack %d  ·  Defense %d" % [
			Rules.max_hp(preview), Rules.max_stamina(preview),
			game.combat.base_attack(preview, preview["class"], true), game.combat.defense_rating(preview)]
	if is_instance_valid(apply_points):
		apply_points.disabled = pending.is_empty() or remaining < 0

func commit_allocation(origin: PanelContainer) -> void:
	if panel != origin or not game.slot.raid.is_empty() or pending.is_empty() or remaining_points() < 0:
		return
	var next: Dictionary = game.slot.duplicate(true)
	for stat in pending:
		for _point in pending[stat]:
			if not Rules.allocate(next, stat):
				return
	if game.commit(next):
		pending.clear()
		character_profile()
		message_in_panel("Attribute points applied.")

func owned_gear() -> Array:
	return game.slot.gear.duplicate()

func equipped_item(gear: Dictionary) -> bool:
	return game.slot.equipped.get(gear.slot) == gear.id

func gear_short_name(gear: Dictionary) -> String:
	return gear.slot + (" +%d" % gear.upgrade if gear.upgrade > 0 else "")

func rarity_name(gear: Dictionary) -> String:
	return game.content.rarities[gear.rarity]

func pick(gear_list: Array, id: String) -> Dictionary:
	for gear in gear_list:
		if gear.id == id:
			return gear
	return gear_list[0]

func gear_display_name(gear: Dictionary) -> String:
	var saved: String = gear.get("name", "")
	var display: String = gear.slot
	if display == "Weapon":
		display = String({"sword":"Sword", "bow":"Bow", "dagger":"Dagger", "staff":"Staff"}.get(Art.gear_icon(gear), "Weapon"))
	if saved.is_empty():
		saved = gear["class"] + " " + display
	return saved + (" +%d" % gear.upgrade if gear.upgrade > 0 else "")

func describe_gear(gear: Dictionary, context: String) -> VBoxContainer:
	var side := inspector(gear_display_name(gear), Art.gear_art(gear), false,
		0.44 if context == "Upgrade" else 0.40, 60, true, UiSkin.RARITY[gear.rarity])
	gear_details(side, gear, context, detail_action_row)
	return side

func gear_details(side: VBoxContainer, gear: Dictionary, context: String, actions: VBoxContainer = null) -> void:
	var shade: Color = UiSkin.RARITY[gear.rarity]
	inspect_line(side, "%s  ·  Tier %d  ·  +%d upgrade" % [rarity_name(gear), gear.tier, gear.upgrade], shade)
	var compatible: bool = gear["class"] == game.slot["class"] and gear.required <= game.slot.level
	inspect_line(side, "%s required  ·  Level %d" % [gear["class"], gear.required], UiSkin.MUTED if compatible else UiSkin.BAD)
	var attack := MarketRules.attack_bonus(gear)
	var defense := MarketRules.defense_bonus(gear)
	value_line(side, "sword", "Attack bonus", "+%d" % attack)
	value_line(side, "shield", "Defense bonus", "+%d" % defense)
	inspect_line(side, "Raw attack %d  ·  Raw defense %d" % [MarketRules.raw_stat(gear, true), MarketRules.raw_stat(gear, false)])
	if gear.bonus > 0:
		inspect_line(side, "Legacy bonus  +%d" % gear.bonus)
	for stat in gear.get("modifiers", {}):
		inspect_line(side, "%s  +%d" % [ATTRIBUTES[stat], gear.modifiers[stat]])
	if gear.enchant > 0:
		inspect_line(side, "Enchantment  +%d" % gear.enchant, UiSkin.GOLD)
	var previous := equipped_in(gear.slot)
	if equipped_item(gear):
		value_line(side, "spark", "Status", "Equipped", UiSkin.GOOD)
	elif not previous.is_empty():
		side.add_child(HSeparator.new())
		inspect_line(side, "Compared with equipped gear", UiSkin.TEXT)
		comparison_line(side, "sword", "Attack", attack - MarketRules.attack_bonus(previous))
		comparison_line(side, "shield", "Defense", defense - MarketRules.defense_bonus(previous))
		for attribute in Rules.ATTRIBUTES:
			var current: int = previous.get("modifiers", {}).get(attribute, 0)
			var selected: int = gear.get("modifiers", {}).get(attribute, 0)
			if current or selected:
				inspect_line(side, "%s  %d → %d (%+d)" % [ATTRIBUTES[attribute], current, selected, selected - current])
	else:
		inspect_line(side, "Equipment slot empty")
	match context:
		"Upgrade":
			describe_upgrade(side, gear, actions)
		"inventory", "profile":
			if game.slot.overflow.has(gear):
				inspect_line(actions, "Collect this gear from the Home reward chest.")
			elif game.world == "Dungeon":
				inspect_line(actions, "Change equipment in the village.")
			else:
				button_on(actions, "Unequip" if equipped_item(gear) else "Equip",
					gear_operation.bind(gear.id, "Unequip" if equipped_item(gear) else "Equip", context == "profile"),
					(compatible and not MarketRules.companion_equipped(game.slot, gear.id)) or equipped_item(gear), not equipped_item(gear))
				button_on(side, "Unprotect from sale" if gear.get("favorite", false) else "Protect from sale",
					gear_operation.bind(gear.id, "Protect", context == "profile"))
				if not compatible and not equipped_item(gear):
					inspect_line(actions, "Meet the class and level requirements to equip.", UiSkin.BAD)
		"Dismantle":
			button_on(actions, "Dismantle", confirm_dismantle.bind(gear.id), not equipped_item(gear))
			if equipped_item(gear):
				inspect_line(actions, "Unequip this item before dismantling.")
		"Enchant":
			var bones := MarketRules.enchant_bones(gear)
			inspect_line(actions, "Ancient Bone  %d / %d" % [game.slot.items.get("Ancient Bone", 0), bones])
			coin_line(actions, "Fee", Economy.ENCHANT)
			var problem := ""
			if gear.enchant > 0:
				problem = "Already enchanted"
			elif gear["class"] != game.slot["class"]:
				problem = "Requires " + gear["class"]
			elif game.slot.bronze < Economy.ENCHANT or game.slot.items.get("Ancient Bone", 0) < bones:
				problem = "Needs bronze and an Ancient Bone"
			button_on(actions, "Enchant" if problem.is_empty() else problem, gear_operation.bind(gear.id, "Enchant"), problem.is_empty())

func comparison_line(parent: Container, icon: String, label: String, delta: int) -> void:
	var tone := UiSkin.GOOD if delta > 0 else (UiSkin.BAD if delta < 0 else UiSkin.MUTED)
	value_line(parent, icon, label, "%+d" % delta, tone)

func describe_upgrade(side: VBoxContainer, gear: Dictionary, actions: VBoxContainer) -> void:
	var quote := MarketRules.upgrade_quote(gear)
	if quote.is_empty():
		inspect_line(actions, "Maximum enhancement +10", UiSkin.GOLD)
		return
	side.add_child(UiSkin.title("+%d › +%d" % [quote.from, quote.from + 1], 19))
	var next_gear := gear.duplicate()
	next_gear.upgrade += 1
	comparison_line(side, "sword", "Attack on success", MarketRules.attack_bonus(next_gear) - MarketRules.attack_bonus(gear))
	comparison_line(side, "shield", "Defense on success", MarketRules.defense_bonus(next_gear) - MarketRules.defense_bonus(gear))
	coin_line(side, "Cost", quote.bronze)
	value_line(side, Art.item_icon(quote.material), quote.material, "%d needed · %d owned" % [quote.quantity, game.slot.items.get(quote.material, 0)], UiSkin.TEXT, 13)
	inspect_line(side, "%d%% success" % quote.chance, UiSkin.GOLD)
	side.add_child(progress_meter(quote.chance, 100))
	inspect_line(side, "On failure, spend only the quoted resources. The item keeps its level.")
	var problem := MarketRules.upgrade_problem(game.slot, quote)
	if not problem.is_empty():
		inspect_line(actions, problem, UiSkin.BAD)
		if quote.bronze > game.slot.bronze:
			coin_line(actions, "Missing", quote.bronze - game.slot.bronze)
	button_on(actions, "Attempt upgrade", confirm_upgrade.bind(gear.id, quote, panel), problem.is_empty(), true)

func confirm_upgrade(id: String, quote: Dictionary, origin: PanelContainer) -> void:
	var description := "%d × %s · %d%% success. A failed attempt spends the resources." % [quote.quantity, quote.material, quote.chance]
	show_confirmation("Upgrade equipment?", description, "Confirm upgrade",
		attempt_upgrade.bind(id, quote, origin), "", "hammer", quote.bronze)

func attempt_upgrade(id: String, shown: Dictionary, origin: PanelContainer) -> void:
	if origin != panel or game.world != "Interior" or game.building != 2 or gear_context != "Upgrade" or not game.slot.raid.is_empty():
		return
	var next: Dictionary = game.slot.duplicate(true)
	for gear in next.gear:
		if gear.id != id:
			continue
		var quote := MarketRules.upgrade_quote(gear)
		if quote != shown:
			gear_browser()
			message_in_panel("The quote changed. Review the new requirements.")
			return
		var problem := MarketRules.upgrade_problem(next, quote)
		if not problem.is_empty():
			gear_browser()
			message_in_panel(problem)
			return
		var outcome := MarketRules.upgrade(next, gear, game.rng.randi_range(0, 99))
		if gear.upgrade == 10:
			Rules.achievement(next, "Masterwork +10")
		if game.commit(next):
			gear_browser()
			message_in_panel(outcome)
		else:
			message_in_panel(game.message)
		return

func use_raid_item(item: String, from_inventory: bool = false) -> void:
	if game.world != "Dungeon" or not Rules.QUICK_ITEMS.has(item):
		return
	var problem: String = game.combat.quick_item_problem(item)
	if not problem.is_empty():
		if from_inventory:
			message_in_panel(problem)
		else:
			game.notify_user(problem)
		return
	if item == "Scroll of Return":
		request_return()
	elif game.combat.use_quick_item(item):
		if from_inventory:
			if item == "Phoenix Feather":
				close_panel()
			else:
				inventory()
	elif from_inventory:
		message_in_panel(game.message)

func request_return() -> void:
	if game.world != "Dungeon" or game.save_blocked:
		return
	var problem: String = game.combat.quick_item_problem(Items.RETURN)
	var owned: int = game.slot.items.get(Items.RETURN, 0)
	var description := "Extract your party after 5 seconds. Movement or damage interrupts the channel.\n\nReturn scrolls carried: %d" % owned
	if is_instance_valid(panel):
		show_confirmation("Use Return Scroll?", description, "Start return", start_confirmed_return, problem, "scroll")
	else:
		standalone_confirmation("Use Return Scroll?", description, "Start return", start_confirmed_return, "scroll", problem)

func start_confirmed_return() -> void:
	if game.world != "Dungeon" or not game.combat.quick_item_problem("Scroll of Return").is_empty():
		return
	close_panel()
	game.combat.start_return()

func guild_landing() -> void:
	open_panel("Adventurers’ Guild", 10000, 10000)
	modal_back = close_panel
	scroll.hide()
	footer.hide()
	var header := HBoxContainer.new()
	stack.add_child(header)
	stack.move_child(header, 0)
	shell_title.reparent(header)
	shell_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var close := button_on(header, "×", close_panel)
	close.tooltip_text = "Close guild"
	close.custom_minimum_size.x = UiSkin.TOUCH_HEIGHT

	var npc := VBoxContainer.new()
	npc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	npc.size_flags_stretch_ratio = 0.27
	body.add_child(npc)
	var details: Array = Art.NPC[4]
	npc.add_child(UiSkin.label(details[0], 23, UiSkin.GOLD))
	npc.add_child(UiSkin.label("Guild Master", 16, UiSkin.MUTED))
	var intro := HBoxContainer.new()
	intro.add_theme_constant_override("separation", 8)
	npc.add_child(intro)
	var sprite := TextureRect.new()
	sprite.texture = Art.portrait(Art.NPC_KEYS[4])
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	sprite.custom_minimum_size.y = 156
	sprite.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sprite.size_flags_stretch_ratio = 0.48
	intro.add_child(sprite)
	var dialogue := UiSkin.label("“" + details[2] + "”", 16)
	dialogue.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dialogue.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	dialogue.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dialogue.size_flags_stretch_ratio = 0.52
	intro.add_child(dialogue)
	body.add_child(VSeparator.new())

	var deck := GridContainer.new()
	deck.columns = 5
	deck.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	deck.size_flags_stretch_ratio = 0.73
	deck.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	deck.add_theme_constant_override("h_separation", 6)
	deck.add_theme_constant_override("v_separation", 6)
	body.add_child(deck)
	guild_tile(deck, "Adventurers", "banner", contracts)
	guild_tile(deck, "Quests", "book", enter_guild_tab.bind("Available"))
	guild_tile(deck, "Manage Expedition", "guild_party", open_party.bind(service))
	guild_tile(deck, "Achievements", "crown", enter_guild_tab.bind("Achievements"))
	guild_tile(deck, "Sell Loot", "coin", enter_guild_tab.bind("Sell Loot"))
	guild_tile(deck, "Change Class", "sword", guild_classes)
	guild_tile(deck, "Reset Attributes", "sliders", reset_attributes)
	var resize_tiles := func():
		var side := clampf(floorf((deck.size.x - 24.0) / 5.0), 60.0, maxf(60.0, (body.size.y - 6.0) / 2.0))
		for entry in deck.get_children():
			entry.custom_minimum_size.y = side
	deck.resized.connect(resize_tiles)
	body.resized.connect(resize_tiles)

func guild_tile(deck: GridContainer, caption: String, icon_id: String, action: Callable) -> void:
	var entry := button_on(deck, caption, action)
	entry.custom_minimum_size = Vector2(0, 64)
	entry.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	entry.autowrap_mode = TextServer.AUTOWRAP_WORD
	entry.icon = Art.icon(icon_id)
	entry.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	entry.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	entry.add_theme_constant_override("icon_max_width", 36)
	entry.add_theme_font_size_override("font_size", 16)

func enter_guild_tab(tab: String) -> void:
	quest_selected = ""
	quest_detail_open = false
	quest_tab = tab
	quests()

func service() -> void:
	var job: int = game.building
	if job == 4:
		guild_landing()
		return
	var name_text: String = game.content.buildings[job]
	open_panel(name_text, 696, 419)
	npc_dialogue(job)
	var deck := grid()
	match job:
		0:
			tile(deck, "Rest", "bed", "Restore the party", rest)
			tile(deck, "Storage", "chest", "Items and rewards", switch_storage.bind(false))
		1:
			tile(deck, "Buy supplies", "pack", "View stock", supplies)
			tile(deck, "Sell loot", "coin", "Trophies and unused supplies", sell)
		2:
			tile(deck, "Buy gear", "sword", "Rotating stock", gear_offers)
			tile(deck, "Sell loot", "coin", "Upgrade materials", sell)
			tile(deck, "Craft weapon", "hammer", "4 Slime Gel", craft, true, UiSkin.LINE, false, false, Economy.CRAFT_WEAPON)
			tile(deck, "Upgrade", "fire", "View your gear", open_gear_browser.bind("Upgrade"))
			tile(deck, "Dismantle", "ore", "Recover material", open_gear_browser.bind("Dismantle"))
		3:
			tile(deck, "Buy supplies", "elixir", "View stock", supplies)
			tile(deck, "Brew supplies", "flask", "View recipes", recipes)
			tile(deck, "Floor recovery", "stamina", "Enabled" if game.slot.recover_on_stairs else "Disabled", toggle_recovery,
				true, UiSkin.LINE, game.slot.recover_on_stairs)
		5:
			tile(deck, "Enchant gear", "rune", "1 Ancient Bone", open_gear_browser.bind("Enchant"), true, UiSkin.LINE, false, false, Economy.ENCHANT)
	option("Leave service", close_panel)

func npc_dialogue(index: int) -> void:
	var details: Array = Art.NPC[index]
	var line := HBoxContainer.new()
	line.mouse_filter = Control.MOUSE_FILTER_PASS
	line.add_theme_constant_override("separation", 14)
	rows.add_child(line)
	var frame := PanelContainer.new()
	frame.custom_minimum_size = Vector2(112, 109)
	frame.add_theme_stylebox_override("panel", UiSkin.box(Color("#372c2b"), Color("#a38655"), 7))
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_child(frame)
	var portrait := TextureRect.new()
	portrait.texture = Art.portrait(Art.NPC_KEYS[index])
	portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(portrait)
	var text_stack := VBoxContainer.new()
	text_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_stack.alignment = BoxContainer.ALIGNMENT_CENTER
	text_stack.mouse_filter = Control.MOUSE_FILTER_PASS
	text_stack.add_theme_constant_override("separation", 4)
	line.add_child(text_stack)
	text_stack.add_child(UiSkin.label(details[0], 23, UiSkin.GOLD))
	text_stack.add_child(UiSkin.label(details[1], 14, UiSkin.MUTED))
	var dialogue := UiSkin.label("“" + details[2] + "”", 16)
	dialogue.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text_stack.add_child(dialogue)

func recipes() -> void:
	open_panel("Brew supplies", 820, 448)
	var deck := grid()
	for item in Items.RECIPES:
		var recipe: Array = Items.RECIPES[item]
		var cost := "%s  %d / %d" % [recipe[0], game.slot.items.get(recipe[0], 0), recipe[1]]
		tile(deck, item, Art.item_icon(item), cost, inspect_recipe.bind(item), true,
			UiSkin.LINE, false, false, recipe[2] if recipe[2] else -1)
	option("Back", service)

func inspect_recipe(item: String) -> void:
	var recipe: Array = Items.RECIPES[item]
	var held: int = game.slot.items.get(recipe[0], 0)
	open_panel(item, 629, 398)
	illustrated_line(rows, Art.item_icon(item), item, item_description(item), 46)
	value_line(rows, Art.item_icon(recipe[0]), recipe[0], "%d / %d" % [held, recipe[1]])
	coin_line(rows, "Brewing fee", recipe[2])
	if held < recipe[1]:
		info("Missing %d %s." % [recipe[1] - held, recipe[0]])
	if game.slot.bronze < recipe[2]:
		coin_line(rows, "Still needed", recipe[2] - game.slot.bronze)
	option("Back", recipes)
	button_on(footer, "Brew ×1", brew.bind(item), held >= recipe[1] and game.slot.bronze >= recipe[2], true)

func open_gear_browser(context: String) -> void:
	gear_context = context
	gear_selection = ""
	gear_browser()

func select_gear_piece(id: String) -> void:
	gear_selection = id
	gear_browser()

func gear_browser() -> void:
	var equipment := owned_gear()
	var width := 885
	open_panel(gear_context + " equipment", width, 454)
	if equipment.is_empty():
		info("You have no equipment in your pack.")
	else:
		var chosen := pick(equipment, gear_selection)
		var deck := grid()
		for piece in equipment:
			tile(deck, gear_short_name(piece), Art.gear_art(piece), rarity_name(piece), select_gear_piece.bind(piece.id),
				true, UiSkin.RARITY[piece.rarity], piece.id == chosen.id)
		describe_gear(chosen, gear_context)
	option("Back", sell if gear_context == "Sell" else service)

func rest() -> void:
	var next: Dictionary = game.slot.duplicate(true)
	Rules.rest(next)
	if game.commit(next):
		message_in_panel("The party is fully rested.")
		game.notify_user("The party is fully rested.")

func switch_storage(withdraw: bool) -> void:
	if heading_text == "Home Storage" and is_instance_valid(scroll):
		scroll.scroll_vertical = 0
	storage_withdraw = withdraw
	storage()

var storage_sort := "Name"

func change_storage_sort(value: String) -> void:
	storage_sort = value
	storage()

func storage_value(piece: Dictionary) -> int:
	match storage_sort:
		"Rarity": return piece.rarity
		"Tier": return piece.tier
		"Upgrade": return piece.upgrade
		"Attack": return MarketRules.attack_bonus(piece)
		"Defense": return MarketRules.defense_bonus(piece)
	return piece.get("modifiers", {}).get(storage_sort, 0)

func inspect_storage_piece(piece: Dictionary, withdraw: bool) -> void:
	var previous_offset := scroll.scroll_vertical
	open_panel(gear_display_name(piece), 620, 475)
	gear_details(rows, piece, "Storage")
	var full: bool = withdraw and game.slot.gear.size() >= MarketRules.GEAR_CAPACITY
	if full:
		info("Pack equipment is full.")
	var back_to_storage := func():
		storage()
		restore_scroll(scroll, previous_offset)
	option("Back", back_to_storage)
	button_on(footer, "Withdraw" if withdraw else "Deposit", func():
		move_storage_gear(piece.id, withdraw)
		restore_scroll(scroll, previous_offset), not full, true)

func storage() -> void:
	open_panel("Home Storage", 846, 506)
	var tabs := top_row()
	button_on(tabs, "Deposit", switch_storage.bind(false), true, not storage_withdraw)
	button_on(tabs, "Withdraw", switch_storage.bind(true), true, storage_withdraw)
	var capacity_label := UiSkin.label("Pack equipment  %d / %d" % [game.slot.gear.size(), MarketRules.GEAR_CAPACITY], 15, UiSkin.GOLD)
	capacity_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	capacity_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	capacity_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	tabs.add_child(capacity_label)
	var source: Dictionary = game.slot.storage if storage_withdraw else game.slot.items
	var items: Array = source.keys().filter(func(item):
		return source[item] > 0 and (storage_withdraw or HomeStorage.stack_limit(game.slot, item, false) > 0))
	items.sort()
	var equipment: Array = game.slot.get("stored_gear", []) if storage_withdraw else HomeStorage.movable_gear(game.slot)
	if items.is_empty() and equipment.is_empty():
		info("Your storage is empty." if storage_withdraw else "Your pack has no items available to deposit.")
	if not items.is_empty():
		rows.add_child(UiSkin.title("Supplies & materials", 17))
		var deck := storage_grid()
		for item in items:
			var available := HomeStorage.stack_limit(game.slot, item, storage_withdraw) > 0
			tile(deck, item, Art.item_icon(item), "×%d" % source[item], storage_quantity.bind(item, storage_withdraw), available)
	if not equipment.is_empty():
		dropdown(tabs, ["Name", "Rarity", "Tier", "Upgrade", "Attack", "Defense"] + Rules.ATTRIBUTES, storage_sort, change_storage_sort, 134)
		for category in MarketRules.GEAR_SLOTS:
			var pieces := equipment.filter(func(piece): return piece.slot == category)
			if pieces.is_empty():
				continue
			rows.add_child(UiSkin.title(category, 17))
			pieces.sort_custom(func(a, b):
				if a.get("favorite", false) != b.get("favorite", false):
					return a.get("favorite", false)
				if storage_sort == "Name" and gear_display_name(a) != gear_display_name(b):
					return gear_display_name(a) < gear_display_name(b)
				if storage_value(a) != storage_value(b):
					return storage_value(a) > storage_value(b)
				return str(a.id) < str(b.id))
			var deck := storage_grid()
			for piece in pieces:
				var stats := "ATK %d · DEF %d" % [MarketRules.attack_bonus(piece), MarketRules.defense_bonus(piece)]
				deck.choice(gear_display_name(piece), Art.icon(Art.gear_art(piece)), "%s T%d" % [rarity_name(piece), piece.tier],
					click_for.bind(panel, inspect_storage_piece.bind(piece, storage_withdraw)), true, UiSkin.RARITY[piece.rarity], false, false, [stats])
	if storage_withdraw and not game.slot.overflow.is_empty():
		rows.add_child(UiSkin.title("Protected rewards", 17))
		var deck := storage_grid()
		for piece in game.slot.overflow:
			tile(deck, gear_short_name(piece), Art.gear_art(piece), "Collect",
				gear_operation.bind(piece.id, "Collect"), true, UiSkin.RARITY[piece.rarity])
	option("Back", service)
	if not storage_withdraw:
		var can_deposit := not HomeStorage.full_stacks(game.slot).is_empty() or not equipment.is_empty()
		button_on(footer, "Deposit All", confirm_deposit_all, can_deposit, true)

func storage_grid() -> GridContainer:
	var deck := grid()
	deck.cell_size = Vector2(139, 130)
	deck.stretch_cards = true
	return deck

func confirm_deposit_all() -> void:
	var stacks := HomeStorage.full_stacks(game.slot).size()
	var pieces := HomeStorage.movable_gear(game.slot).size()
	if stacks + pieces > 0:
		show_confirmation("Deposit all items?", "Move %d item stacks and %d equipment pieces to home storage. Equipped and protected items stay in your pack." %
			[stacks, pieces], "Deposit All", deposit_all, "", "chest")

func deposit_all() -> void:
	if game.world != "Interior" or game.building != 0:
		return
	var next: Dictionary = game.slot.duplicate(true)
	var moved := HomeStorage.deposit_all(next)
	if moved != Vector2i.ZERO:
		save_storage(next, "Deposited %d stacks and %d equipment pieces." % [moved.x, moved.y])

func storage_quantity(item: String, withdraw: bool) -> void:
	var maximum := HomeStorage.stack_limit(game.slot, item, withdraw)
	if maximum <= 0:
		return
	var display := "Withdraw" if withdraw else "Deposit"
	var dialog := open_dialog(display + " items")
	if dialog == null:
		return
	dialog_copy(dialog, Art.item_icon(item), "%s\nMaximum available  ×%d" % [item, maximum], "")
	var controls := HBoxContainer.new()
	controls.add_theme_constant_override("separation", 8)
	dialog.add_child(controls)
	var field := LineEdit.new()
	field.text = "1"
	field.max_length = 19
	field.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
	field.alignment = HORIZONTAL_ALIGNMENT_CENTER
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	field.accessibility_name = "Quantity"
	field.custom_minimum_size.y = UiSkin.TOUCH_HEIGHT
	var minus := button_on(controls, "−", func():
		set_storage_quantity(field, maxi(1, storage_amount(field) - 1)))
	minus.accessibility_name = "Decrease quantity"
	controls.add_child(field)
	var plus := button_on(controls, "+", func():
		var quantity := clampi(storage_amount(field), 0, maximum - 1)
		set_storage_quantity(field, quantity + 1))
	plus.accessibility_name = "Increase quantity"
	button_on(controls, "Max", set_storage_quantity.bind(field, maximum))
	var actions := dialog_actions(dialog)
	button_on(actions, "Cancel", dismiss_confirmation)
	var owner := confirmation
	var apply := func():
		var quantity := storage_amount(field)
		if confirmation == owner and quantity > 0 and quantity <= maximum and dismiss_confirmation():
			move_storage_stack(item, quantity, withdraw)
	var submit := button_on(actions, display, apply, true, true)
	var update := func(_value: String):
		var quantity := storage_amount(field)
		minus.disabled = quantity <= 1
		plus.disabled = quantity >= maximum
		submit.disabled = quantity <= 0 or quantity > maximum
	update.call(field.text)
	field.text_changed.connect(update)
	field.text_submitted.connect(func(_value: String): apply.call())

func storage_amount(field: LineEdit) -> int:
	var value := field.text
	if not value.is_valid_int() or value.begins_with("-") or (value.length() == 19 and value > str(HomeStorage.MAX_STACK)):
		return 0
	return value.to_int()

func set_storage_quantity(field: LineEdit, amount: int) -> void:
	field.text = str(amount)
	field.text_changed.emit(field.text)

func move_storage_stack(item: String, count: int, withdraw: bool) -> void:
	if game.world != "Interior" or game.building != 0:
		return
	var next: Dictionary = game.slot.duplicate(true)
	if HomeStorage.move_stack(next, item, count, withdraw):
		save_storage(next, "%s ×%d %s." % ["Withdrew" if withdraw else "Deposited", count, item])

func move_storage_gear(id: String, withdraw: bool) -> void:
	if game.world != "Interior" or game.building != 0:
		return
	var next: Dictionary = game.slot.duplicate(true)
	if HomeStorage.move_gear(next, id, withdraw):
		save_storage(next, "Equipment withdrawn." if withdraw else "Equipment deposited.")
	elif withdraw and next.gear.size() >= MarketRules.GEAR_CAPACITY:
		message_in_panel("Pack equipment is full.")

func save_storage(next: Dictionary, result: String) -> void:
	if game.commit(next):
		storage()
		message_in_panel(result)
	else:
		message_in_panel(game.message)

func supplies() -> void:
	open_merchant("Supplies")

func gear_offers() -> void:
	open_merchant("Equipment")

func open_merchant(mode: String) -> void:
	if merchant_mode != mode or not is_instance_valid(merchant_timer):
		merchant_selected = ""
		merchant_amount = 1
	merchant_mode = mode
	render_merchant()

func render_merchant() -> void:
	var merchant_name: String = Art.NPC[game.building][0]
	open_panel(merchant_name + "  ·  " + merchant_mode, roundi(view_safe.size.x) - 44, 502)
	var heading := HBoxContainer.new()
	var title_node := stack.get_child(0) as Label
	stack.add_child(heading)
	title_node.reparent(heading)
	title_node.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stack.move_child(heading, 0)
	var close := button_on(heading, "Close", service)
	close.custom_minimum_size = Vector2(76, 48)
	modal_back = service
	var header := top_row()
	header.add_theme_constant_override("separation", 12)
	if game.building in MarketRules.SELL_MERCHANTS:
		button_on(header, "Buy", render_merchant, true, true)
		button_on(header, "Sell", begin_sell.bind(render_merchant))
	feedback.reparent(header)
	feedback.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	feedback.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	header.add_child(currency_row(game.slot.bronze, 16, 22))
	footer.hide()
	merchant_timer = UiSkin.label("", 14, UiSkin.MUTED)
	merchant_timer.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	header.add_child(merchant_timer)
	var snapshot: Dictionary = game.slot.duplicate(true)
	var stock := MarketRules.stock(snapshot, game.content, game.time())
	merchant_epoch = stock.window
	merchant_countdown()
	var deck := grid()
	deck.cell_size = Vector2(142, 158)
	deck.stretch_cards = true
	if merchant_mode == "Supplies":
		supply_cards(deck, stock)
	else:
		gear_cards(deck, stock)

func merchant_countdown() -> void:
	if not is_instance_valid(merchant_timer) or not merchant_timer.is_visible_in_tree():
		return
	var remaining: int = Rules.WINDOW - game.time() % Rules.WINDOW
	@warning_ignore("integer_division")
	merchant_timer.text = "Restock in %02d:%02d" % [remaining / 60, remaining % 60]
	var epoch := MarketRules.window(game.time())
	if merchant_epoch != -1 and merchant_epoch != epoch:
		merchant_epoch = epoch
		refresh_merchant_window.call_deferred(panel)

func refresh_merchant_window(origin: PanelContainer) -> void:
	if panel == origin and is_instance_valid(merchant_timer) and merchant_timer.is_visible_in_tree():
		render_merchant()
		message_in_panel("Stock refreshed.")

func select_offer(id: String) -> void:
	merchant_selected = id
	merchant_amount = 1
	render_merchant()

func merchant_card(deck: GridContainer, title_value: String, key: String, icon: String, rarity: int, lines: Array) -> void:
	deck.choice(title_value, Art.icon(icon), "", click_for.bind(panel, select_offer.bind(key)), true,
		UiSkin.RARITY[rarity], key == merchant_selected, false, lines)

func supply_cards(deck: GridContainer, stock: Dictionary) -> void:
	var allowed: Array = game.content.items.keys() if game.building == 3 else [
		"Small Healing Potion", "Medium Healing Potion", Items.STAMINA, Items.ANTIDOTE, Items.RETURN]
	var items := allowed
	if items.is_empty():
		info("This merchant has no items in stock.")
		return
	if merchant_selected not in items:
		merchant_selected = items.front()
	for id in items:
		var item: Dictionary = Items.DEFINITIONS[id]
		merchant_card(deck, id, id, item.icon, item.rarity, [
			game.content.rarities[item.rarity], int(item.price), "%d in stock" % MarketRules.supply_stock(stock, id)])
	var id := merchant_selected
	var item: Dictionary = Items.DEFINITIONS[id]
	var pane := inspector(id, item.icon, false, 0.40, 58, true, UiSkin.RARITY[item.rarity])
	merchant_controls = detail_action_row
	inspect_line(pane, game.content.rarities[item.rarity], UiSkin.RARITY[item.rarity])
	inspect_line(pane, item_description(id), UiSkin.TEXT)
	inspect_line(pane, "Owned %d  ·  Stock %d" % [game.slot.items.get(id, 0), MarketRules.supply_stock(stock, id)])
	coin_line(pane, "Each", item.price)
	var maximum := MarketRules.max_supply(game.slot, stock, game.content, id)
	var controls := HBoxContainer.new()
	controls.add_theme_constant_override("separation", 7)
	merchant_controls.add_child(controls)
	quantity_minus = button_on(controls, "−", adjust_quantity.bind(-1, maximum, int(item.price)))
	quantity_minus.custom_minimum_size = Vector2(48, 48)
	quantity_label = UiSkin.label("", 18)
	quantity_label.custom_minimum_size.x = 34
	quantity_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	quantity_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	controls.add_child(quantity_label)
	quantity_plus = button_on(controls, "+", adjust_quantity.bind(1, maximum, int(item.price)))
	quantity_plus.custom_minimum_size = Vector2(48, 48)
	quantity_max = button_on(controls, "Max", adjust_quantity.bind(maximum, maximum, int(item.price)))
	quantity_max.custom_minimum_size = Vector2(58, 48)
	var totals := HBoxContainer.new()
	merchant_controls.add_child(totals)
	totals.add_child(UiSkin.label("Total", 16, UiSkin.GOLD))
	total_currency = currency_row(0)
	totals.add_child(total_currency)
	purchase_button = button_on(merchant_controls, "Buy", confirm_supply_purchase.bind(id, stock.window, panel), true, true)
	sync_purchase(maximum, item.price)
	if maximum == 0:
		purchase_button.text = "Sold out" if MarketRules.supply_stock(stock, id) == 0 else "Insufficient funds"

func adjust_quantity(delta: int, maximum: int, unit: int) -> void:
	merchant_amount = clampi(merchant_amount + delta, mini(1, maximum), maximum)
	sync_purchase(maximum, unit)

func sync_purchase(maximum: int, unit: int) -> void:
	merchant_amount = clampi(merchant_amount, mini(1, maximum), maximum)
	quantity_label.text = str(merchant_amount)
	fill_currency(total_currency, unit * merchant_amount, 15, 19)
	quantity_minus.disabled = merchant_amount <= 1
	quantity_plus.disabled = merchant_amount >= maximum
	quantity_max.disabled = merchant_amount >= maximum
	purchase_button.disabled = maximum <= 0
	purchase_button.text = "Buy ×%d" % merchant_amount if maximum > 0 else "Unavailable"

func confirm_supply_purchase(id: String, epoch: int, origin: PanelContainer) -> void:
	if panel != origin or game.world != "Interior" or game.building not in [1, 3]:
		return
	var next: Dictionary = game.slot.duplicate(true)
	var stock := MarketRules.stock(next, game.content, game.time())
	var quantity := merchant_amount
	if stock.window != epoch:
		render_merchant()
		message_in_panel("Stock refreshed. Check the new quantities.")
	elif not MarketRules.buy_supply(next, game.content, id, quantity):
		message_in_panel("Check funds and remaining stock.")
	elif game.commit(next):
		merchant_amount = 1
		render_merchant()
		message_in_panel("Purchased %d × %s" % [quantity, id])
	else:
		message_in_panel(game.message)

func gear_cards(deck: GridContainer, stock: Dictionary) -> void:
	var offers: Array = stock.offers
	if offers.is_empty():
		info("This merchant has no items in stock.")
		return
	if not offers.any(func(offer): return offer.gear.id == merchant_selected):
		merchant_selected = offers.front().gear.id
	for offer in offers:
		var gear: Dictionary = offer.gear
		merchant_card(deck, gear_display_name(gear), gear.id, Art.gear_art(gear), gear.rarity, [
			"%s · T%d" % [rarity_name(gear), gear.tier],
			MarketRules.gear_price(gear), "0 in stock" if offer.bought else "1 in stock"])
		if gear.id == merchant_selected:
			var pane := inspector(gear_display_name(gear), Art.gear_art(gear), false, 0.40, 58, true, UiSkin.RARITY[gear.rarity])
			merchant_controls = detail_action_row
			gear_details(pane, gear, "Offer")
			var price := MarketRules.gear_price(gear)
			coin_line(merchant_controls, "Price", price)
			var problem := ""
			if offer.bought:
				problem = "Sold out"
			elif game.slot.bronze < price:
				problem = "Insufficient funds"
			elif game.slot.gear.size() >= MarketRules.GEAR_CAPACITY:
				problem = "Gear pack is full"
			button_on(merchant_controls, "Buy gear" if problem.is_empty() else problem,
				buy_gear.bind(stock.offers.find(offer), gear.id, panel), problem.is_empty(), true)

func buy_gear(index: int, expected: String, origin: PanelContainer) -> void:
	if panel != origin or game.world != "Interior" or game.building != 2:
		return
	var next: Dictionary = game.slot.duplicate(true)
	var stock := MarketRules.stock(next, game.content, game.time())
	if index < 0 or index >= stock.offers.size() or stock.offers[index].gear.id != expected:
		render_merchant()
		message_in_panel("Stock refreshed. Select an offer from the new list.")
	elif not MarketRules.buy_gear(next, index):
		message_in_panel("Check funds, room in your pack, and remaining stock.")
	elif game.commit(next):
		render_merchant()
		message_in_panel("Gear purchased.")
	else:
		message_in_panel(game.message)

func sell() -> void:
	begin_sell(service)

func begin_sell(origin: Callable) -> void:
	if game.world != "Interior" or game.building not in MarketRules.SELL_MERCHANTS:
		return
	sell_return = origin
	sale_selection.clear()
	sale_item = ""
	sale_bulk = false
	sale_quantity = 1
	sell_panel()

func sale_name(line: Dictionary) -> String:
	return gear_display_name(line.gear) if line.has("gear") else line.item

func sale_icon(line: Dictionary) -> String:
	return Art.gear_art(line.gear) if line.has("gear") else Art.item_icon(line.item)

func sell_panel() -> void:
	var merchant: int = game.building
	var catalog := MarketRules.sellable(game.slot, merchant)
	open_panel("Adventurers’ Guild" if merchant == 4 else Art.NPC[merchant][0] + " · Sell Loot", 920, 506)
	if merchant == 4:
		guild_tabs()
	if merchant != 4:
		var header := top_row()
		header.add_child(UiSkin.title("Sellable items", 17))
		var spacer := Control.new()
		spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		header.add_child(spacer)
		header.add_child(currency_row(game.slot.bronze, 15, 19))
	option("Back", sell_return)
	button_on(footer, "Buyback", buyback_panel)
	if catalog.is_empty():
		info("No eligible loot. Bring unused equipment here after an expedition." if merchant == 4 else
			("No eligible materials. This merchant buys upgrade materials." if merchant == 2 else "No eligible loot. This merchant buys trophies and unused supplies."))
		return
	if sale_item not in catalog:
		sale_item = catalog.keys().front()
		sale_quantity = 1
	button_on(footer, "Bulk select", bulk_choices, true, sale_bulk)
	if sale_bulk:
		var tools := top_row()
		button_on(tools, "Quick selection", bulk_choices)
		button_on(tools, "Clear selection", clear_sale_selection, not sale_selection.is_empty())
		var quote := MarketRules.sale_quote(game.slot, merchant, sale_selection)
		if not quote.is_empty():
			coin_line(tools, "%d selected · Total" % quote.count, quote.total)
	var deck := grid()
	deck.cell_size = Vector2(143, 151)
	deck.stretch_cards = true
	deck.column_limit = 4
	for key in catalog:
		var line: Dictionary = catalog[key]
		var chosen: bool = key == sale_item
		var summary := "×%d available" % line.quantity
		if sale_bulk and sale_selection.has(key):
			summary = "×%d selected" % sale_selection[key]
		deck.choice(sale_name(line), Art.icon(sale_icon(line)), "", click_for.bind(panel, pick_sale.bind(key)),
			true, UiSkin.RARITY[line.rarity], chosen, false, [game.content.rarities[line.rarity], summary, int(line.unit)])
	var line: Dictionary = catalog[sale_item]
	var sheet := inspector(sale_name(line), sale_icon(line), false, 0.39, 55, true, UiSkin.RARITY[line.rarity])
	if line.has("gear"):
		gear_details(sheet, line.gear, "Merchant")
	else:
		inspect_line(sheet, item_description(line.item))
	coin_line(sheet, "Sell value each", line.unit)
	var controls := detail_action_row
	var quantity := HBoxContainer.new()
	controls.add_child(quantity)
	button_on(quantity, "−", adjust_sale.bind(-1), sale_quantity > 1)
	quantity.add_child(UiSkin.title("×%d" % sale_quantity, 17))
	button_on(quantity, "+", adjust_sale.bind(1), sale_quantity < line.quantity)
	button_on(quantity, "Max", adjust_sale.bind(line.quantity - sale_quantity), sale_quantity < line.quantity)
	if sale_bulk:
		button_on(controls, "Set selected quantity", set_sale_quantity)
		button_on(footer, "Review sale", review_sale.bind(sale_selection.duplicate()), not sale_selection.is_empty(), true)
	else:
		coin_line(controls, "Total", line.unit * sale_quantity)
		button_on(footer, "Review sale", review_sale.bind({sale_item: sale_quantity}), true, true)

func bulk_choices() -> void:
	var dialog := open_dialog("Bulk select")
	if dialog == null:
		return
	var choices := ["Lower-tier common gear", "Duplicate equipment"] if game.building == 4 else ["Monster drops"]
	for choice in choices:
		button_on(dialog, choice, func():
			dismiss_confirmation()
			select_sale_group(choice))
	button_on(dialog, "Clear selection", func():
		dismiss_confirmation()
		clear_sale_selection())
	button_on(dialog_actions(dialog), "Cancel", dismiss_confirmation)

func select_sale_group(choice: String) -> void:
	sale_bulk = true
	sale_selection.clear()
	var catalog := MarketRules.sellable(game.slot, game.building)
	var seen := {}
	for key in catalog:
		var row: Dictionary = catalog[key]
		if row.has("item"):
			if choice == "Monster drops" and Economy.MATERIAL_RESALE.has(row.item):
				sale_selection[key] = row.quantity
			continue
		var gear: Dictionary = row.gear
		if choice == "Duplicate equipment":
			var signature := JSON.stringify([gear["class"], gear.slot, gear.tier, gear.rarity, gear.upgrade, gear.enchant, gear.bonus, gear.get("modifiers", {})])
			if seen.has(signature):
				sale_selection[key] = 1
			seen[signature] = true
		elif gear.rarity == 0 and game.slot.gear.any(func(other):
				return other["class"] == gear["class"] and other.slot == gear.slot and other.tier > gear.tier):
			sale_selection[key] = 1
	sale_quantity = sale_selection.get(sale_item, 1)
	sell_panel()

func set_sale_bulk(enabled: bool) -> void:
	sale_bulk = enabled
	sale_selection.clear()
	sell_panel()

func pick_sale(id: String) -> void:
	var catalog := MarketRules.sellable(game.slot, game.building)
	if not catalog.has(id):
		return
	sale_item = id
	if sale_bulk:
		if sale_selection.has(id):
			sale_selection.erase(id)
		else:
			sale_selection[id] = catalog[id].quantity
	sale_quantity = sale_selection.get(id, 1)
	sell_panel()

func adjust_sale(delta: int) -> void:
	var catalog := MarketRules.sellable(game.slot, game.building)
	if not catalog.has(sale_item):
		return
	sale_quantity = clampi(sale_quantity + delta, 1, catalog[sale_item].quantity)
	sell_panel()

func set_sale_quantity() -> void:
	sale_selection[sale_item] = sale_quantity
	sell_panel()

func select_all_sale() -> void:
	sale_selection.clear()
	var catalog := MarketRules.sellable(game.slot, game.building)
	for key in catalog:
		sale_selection[key] = catalog[key].quantity
	sale_quantity = sale_selection.get(sale_item, 1)
	sell_panel()

func clear_sale_selection() -> void:
	sale_selection.clear()
	sale_quantity = 1
	sell_panel()

func review_sale(selection: Dictionary) -> void:
	var merchant: int = game.building
	var quote := MarketRules.sale_quote(game.slot, merchant, selection)
	if quote.is_empty():
		message_in_panel("Check the selected items and quantities.")
		return
	open_panel("Confirm loot sale", 710, 466)
	coin_line(top_row(), "%d items · Total proceeds" % quote.count, quote.total)
	for key in selection:
		var line: Dictionary = quote.catalog[key]
		var row := inset_column(rows)
		illustrated_line(row, sale_icon(line), sale_name(line), "Quantity %d · %s" % [
			selection[key], game.content.rarities[line.rarity]], 30)
		coin_line(row, "Proceeds", line.unit * selection[key])
	option("Back", sell_panel)
	var revision: int = game.slot.revision
	var action := execute_sale.bind(merchant, selection, quote.total, revision, quote.rare)
	if quote.rare:
		button_on(footer, "Review rare items", func():
			show_confirmation("Sell high-rarity loot?", "This sale includes Epic, Legendary or Mythic items.",
				"Confirm sale", action, "", "crown", quote.total), true, true)
	else:
		button_on(footer, "Confirm sale", action, true, true)

func execute_sale(merchant: int, selection: Dictionary, amount: int, revision: int, approve_rare: bool) -> void:
	if game.world != "Interior" or game.building != merchant or game.slot.revision != revision:
		return
	var next: Dictionary = game.slot.duplicate(true)
	var quote := MarketRules.sale_quote(next, merchant, selection)
	if quote.get("total", -1) != amount or not MarketRules.sell(next, merchant, selection, MarketRules.window(game.time()), approve_rare):
		message_in_panel("Sale could not be completed.")
		return
	if game.commit(next):
		sale_selection.clear()
		sale_quantity = 1
		sell_panel()
		panel_money("Sold for", amount)
	else:
		message_in_panel(game.message)

func buyback_panel() -> void:
	var merchant: int = game.building
	var epoch := MarketRules.window(game.time())
	open_panel("Buyback", 760, 470)
	coin_line(top_row(), "Wallet", game.slot.bronze)
	var left: int = Rules.WINDOW - game.time() % Rules.WINDOW
	info("Buy back at the original sale value. Restock in %02d:%02d." % [floori(left / 60.0), left % 60])
	var found := false
	var saved: Dictionary = game.slot.get("buyback", {})
	if saved.get("epoch", -1) == epoch:
		var newest: Array = saved.entries.keys()
		newest.reverse()
		for id in newest:
			var entry: Dictionary = saved.entries[id]
			if entry.merchant != merchant:
				continue
			found = true
			var sheet := inset_column(rows)
			illustrated_line(sheet, sale_icon(entry), sale_name(entry), "Quantity %d" % entry.quantity, 28)
			if entry.has("gear"):
				gear_details(sheet, entry.gear, "Buyback")
			coin_line(sheet, "Original sale price", entry.price)
			button_on(sheet, "Buy back", confirm_buyback.bind(merchant, id, entry, epoch), game.slot.bronze >= entry.price)
	if not found:
		info("No items available to buy back.")
	option("Back", sell_panel)

func confirm_buyback(merchant: int, id: String, entry: Dictionary, epoch: int) -> void:
	show_confirmation("Buy this item back?", "%s ×%d" % [sale_name(entry), entry.quantity], "Buy back", func():
		var next: Dictionary = game.slot.duplicate(true)
		if game.world == "Interior" and game.building == merchant and epoch == MarketRules.window(game.time()) and MarketRules.buyback(next, merchant, id, epoch) and game.commit(next):
			buyback_panel()
			message_in_panel("Item restored.")
		else:
			message_in_panel("Check available funds, inventory space, and restock time."),
		"", sale_icon(entry), entry.price)

func panel_money(caption: String, amount: int) -> void:
	coin_line(top_row(), caption, amount)

func confirm_dismantle(id: String) -> void:
	show_confirmation("Dismantle equipment?", "Remove this item and recover one Slime Gel.",
		"Dismantle", gear_operation.bind(id, "Dismantle"), "", "ore")

func gear_operation(id: String, operation: String, in_profile: bool = false) -> void:
	if operation == "Sell":
		return
	if game.world == "Dungeon" or not game.slot.raid.is_empty():
		return
	var next: Dictionary = game.slot.duplicate(true)
	var list: Array = next.overflow if operation == "Collect" else next.gear
	for gear in list:
		if gear.id != id:
			continue
		match operation:
			"Collect":
				if next.gear.size() >= MarketRules.GEAR_CAPACITY:
					message_in_panel("Gear inventory is full.")
					return
				list.erase(gear)
				next.gear.append(gear)
			"Equip":
				if not MarketRules.equip(next, gear):
					message_in_panel("This item requires the listed class and level.")
					return
			"Unequip":
				if next.equipped.get(gear.slot) != gear.id:
					return
				next.equipped.erase(gear.slot)
			"Dismantle":
				if MarketRules.protected_gear(next, gear):
					message_in_panel("This equipment is protected.")
					return
				list.erase(gear)
				Rules.add(next.items, "Slime Gel", 1)
			"Protect":
				gear.favorite = not gear.get("favorite", false)
			"Enchant":
				if gear.enchant >= 1 or gear["class"] != next["class"] or next.items.get("Ancient Bone", 0) < MarketRules.enchant_bones(gear) or not Rules.spend(next, Economy.ENCHANT):
					message_in_panel("Need compatible gear, bronze and an Ancient Bone.")
					return
				Rules.add(next.items, "Ancient Bone", -MarketRules.enchant_bones(gear))
				gear.enchant = 4
		if not game.commit(next):
			return
		match operation:
			"Equip", "Unequip", "Protect":
				if in_profile:
					browse_profile_slot(profile_slot, id)
				else:
					inventory()
			"Collect":
				storage()
			_:
				gear_browser()
		return

func craft() -> void:
	var next: Dictionary = game.slot.duplicate(true)
	if next.gear.size() >= MarketRules.GEAR_CAPACITY or next.items.get("Slime Gel", 0) < 4 or not Rules.spend(next, Economy.CRAFT_WEAPON):
		message_in_panel("Check pack space, funds and Slime Gel.")
		return
	Rules.add(next.items, "Slime Gel", -4)
	var gear := MarketRules.roll_gear(game.rng, 1, 0, next["class"], "crafted-%d" % next.revision)
	gear.slot = "Weapon"
	MarketRules.award_gear(next, gear)
	if game.commit(next):
		service()
		message_in_panel("Weapon crafted.")

func brew(item: String) -> void:
	var next: Dictionary = game.slot.duplicate(true)
	var recipe: Array = Items.RECIPES[item]
	if next.items.get(recipe[0], 0) < recipe[1] or not Rules.spend(next, recipe[2]):
		message_in_panel("Check ingredients and wallet.")
		return
	Rules.add(next.items, recipe[0], -recipe[1])
	Rules.add(next.items, item, 1)
	if game.commit(next):
		recipes()
		message_in_panel(item + " crafted.")

func toggle_recovery() -> void:
	var next: Dictionary = game.slot.duplicate(true)
	next.recover_on_stairs = not next.recover_on_stairs
	if game.commit(next):
		service()

func contracts() -> void:
	open_panel("Adventurer Recruitment", 898, 506)
	contract_header(false)
	var filters := ["All"] + Art.CLASSES
	guild_filters(filters, contract_filter, switch_contract_filter, CLASS_ICONS)
	var deck := grid()
	deck.cell_size = Vector2(122, 110)
	deck.column_limit = 6
	deck.icon_height = 57
	deck.stretch_cards = true
	for id in recruit_catalog:
		var job: String = recruit_catalog[id]
		if contract_filter != "All" and contract_filter != job:
			continue
		var hired: bool = not game.combat.contract(game.slot, id).is_empty()
		var state := "Hired" if hired else "Available"
		tile(deck, id, companion_portrait_key(id, job), job + " · " + state, open_contract.bind(id, false),
			true, UiSkin.GOOD if hired else UiSkin.LINE, hired, true)
	panel_money("Contract cost", Economy.RECRUIT)
	option("Back", leave_contracts)
	restore_scroll(scroll, contract_scroll)

func contract_header(show_party: bool) -> void:
	var header := top_row()
	button_on(header, "Recruitment", contracts, true, not show_party)
	button_on(header, "Expedition", open_party, true, show_party)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(spacer)
	header.add_child(currency_row(game.slot.bronze))

func switch_contract_filter(filter: String) -> void:
	if filter == contract_filter:
		return
	contract_filter = filter
	contract_scroll = 0
	scroll.scroll_vertical = 0
	contracts()

func leave_contracts() -> void:
	contract_filter = "All"
	contract_scroll = 0
	party_selected = ""
	service()

func companion_portrait_key(id: String, job: String) -> String:
	return id if Art.COMPANION_ROWS.has(id) else "ally_" + job

func open_party(origin: Callable = Callable()) -> void:
	if heading_text == "Adventurer Recruitment" and is_instance_valid(scroll):
		contract_scroll = scroll.scroll_vertical
	expedition_return = origin if origin.is_valid() else contracts
	party_management()

func party_management() -> void:
	if not expedition_return.is_valid():
		expedition_return = contracts
	open_panel("Expedition Management", 934, 506)
	var plan := Expeditions.plan(game.slot)
	var count := Expeditions.deployed(plan).size()
	var overview := top_row()
	overview.add_child(UiSkin.image(Art.icon("guild_party"), 28, 28))
	overview.add_child(UiSkin.label("Companions %d  ·  Entrants %d / %d (includes you)  ·  Reserve %d" % [
		game.slot.contracts.size(), count + 1, Expeditions.MAX_PARTIES * Expeditions.PARTY_SIZE, game.slot.contracts.size() - count], 16, UiSkin.GOLD))
	var cards := GridContainer.new()
	cards.columns = 2
	cards.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cards.add_theme_constant_override("h_separation", 12)
	cards.add_theme_constant_override("v_separation", 12)
	rows.add_child(cards)
	for id in [Expeditions.MAIN] + game.slot.expedition_parties.keys():
		var members: Array = game.slot.party_assignments[id]
		var main: bool = id == Expeditions.MAIN
		var group: Dictionary = game.slot.expedition_parties.get(id, {})
		var sheet := inset_column(cards, UiSkin.RECESSED, 0.0, 8.0)
		var title_text := Expeditions.party_name(game.slot, id)
		var occupancy := members.size() + int(main)
		var title_row := HBoxContainer.new()
		title_row.mouse_filter = Control.MOUSE_FILTER_PASS
		sheet.add_child(title_row)
		var manage := button_on(title_row, title_text, edit_party.bind(id))
		manage.alignment = HORIZONTAL_ALIGNMENT_LEFT
		manage.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		manage.custom_minimum_size.x = 0
		manage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		manage.icon = Art.icon("crown" if main else "banner")
		manage.add_theme_constant_override("icon_max_width", 20)
		var pencil := button_on(title_row, "", party_name_dialog.bind(id))
		pencil.icon = EDIT_ICON
		pencil.add_theme_constant_override("icon_max_width", 21)
		pencil.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		pencil.custom_minimum_size.x = UiSkin.TOUCH_HEIGHT
		pencil.tooltip_text = "Rename %s" % title_text
		pencil.accessibility_name = pencil.tooltip_text
		var line := HBoxContainer.new()
		line.mouse_filter = Control.MOUSE_FILTER_PASS
		sheet.add_child(line)
		if main:
			line.add_child(UiSkin.image(Art.portrait(game.slot["class"]), 38, 39))
		for member in members:
			var entry: Dictionary = game.combat.contract(game.slot, member)
			var portrait := UiSkin.image(Art.portrait(companion_portrait_key(entry.id, entry["class"])), 38, 39)
			portrait.accessibility_name = "%s, %s" % [entry.id, entry["class"]]
			line.add_child(portrait)
		var label: String = "Player-led" if main else ("Leader · " + group.leader if not group.leader.is_empty() else "No leader assigned")
		inspect_line(sheet, "%d / %d members  ·  %s" % [occupancy, Expeditions.PARTY_SIZE, "Ready" if plan.has(id) else "Reserve"],
			UiSkin.GOOD if plan.has(id) else UiSkin.MUTED)
		inspect_line(sheet, label)
	var side := inspector("Dungeon difficulty", "door", false, 0.34, 36)
	var modes: Array = game.content.difficulties.slice(0, game.slot.unlocked + 1)
	dropdown(side, modes, game.content.difficulties[game.slot.difficulty], set_difficulty_by_name, 150)
	inspect_line(side, "Expedition scaling · %d deployed" % (count + 1), UiSkin.GOLD)
	var factors := Expeditions.factors(count + 1)
	for pair in [["Monster count", factors.x], ["Monster health", factors.y], ["Monster damage", factors.z], ["Boss health", factors.w]]:
		inspect_line(side, "%s   ×%.2f" % pair)
	option("Back", expedition_return)
	button_on(footer, "New party", party_name_dialog.bind(""))
	button_on(footer, "Roster", expedition_roster)
	if game.world == "Village" and game.pos.distance_to(game.GATE) < 56:
		var left: int = maxi(0, game.slot.available_at - game.time())
		button_on(footer, "Review departure" if left == 0 else "Resets in %ds" % left, confirm_expedition, left == 0, true)

func set_difficulty_by_name(difficulty: String) -> void:
	var next: Dictionary = game.slot.duplicate(true)
	var index: int = game.content.difficulties.find(difficulty)
	if index >= 0 and index <= next.unlocked:
		next.difficulty = index
		if game.commit(next):
			party_management()

func edit_party(id: String) -> void:
	var selected: Dictionary = game.slot.expedition_parties.get(id, {})
	var main := id == Expeditions.MAIN
	if not main and selected.is_empty():
		return
	open_panel(Expeditions.party_name(game.slot, id), 800, 480)
	var members: Array = game.slot.party_assignments[id]
	for member in members:
		var entry: Dictionary = game.combat.contract(game.slot, member)
		var line := inset_column(rows)
		line.add_child(UiSkin.title(member + " · " + entry["class"], 17))
		var actions := HBoxContainer.new()
		line.add_child(actions)
		button_on(actions, "Details", open_contract.bind(member, true))
		button_on(actions, "Move", assign_adventurer.bind(member))
		if not main:
			button_on(actions, "Set leader" if selected.leader != member else "Leader", select_party_leader.bind(id, member), selected.leader != member)
	if not main:
		button_on(footer, "Keep in reserve" if selected.deploy else "Deploy party", toggle_deployed.bind(id), not members.is_empty() or selected.deploy)
		button_on(footer, "Disband", confirm_disband.bind(id))
	option("Back", party_management)

func party_name_dialog(id: String) -> void:
	var creating := id.is_empty()
	var dialog := open_dialog("New expedition party" if creating else "Rename Party")
	if dialog == null:
		return
	var field := LineEdit.new()
	var original := Expeditions.party_name(game.slot, id)
	field.placeholder_text = "Party name"
	field.accessibility_name = field.placeholder_text
	field.max_length = maxi(original.length(), Expeditions.MAX_NAME_LENGTH)
	field.text = original
	field.custom_minimum_size.y = UiSkin.TOUCH_HEIGHT
	dialog.add_child(field)
	var status_label := UiSkin.label("Up to %d characters" % Expeditions.MAX_NAME_LENGTH, 14, UiSkin.MUTED)
	dialog.add_child(status_label)
	var actions := dialog_actions(dialog)
	button_on(actions, "Cancel", dismiss_confirmation)
	var owner := confirmation
	var apply := func():
		if confirmation == owner:
			save_party_name(id, field.text, status_label)
	button_on(actions, "Create party" if creating else "Save", apply, true, true)
	field.text_submitted.connect(func(_value: String): apply.call())
	field.text_changed.connect(func(_value: String):
		status_label.text = "Up to %d characters" % Expeditions.MAX_NAME_LENGTH
		status_label.add_theme_color_override("font_color", UiSkin.MUTED))

func save_party_name(id: String, value: String, status_label: Label) -> void:
	var problem := Expeditions.name_problem(game.slot, id, value)
	if not problem.is_empty():
		status_label.text = problem
		status_label.add_theme_color_override("font_color", UiSkin.BAD)
		return
	var next: Dictionary = game.slot.duplicate(true)
	var changed := Expeditions.create(next, value) if id.is_empty() else Expeditions.rename(next, id, value)
	if changed and game.commit(next):
		party_management()
	else:
		status_label.text = game.message if changed else "Could not save the party name."
		status_label.add_theme_color_override("font_color", UiSkin.BAD)

func select_party_leader(id: String, member: String) -> void:
	var next: Dictionary = game.slot.duplicate(true)
	if member in next.party_assignments.get(id, []) and Expeditions.available(next, member):
		next.expedition_parties[id].leader = member
		if game.commit(next):
			edit_party(id)

func toggle_deployed(id: String) -> void:
	var next: Dictionary = game.slot.duplicate(true)
	if Expeditions.deploy(next, id):
		if game.commit(next):
			edit_party(id)
	else:
		message_in_panel("Deploy up to three nonempty independent parties.")

func confirm_disband(id: String) -> void:
	show_confirmation("Disband this party?", "Its members will remain under contract as reserves.", "Disband", disband_party.bind(id), "", "guild_party")

func disband_party(id: String) -> void:
	var next: Dictionary = game.slot.duplicate(true)
	next.expedition_parties.erase(id)
	next.party_assignments.erase(id)
	if game.commit(next):
		party_management()

func expedition_roster() -> void:
	open_panel("Adventurer Roster", 894, 506)
	var deploy := Expeditions.plan(game.slot)
	for id in [Expeditions.MAIN] + game.slot.expedition_parties.keys():
		var main: bool = id == Expeditions.MAIN
		var members: Array = game.slot.party_assignments[id]
		var leader: String = game.slot.expedition_parties.get(id, {}).get("leader", "")
		var count := "%d / %d members" % [members.size() + int(main), Expeditions.PARTY_SIZE]
		var section := inset_column(rows)
		var state := "Ready" if deploy.has(id) else "Reserve"
		roster_header(section, Expeditions.party_name(game.slot, id), "crown" if main else "banner",
			count, state, deploy.has(id))
		var deck := roster_grid(section)
		if main:
			roster_card(deck, "You", game.slot["class"], game.slot["class"], true, open_profile.bind(expedition_roster))
		for member in members:
			var entry: Dictionary = game.combat.contract(game.slot, member)
			var job: String = entry["class"]
			roster_card(deck, member, job, companion_portrait_key(member, job), member == leader, assign_adventurer.bind(member))
		if not main and members.is_empty():
			inspect_line(section, "No adventurers assigned.")
	var unassigned: Array = game.slot.contracts.filter(func(entry): return Expeditions.group_for(game.slot, entry.id).is_empty())
	if not unassigned.is_empty():
		var section := inset_column(rows)
		var count := "%d adventurer%s" % [unassigned.size(), "" if unassigned.size() == 1 else "s"]
		roster_header(section, "Unassigned Adventurers", "guild_party", count, "Reserve", false)
		var deck := roster_grid(section)
		for entry in unassigned:
			var job: String = entry["class"]
			roster_card(deck, entry.id, job, companion_portrait_key(entry.id, job), false, assign_adventurer.bind(entry.id))
	if game.slot.contracts.is_empty():
		info("Hire adventurers from the Guild to fill your roster.")
	if game.world == "Interior" and game.building == 4:
		button_on(footer, "Recruitment", contracts)
	option("Back", party_management)

func roster_header(section: VBoxContainer, title_text: String, icon: String, count: String, state_text: String, ready: bool) -> void:
	var header := HBoxContainer.new()
	header.mouse_filter = Control.MOUSE_FILTER_PASS
	header.add_theme_constant_override("separation", 10)
	section.add_child(header)
	header.add_child(UiSkin.image(Art.icon(icon), 24, 24))
	var title := UiSkin.title(title_text, 18)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	header.add_child(title)
	header.add_child(UiSkin.label(count, 14, UiSkin.TEXT))
	header.add_child(UiSkin.label(state_text, 14, UiSkin.GOOD if ready else UiSkin.MUTED))
	section.add_child(HSeparator.new())

func roster_grid(section: VBoxContainer) -> GridContainer:
	var deck := ChoiceGrid.new()
	deck.cell_size = Vector2(128, 116)
	deck.column_limit = Expeditions.PARTY_SIZE
	deck.stretch_cards = true
	section.add_child(deck)
	return deck

func roster_card(deck: GridContainer, name_text: String, job: String, portrait_key: String, leader: bool, action: Callable) -> void:
	deck.choice(name_text, Art.portrait(portrait_key), job, click_for.bind(panel, action), true,
		CLASS_ACCENTS[job], false, true, ["Party leader"] if leader else [], Art.icon(CLASS_ICONS[job]))

func assign_adventurer(id: String) -> void:
	var entry: Dictionary = game.combat.contract(game.slot, id)
	if entry.is_empty():
		return
	open_panel("Assign " + id, 730, 472)
	var deck := grid()
	var current := Expeditions.group_for(game.slot, id)
	tile(deck, "Reserve", "bed", "", finish_assignment.bind(id, ""), not current.is_empty())
	for group in [Expeditions.MAIN] + game.slot.expedition_parties.keys():
		var members: Array = game.slot.party_assignments[group]
		var label := Expeditions.party_name(game.slot, group)
		var count := members.size() + int(group == Expeditions.MAIN)
		tile(deck, label, "guild_party", "%d / %d" % [count, Expeditions.PARTY_SIZE], finish_assignment.bind(id, group),
			group != current and members.size() < Expeditions.capacity(group) and Expeditions.available(game.slot, id), UiSkin.LINE, group == current)
	option("Back", expedition_roster)
	button_on(footer, "Details", open_contract.bind(id, true))

func finish_assignment(id: String, group: String) -> void:
	var next: Dictionary = game.slot.duplicate(true)
	if Expeditions.assign(next, id, group) and game.commit(next):
		expedition_roster()

func open_contract(id: String, from_party: bool) -> void:
	if not from_party:
		contract_scroll = scroll.scroll_vertical
	contract_details(id, from_party)

func contract_details(id: String, from_party: bool) -> void:
	var entry: Dictionary = game.combat.contract(game.slot, id)
	var hired := not entry.is_empty()
	var job: String = entry["class"] if hired else recruit_catalog[id]
	open_panel(id, 794, 478)
	var return_to: Callable = party_management if from_party else contracts
	var layout: Container = HBoxContainer.new() if panel.size.x >= 590.0 else VBoxContainer.new()
	layout.mouse_filter = Control.MOUSE_FILTER_PASS
	layout.add_theme_constant_override("separation", 12)
	rows.add_child(layout)
	var portrait_panel := inset_column(layout, UiSkin.RECESSED)
	portrait_panel.add_child(UiSkin.image(Art.portrait(companion_portrait_key(id, job)), 144, 180))
	var max_hp := int(Rules.max_hp(game.slot))
	value_line(portrait_panel, "heart", "HP", "%d / %d" % [int(entry.get("hp", max_hp)), max_hp])
	value_line(portrait_panel, "sword", "Base attack", str(roundi(game.combat.base_attack(game.slot, job, false) + game.combat.gear_contribution(game.slot, id, true))))
	value_line(portrait_panel, "shield", "Defense", str(roundi(game.combat.defense_rating(game.slot) + game.combat.gear_contribution(game.slot, id, false))))
	var copy := inset_column(layout)
	copy.size_flags_stretch_ratio = 2.0
	illustrated_line(copy, CLASS_ICONS[job], job, CLASS_ROLES[job], 27)
	var status_text := "Under contract" if hired else "Available for hire"
	if hired:
		var party_id := Expeditions.group_for(game.slot, id)
		status_text += " · " + (Expeditions.party_name(game.slot, party_id) if not party_id.is_empty() else "Reserve")
	if hired and entry.down > 0.0:
		status_text += " · Downed"
	inspect_line(copy, status_text + "  •  Scales with your Lv. %d" % game.slot.level, UiSkin.GOLD)
	copy.add_child(HSeparator.new())
	copy.add_child(UiSkin.title("Skills", 17))
	for skill in game.content.classes[job]:
		var ability: Array = SKILL_INFO[skill]
		illustrated_line(copy, ability[0], skill, ability[1], 27)
	if hired:
		copy.add_child(HSeparator.new())
		copy.add_child(UiSkin.title("Equipment", 17))
		inspect_line(copy, "Combat XP  %d" % entry.get("xp", 0))
		for gear in game.slot.gear:
			if gear.id in entry.get("equipped", {}).values():
				inspect_line(copy, gear_display_name(gear))
		button_on(copy, "Manage equipment", companion_equipment.bind(id))
	var wallet_column := VBoxContainer.new()
	wallet_column.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	footer.add_child(wallet_column)
	footer.move_child(wallet_column, 0)
	if not hired:
		coin_line(wallet_column, "Hire cost", Economy.RECRUIT)
	coin_line(wallet_column, "Wallet", game.slot.bronze)
	var problem := "" if hired else contract_problem(id)
	if not problem.is_empty():
		inspect_line(copy, problem, UiSkin.BAD)
		message_in_panel(problem)
	button_on(footer, "End contract" if hired else "Hire",
		confirm_contract.bind(id, job, hired, from_party), problem.is_empty(), not hired)
	option("Back", return_to)

func contract_problem(id: String) -> String:
	if not game.combat.contract(game.slot, id).is_empty():
		return "Already under contract."
	if game.slot.bronze < Economy.RECRUIT:
		return "Insufficient funds for this contract."
	return ""

func companion_equipment(id: String) -> void:
	var entry: Dictionary = game.combat.contract(game.slot, id)
	if entry.is_empty():
		return
	open_panel(id + " · Equipment", 850, 484)
	var deck := grid()
	for gear in game.slot.gear:
		var worn: bool = gear.id in entry.get("equipped", {}).values()
		if not worn and (gear["class"] != entry["class"] or gear.required > game.slot.level or gear.id in game.slot.equipped.values() or MarketRules.companion_equipped(game.slot, gear.id)):
			continue
		tile(deck, gear_display_name(gear), Art.gear_art(gear), "Unequip" if worn else "Equip",
			toggle_companion_gear.bind(id, gear.id), true, UiSkin.RARITY[gear.rarity], worn)
	if not deck.get_child_count():
		info("No compatible equipment is available in the pack.")
	option("Back", contract_details.bind(id, true))

func toggle_companion_gear(id: String, gear_id: String) -> void:
	var next: Dictionary = game.slot.duplicate(true)
	var member: Dictionary = game.combat.contract(next, id)
	if not next.raid.is_empty() or member.is_empty():
		return
	if not member.has("equipped"):
		member.equipped = {}
	for gear in next.gear:
		if gear.id != gear_id:
			continue
		if member.equipped.get(gear.slot) == gear_id:
			member.equipped.erase(gear.slot)
		elif gear["class"] == member["class"] and gear.required <= next.level and gear_id not in next.equipped.values() and not MarketRules.companion_equipped(next, gear_id):
			member.equipped[gear.slot] = gear_id
		else:
			return
		if game.commit(next):
			companion_equipment(id)
		return

func confirm_contract(id: String, job: String, dismiss: bool, from_party: bool) -> void:
	var copy := "%s will leave the roster and can be hired again." % id if dismiss else "Hire %s for the expedition roster?" % id
	show_confirmation("End contract?" if dismiss else "Hire adventurer?", copy,
		"End contract" if dismiss else "Confirm hire", change_contract.bind(id, job, dismiss, from_party),
		"" if dismiss else contract_problem(id), CLASS_ICONS[job], -1 if dismiss else Economy.RECRUIT)

func change_contract(id: String, job: String, dismiss: bool, from_party: bool = false) -> void:
	if not game.slot.raid.is_empty() or not recruit_catalog.has(id) or recruit_catalog[id] != job:
		return
	var next: Dictionary = game.slot.duplicate(true)
	var found: Dictionary = game.combat.contract(next, id)
	if dismiss:
		if found.is_empty():
			return
		next.contracts.erase(found)
	else:
		var problem := contract_problem(id)
		if not problem.is_empty() or not Rules.spend(next, Economy.RECRUIT):
			message_in_panel(problem)
			return
		Achievements.add(next, "hires")
		next.contracts.append({"id": id, "class": job, "hp": Rules.max_hp(next), "down": 0.0})
		if next.party_assignments[Expeditions.MAIN].size() < Expeditions.PARTY_SIZE - 1:
			Expeditions.assign(next, id, Expeditions.MAIN)
	if game.commit(next):
		if from_party:
			party_management()
		else:
			contracts()
		message_in_panel("%s’s contract ended." % id if dismiss else "%s joined your roster." % id)
	else:
		message_in_panel(game.message)

func guild_classes() -> void:
	open_panel("Change class", 768, 422)
	info("Changing class refunds allocated attribute points.")
	coin_line(rows, "Class change fee", Economy.CHANGE_CLASS)
	var deck := grid()
	for job in game.content.classes:
		tile(deck, job, job, "Current class" if job == game.slot["class"] else "", change_class.bind(job),
			job != game.slot["class"], UiSkin.LINE, job == game.slot["class"], true)
	option("Back", service)

func change_class(job: String) -> void:
	var next: Dictionary = game.slot.duplicate(true)
	if not Rules.spend(next, Economy.CHANGE_CLASS):
		message_in_panel("Insufficient funds.")
		return
	next["class"] = job
	next.equipped.clear()
	refund(next)
	if game.commit(next):
		service()

func reset_attributes(in_profile: bool = false) -> void:
	var allocated := 0
	for points in game.slot.attributes.values():
		allocated += int(points)
	var description := "Return %d allocated points for redistribution." % allocated
	show_confirmation("Reset attributes", description, "Confirm reset", finish_attribute_reset.bind(in_profile),
		"" if game.slot.bronze >= Economy.RESET_ATTRIBUTES else "Your wallet does not cover the reset.", "sliders", Economy.RESET_ATTRIBUTES)

func finish_attribute_reset(in_profile: bool = false) -> void:
	if game.world != "Interior" or game.building != 4 or not game.slot.raid.is_empty():
		return
	var next: Dictionary = game.slot.duplicate(true)
	if not Rules.spend(next, Economy.RESET_ATTRIBUTES):
		message_in_panel("Your wallet does not cover the reset.")
		return
	refund(next)
	if game.commit(next):
		if in_profile:
			pending.clear()
			character_profile()
		else:
			service()
		message_in_panel("Attributes reset. %d points available." % game.slot.points)
	else:
		message_in_panel(game.message)

func standalone_confirmation(title_text: String, description: String, action_text: String,
		action: Callable, icon: String, problem: String = "") -> void:
	open_panel(title_text, 570, 260)
	dialog_copy(rows, icon, description, problem)
	option("Cancel", close_panel)
	button_on(footer, action_text, action, problem.is_empty(), true)

func dialog_copy(parent: Container, icon: String, description: String, problem: String) -> void:
	var line := HBoxContainer.new()
	line.mouse_filter = Control.MOUSE_FILTER_PASS
	line.add_theme_constant_override("separation", 16)
	parent.add_child(line)
	var face := PanelContainer.new()
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	face.add_theme_stylebox_override("panel", UiSkin.inset(UiSkin.RECESSED, UiSkin.LINE, 7))
	face.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	face.add_child(UiSkin.image(Art.icon(icon), 64, 68))
	line.add_child(face)
	var description_column := VBoxContainer.new()
	description_column.mouse_filter = Control.MOUSE_FILTER_PASS
	description_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	description_column.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(description_column)
	inspect_line(description_column, description, UiSkin.TEXT)
	if not problem.is_empty():
		inspect_line(description_column, problem, UiSkin.BAD)

func open_dialog(title_text: String) -> VBoxContainer:
	if is_instance_valid(confirmation) or not is_instance_valid(panel):
		return null
	release_touch()
	panel.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	panel.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	confirmation = ColorRect.new()
	confirmation.color = Color(0.04, 0.04, 0.06, 0.72)
	confirmation.mouse_filter = Control.MOUSE_FILTER_STOP
	confirmation.mouse_force_pass_scroll_events = false
	root.add_child(confirmation)
	confirmation.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.position = view_safe.position
	center.size = view_safe.size
	confirmation.add_child(center)
	var dialog := PanelContainer.new()
	dialog.custom_minimum_size.x = minf(530.0, view_safe.size.x - 36.0)
	dialog.draw.connect(func(): UiSkin.corners(dialog))
	center.add_child(dialog)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	dialog.add_child(column)
	column.add_child(UiSkin.title(title_text, 25))
	column.add_child(HSeparator.new())
	return column

func dialog_actions(parent: VBoxContainer) -> HBoxContainer:
	var buttons_row := HBoxContainer.new()
	buttons_row.alignment = BoxContainer.ALIGNMENT_END
	parent.add_child(buttons_row)
	return buttons_row

func show_confirmation(title_text: String, description: String, action_text: String, action: Callable,
		problem: String = "", icon: String = "shield", amount: int = -1) -> void:
	var column := open_dialog(title_text)
	if column == null:
		return
	dialog_copy(column, icon, description, problem)
	if amount >= 0:
		coin_line(column, "Amount", amount)
	var buttons_row := dialog_actions(column)
	var cancel := button_on(buttons_row, "Cancel", dismiss_confirmation)
	var owner := confirmation
	button_on(buttons_row, action_text, func():
		if confirmation == owner and dismiss_confirmation():
			action.call(), problem.is_empty(), true)
	cancel.grab_focus()

func dismiss_confirmation() -> bool:
	if not is_instance_valid(confirmation):
		return false
	confirmation.hide()
	confirmation.queue_free()
	confirmation = null
	if is_instance_valid(panel):
		panel.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_INHERITED
		panel.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	return true

func refund(next: Dictionary) -> void:
	var maximum := Rules.max_hp(next)
	for key in next.attributes:
		next.points += next.attributes[key]
	next.attributes.clear()
	var ratio := Rules.max_hp(next) / maximum
	next.hp *= ratio
	for entry in next.contracts:
		entry.hp *= ratio

func guild_tabs() -> void:
	var tabs := top_row()
	for tab in ["Available", "Active", "Achievements", "Sell Loot"]:
		var button := button_on(tabs, tab, open_quest_tab.bind(tab), true, tab == quest_tab)
		button.icon = Art.icon({"Available": "sword", "Active": "book", "Achievements": "crown", "Sell Loot": "coin"}[tab])
		button.add_theme_constant_override("icon_max_width", 19)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tabs.add_child(spacer)
	tabs.add_child(currency_row(game.slot.bronze, 14, 17))

func quests() -> void:
	if quest_tab == "Sell Loot":
		begin_sell(leave_quests)
		return
	open_panel("Adventurers’ Guild", 920, 506)
	guild_tabs()
	if quest_tab == "Achievements":
		option("Back", leave_quests)
		achievement_gallery()
		return
	var active: Array = game.slot.get("quests", []).filter(func(quest): return not quest.claimed)
	var viewing_active := quest_tab == "Active"
	var ids: Array = active.map(func(quest): return quest.id) if viewing_active else GuildRules.offers(game.slot, game.time())
	var summary := UiSkin.label("Active quests: %d / %d  •  %d open" % [
		active.size(), GuildRules.ACTIVE_LIMIT, maxi(0, GuildRules.ACTIVE_LIMIT - active.size())], 14, UiSkin.GOLD)
	footer.add_child(summary)
	footer.move_child(summary, 0)
	if ids.is_empty():
		info("No active quests. Accept one from Available." if viewing_active else
			"No offers in this rotation. Check your active quests or return later.")
		option("Back", leave_quests)
		return
	var split := panel.size.x >= 650.0
	if not ids.has(quest_selected):
		quest_selected = ids.front() if split else ""
		quest_detail_open = false
	if split or not quest_detail_open:
		for id in ids:
			quest_card(id, viewing_active, active.size())
	if quest_selected.is_empty() or (not split and not quest_detail_open):
		option("Back", leave_quests)
		return
	var detail := inspector(QUEST_TITLES[quest_selected], QUEST_ICONS[quest_selected], false, 0.44, 36) if split else rows
	show_quest_detail(detail, footer, quest_selected, viewing_active, active.size())
	option("Back", leave_quests if split else close_quest_detail)

func leave_quests() -> void:
	if quest_tab == "Sell Loot":
		quest_tab = "Available"
	quest_detail_open = false
	service()

func close_quest_detail() -> void:
	quest_detail_open = false
	quest_selected = ""
	quests()

func open_quest_tab(tab: String) -> void:
	if tab == quest_tab:
		return
	if is_instance_valid(scroll):
		scroll.scroll_vertical = 0
	quest_selected = ""
	quest_detail_open = false
	quest_tab = tab
	quests()

func guild_card(parent: Container, label: String, action: Callable, accent: Color = UiSkin.LINE,
		selected: bool = false) -> VBoxContainer:
	var card := Button.new()
	card.mouse_filter = Control.MOUSE_FILTER_PASS
	card.action_mode = BaseButton.ACTION_MODE_BUTTON_RELEASE
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.accessibility_name = label
	card.pressed.connect(click_for.bind(panel, action))
	UiSkin.button_styles(card, accent, selected)
	parent.add_child(card)
	var column := VBoxContainer.new()
	column.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	card.add_child(column)
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	column.offset_left = 11
	column.offset_right = -11
	column.offset_top = 8
	column.offset_bottom = -8
	column.add_theme_constant_override("separation", 3)
	column.minimum_size_changed.connect(func():
		card.custom_minimum_size.y = maxf(48.0, column.get_combined_minimum_size().y + 16.0))
	card.custom_minimum_size.y = column.get_combined_minimum_size().y + 16.0
	return column

func progress_meter(value: int, maximum: int, tone: Color = MOSS) -> ProgressBar:
	var meter := ProgressBar.new()
	meter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	meter.show_percentage = false
	meter.custom_minimum_size.y = 7
	meter.max_value = maximum
	meter.value = clampi(value, 0, maximum)
	meter.add_theme_stylebox_override("background", UiSkin.box(Color("#382f37"), UiSkin.LINE.darkened(0.24), 3))
	meter.add_theme_stylebox_override("fill", UiSkin.box(tone, tone, 3))
	return meter

func select_quest(id: String) -> void:
	quest_selected = id
	quest_detail_open = true
	quests()

func quest_card(id: String, viewing_active: bool, active_count: int) -> void:
	var definition: Array = GuildRules.QUESTS[id]
	var column := guild_card(rows, QUEST_TITLES[id], select_quest.bind(id), UiSkin.GOLD, quest_selected == id)
	var line := HBoxContainer.new()
	column.add_child(line)
	line.add_theme_constant_override("separation", 8)
	line.add_child(UiSkin.image(Art.icon(QUEST_ICONS[id]), 25, 25))
	var copy := UiSkin.title(QUEST_TITLES[id], 17)
	copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(copy)
	line.add_child(currency_row(definition[2], 13, 16))
	inspect_line(column, definition[0], UiSkin.TEXT)
	if viewing_active:
		var value := mini(GuildRules.progress(game.slot, GuildRules.record(game.slot, id)), int(definition[1]))
		var label := "Ready to claim" if value >= definition[1] else "In progress"
		inspect_line(column, "%s  •  %d / %d" % [label, value, definition[1]], UiSkin.GOOD if value >= definition[1] else UiSkin.MUTED)
		column.add_child(progress_meter(value, definition[1]))
	else:
		inspect_line(column, "Quest limit reached" if active_count >= GuildRules.ACTIVE_LIMIT else "Available",
			UiSkin.MUTED if active_count >= GuildRules.ACTIVE_LIMIT else UiSkin.GOOD)

func show_quest_detail(detail: VBoxContainer, actions: Container, id: String, viewing_active: bool,
		active_count: int) -> void:
	var definition: Array = GuildRules.QUESTS[id]
	if detail == rows:
		detail.add_child(UiSkin.title(QUEST_TITLES[id], 19))
	inspect_line(detail, definition[0], UiSkin.TEXT)
	inspect_line(detail, QUEST_CONDITIONS[id])
	coin_line(detail, "Reward", definition[2])
	if viewing_active:
		var value := mini(GuildRules.progress(game.slot, GuildRules.record(game.slot, id)), int(definition[1]))
		var complete: bool = value >= definition[1]
		inspect_line(detail, "%d / %d  •  %s" % [value, definition[1], "Ready to claim" if complete else "In progress"])
		detail.add_child(progress_meter(value, definition[1]))
		button_on(actions, "Abandon", confirm_abandon.bind(id))
		if complete:
			button_on(actions, "Claim", claim_quest.bind(id), true, true)
	else:
		var room := active_count < GuildRules.ACTIVE_LIMIT
		if not room:
			inspect_line(detail, "All three quest slots are in use.", UiSkin.BAD)
			button_on(actions, "View active", open_quest_tab.bind("Active"))
		button_on(actions, "Accept", accept_quest.bind(id), room, true)

func coin_line(parent: Container, caption: String, amount: int) -> void:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 9)
	parent.add_child(line)
	line.add_child(UiSkin.label(caption, 14, UiSkin.GOLD))
	line.add_child(currency_row(amount, 14, 18))

func guild_filters(options: Array, selected: String, on_change: Callable, icons: Dictionary = {}) -> void:
	var header := top_row()
	var strip := ScrollContainer.new()
	strip.mouse_filter = Control.MOUSE_FILTER_PASS
	strip.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	strip.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	strip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	strip.scroll_deadzone = 12
	strip.follow_focus = true
	header.add_child(strip)
	var chips := HBoxContainer.new()
	chips.mouse_filter = Control.MOUSE_FILTER_PASS
	chips.add_theme_constant_override("separation", 5)
	strip.add_child(chips)
	var current: Button
	for filter in options:
		var button := button_on(chips, filter, on_change.bind(filter), true, filter == selected)
		button.add_theme_font_size_override("font_size", 14)
		button.custom_minimum_size.x = 54
		if icons.has(filter):
			button.icon = Art.icon(icons[filter])
			button.add_theme_constant_override("icon_max_width", 16)
		if filter == selected:
			current = button
	if is_instance_valid(current):
		strip.ensure_control_visible.call_deferred(current)

func achievement_gallery() -> void:
	var overview := top_row()
	overview.add_child(UiSkin.image(Art.icon("crown"), 27, 27))
	var count: int = Achievements.ENTRIES.filter(func(entry): return entry[0] in game.slot.achievements).size()
	var total: int = Achievements.ENTRIES.size()
	overview.add_child(UiSkin.label("Earned %d / %d (%d%%)" % [count, total, floori(100.0 * count / total)], 16, UiSkin.GOLD))
	var meter := progress_meter(count, total)
	meter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	meter.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	overview.add_child(meter)
	var groups := Achievements.gallery_groups()
	for category in Achievements.CATEGORIES:
		var header := HBoxContainer.new()
		header.add_child(UiSkin.image(Art.icon(Achievements.CATEGORIES[category]), 23, 23))
		var entries: Array = Achievements.ENTRIES.filter(func(entry): return entry[2] == category)
		var earned: int = entries.filter(func(entry): return entry[0] in game.slot.achievements).size()
		header.add_child(UiSkin.title("%s   %d / %d" % [category, earned, entries.size()], 17))
		rows.add_child(header)
		var deck := GridContainer.new()
		deck.mouse_filter = Control.MOUSE_FILTER_PASS
		deck.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		deck.add_theme_constant_override("h_separation", 12)
		deck.add_theme_constant_override("v_separation", 12)
		rows.add_child(deck)
		deck.resized.connect(func(): deck.columns = clampi(floori((deck.size.x + 12.0) / 250.0), 1, 3))
		deck.columns = clampi(floori((panel.size.x - 38.0) / 250.0), 1, 3)
		for group in groups:
			if group.members.front()[2] == category:
				achievement_card(deck, group)

func achievement_status(entry: Array) -> String:
	if Achievements.claimed(game.slot, entry[0]):
		return "Claimed"
	if entry[0] in game.slot.achievements:
		return "Earned · Unclaimed"
	return "In progress" if Achievements.progress(game.slot, entry) > 0 else "Not started"

func achievement_card(deck: GridContainer, group: Dictionary) -> void:
	var members: Array = group.members
	var grouped := members.size() > 1
	var outstanding: Array = members.filter(func(member):
		return member[0] in game.slot.achievements and not Achievements.claimed(game.slot, member[0]))
	var entry: Array = outstanding.front() if not outstanding.is_empty() else Achievements.next_tier(members, game.slot.achievements)
	var status_text := achievement_status(entry)
	var earned: bool = entry[0] in game.slot.achievements
	var name_text: String = "%s, %s" % [entry[1], status_text]
	if grouped:
		name_text += ", view all tiers"
	var column := guild_card(deck, name_text, achievement_detail.bind(group), UiSkin.GOOD if earned else UiSkin.LINE)
	var card: Button = column.get_parent()
	card.custom_minimum_size.x = 208
	var header := HBoxContainer.new()
	column.add_child(header)
	header.add_child(UiSkin.image(Art.icon(group.icon), 23, 25))
	var heading := UiSkin.title(entry[1], 16)
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	header.add_child(heading)
	if earned:
		header.add_child(UiSkin.image(Art.icon("achievement_earned"), 16, 16))
	if grouped:
		header.add_child(UiSkin.label("›", 20, UiSkin.GOLD))
	inspect_line(column, entry[3], UiSkin.TEXT)
	var value := Achievements.progress(game.slot, entry)
	achievement_progress_line(column, entry, value, status_text, earned)
	column.add_child(progress_meter(value, entry[6]))
	if grouped:
		inspect_line(column, achievement_tier_summary(members), UiSkin.GOOD if earned else UiSkin.GOLD)

func achievement_tier_summary(members: Array) -> String:
	var count := members.filter(func(member): return member[0] in game.slot.achievements).size()
	if count == members.size():
		return "All tiers earned  •  %d / %d" % [count, members.size()]
	return "%d / %d tiers earned" % [count, members.size()]

func achievement_progress_line(parent: Container, entry: Array, value: int, status_text: String, earned: bool) -> void:
	var tone: Color = UiSkin.GOOD if earned else UiSkin.MUTED
	if entry[5] != "wallet":
		inspect_line(parent, "%s  ·  %d / %d" % [status_text, mini(value, entry[6]), entry[6]], tone)
		return
	inspect_line(parent, status_text, tone)
	var line := HBoxContainer.new()
	parent.add_child(line)
	line.add_child(currency_row(mini(value, entry[6]), 12, 15))
	line.add_child(UiSkin.label("/", 12))
	line.add_child(currency_row(entry[6], 12, 15))

func achievement_detail(group: Dictionary, gallery_offset: int = -1) -> void:
	var offset := scroll.scroll_vertical if gallery_offset < 0 else gallery_offset
	var members: Array = group.members
	var grouped := members.size() > 1
	open_panel(group.label if grouped else "Achievement Detail", 840, 506)
	var header := top_row()
	header.add_child(UiSkin.image(Art.icon(group.icon), 27, 27))
	header.add_child(UiSkin.label(achievement_tier_summary(members), 16, UiSkin.GOLD))
	for entry in members:
		var sheet := inset_column(rows)
		sheet.add_theme_constant_override("separation", 6)
		var earned: bool = entry[0] in game.slot.achievements
		var frame := HBoxContainer.new()
		frame.add_theme_constant_override("separation", 16)
		sheet.add_child(frame)
		var condition := VBoxContainer.new()
		condition.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		frame.add_child(condition)
		illustrated_line(condition, entry[4], entry[1], entry[3], 28)
		var value := Achievements.progress(game.slot, entry)
		achievement_progress_line(condition, entry, value, achievement_status(entry), earned)
		var payout := VBoxContainer.new()
		payout.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		payout.custom_minimum_size.x = 146
		payout.add_theme_constant_override("separation", 5)
		frame.add_child(payout)
		var reward: Array = Achievements.REWARDS[entry[0]]
		if reward[0] > 0:
			coin_line(payout, "Reward", reward[0])
		if reward[1] > 0:
			inspect_line(payout, "+%d attribute points" % reward[1], UiSkin.GOLD)
		if reward.size() == 4:
			var line := HBoxContainer.new()
			line.add_child(UiSkin.image(Art.icon(Art.item_icon(reward[2])), 18, 18))
			inspect_line(line, "%d × %s" % [reward[3], reward[2]])
			payout.add_child(line)
		if earned and not Achievements.claimed(game.slot, entry[0]):
			button_on(payout, "Claim reward", claim_achievement.bind(entry[0], group, offset), true, true)
		var timestamp: int = game.slot.get("achievement_dates", {}).get(entry[0], 0)
		if timestamp > 0 and earned:
			inspect_line(payout, "Earned " + Time.get_date_string_from_unix_time(timestamp))
		sheet.add_child(progress_meter(value, entry[6]))
	option("Back", func():
		quests()
		restore_scroll(scroll, offset))

func claim_achievement(id: String, group: Dictionary, offset: int) -> void:
	var next: Dictionary = game.slot.duplicate(true)
	if not Achievements.claim(next, id):
		return
	if game.commit(next):
		achievement_detail(group, offset)
		message_in_panel("Reward claimed.")
	else:
		message_in_panel(game.message)

func confirm_abandon(id: String) -> void:
	var active := GuildRules.record(game.slot, id)
	if not active.is_empty() and not active.claimed:
		var consequence := "Progress on this quest will be discarded."
		if id == "Materials":
			consequence = "This removes the quest from your journal. You keep the Goblin Ears in your pack."
		show_confirmation("Abandon quest?", "%s\n\n%s" % [GuildRules.QUESTS[id][0], consequence],
			"Abandon", abandon_quest.bind(id), "", QUEST_ICONS[id])

func accept_quest(id: String) -> void:
	var next: Dictionary = game.slot.duplicate(true)
	if not GuildRules.accept(next, id, game.time()):
		message_in_panel("This quest is unavailable or your journal is full.")
	elif game.commit(next):
		quest_detail_open = false
		quests()
		message_in_panel("Quest accepted.")

func claim_quest(id: String) -> void:
	var next: Dictionary = game.slot.duplicate(true)
	if GuildRules.claim(next, id) and game.commit(next):
		quest_detail_open = false
		quests()
		panel_money("Quest reward claimed", GuildRules.QUESTS[id][2])

func abandon_quest(id: String) -> void:
	var next: Dictionary = game.slot.duplicate(true)
	var active := GuildRules.record(next, id)
	if not active.is_empty() and not active.claimed:
		next.quests.erase(active)
		if game.commit(next):
			quest_detail_open = false
			quests()

func audio_settings(back: Callable) -> void:
	open_panel("Audio & graphics", 640, 445)
	var quality_row := top_row()
	quality_row.add_child(UiSkin.label("Combat graphics", 16))
	dropdown(quality_row, ["Performance", "Balanced", "High"], game.audio.quality, game.audio.set_quality, 188)
	for key in ["Ambience", "Effects"]:
		var column := inset_column(rows)
		var heading := UiSkin.title(key, 17)
		column.add_child(heading)
		var slider := HSlider.new()
		slider.max_value = 1.0
		slider.step = 0.05
		slider.value = game.audio.volume(key)
		slider.custom_minimum_size.y = 46
		heading.text = "%s · %d%%" % [key, roundi(slider.value * 100)]
		slider.value_changed.connect(func(value):
			game.audio.set_volume(key, value)
			heading.text = "%s · %d%%" % [key, roundi(value * 100)])
		column.add_child(slider)
	option("Mute all", func(): game.audio.set_volume("Ambience", 0.0); game.audio.set_volume("Effects", 0.0); audio_settings(back))
	option("Back", back)

func present_boss_alert() -> void:
	if game.world == "Dungeon" and not game.blocked and not game.save_blocked and not game.combat.pending_boss_alert.is_empty():
		show_map()
