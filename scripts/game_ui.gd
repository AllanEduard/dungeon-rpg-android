extends CanvasLayer

const GameplayHud = preload("res://scripts/gameplay_hud.gd")
const GameMenusUi = preload("res://scripts/game_menus_ui.gd")
const PanelNavigation = preload("res://scripts/panel_navigation.gd")
const CharacterProfileUi = preload("res://scripts/character_profile_ui.gd")
const InventoryUi = preload("res://scripts/inventory_ui.gd")
const VillageServicesUi = preload("res://scripts/village_services_ui.gd")
const ExpeditionUi = preload("res://scripts/expedition_ui.gd")

const Startup = preload("res://scenes/startup.tscn")
const UiSkin = preload("res://scripts/ui_skin.gd")
const MOSS := UiSkin.STAMINA
const JOY := GameplayHud.JOY
const COMBAT_LAYOUT := GameplayHud.COMBAT_LAYOUT

const ATTRIBUTES := {
	"ATK": "Attack", "VIT": "Vitality", "AGI": "Agility",
	"INT": "Intelligence", "DEF": "Defense", "LUK": "Luck",
}

var game
var storage_screen := preload("res://scripts/home_storage_ui.gd").new(self)
var merchant_screen := preload("res://scripts/merchant_ui.gd").new(self)
var guild_journal := preload("res://scripts/guild_journal_ui.gd").new(self)

var sale_selection: Dictionary:
	get:
		return merchant_screen.sale_selection

var merchant_selected: String:
	get:
		return merchant_screen.merchant_selected

var merchant_amount: int:
	get:
		return merchant_screen.merchant_amount

var merchant_epoch: int:
	get:
		return merchant_screen.merchant_epoch

var purchase_button: Button:
	get:
		return merchant_screen.purchase_button

var quantity_max: Button:
	get:
		return merchant_screen.quantity_max

var quest_tab: String:
	get:
		return guild_journal.quest_tab
	set(value):
		guild_journal.quest_tab = value

var start_screen: Control
var root: Control

var navigation := PanelNavigation.new(self)
var hud := GameplayHud.new(self)
var menus := GameMenusUi.new(self)
var character := CharacterProfileUi.new(self)
var bag := InventoryUi.new(self)
var village := VillageServicesUi.new(self)
var expedition := ExpeditionUi.new(self)

var wearable_picker = preload("res://scripts/wearable_picker.gd").new()

const CLASS_ICONS := {"Warrior": "guild_combat", "Guardian": "shield", "Assassin": "dagger",
	"Marksman": "bow", "Mage": "staff", "Cleric": "heart"}
const CLASS_ACCENTS := {"Warrior": Color("#e38678"), "Guardian": Color("#96b8cd"), "Assassin": Color("#cb9bd9"),
	"Marksman": Color("#9cc787"), "Mage": Color("#86b8ef"), "Cleric": Color("#e8c072")}
const CLASS_ROLES := {
	"Warrior": "Fights at close range and deals melee damage.",
	"Guardian": "Draws nearby enemies and guards against incoming blows.",
	"Assassin": "Closes gaps quickly and strikes individual targets.",
	"Marksman": "Attacks from a distance with focused or area fire.",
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

var confirmation: ColorRect:
	get:
		return navigation.confirmation

var panel: PanelContainer:
	get:
		return navigation.panel

var backdrop: ColorRect:
	get:
		return navigation.backdrop

var scroll: ScrollContainer:
	get:
		return navigation.scroll

var stack: VBoxContainer:
	get:
		return navigation.stack

var body: HBoxContainer:
	get:
		return navigation.body

var footer: HBoxContainer:
	get:
		return navigation.footer

var feedback: Label:
	get:
		return navigation.feedback

var heading_text: String:
	get:
		return navigation.heading_text

var rows: VBoxContainer:
	get:
		return navigation.rows

var overlay: Control:
	get:
		return hud.overlay

var status: Label:
	get:
		return hud.status

var health_text: Label:
	get:
		return hud.health_text

var hud_money: int:
	get:
		return hud.hud_money

var place_text: Label:
	get:
		return hud.place_text

var portrait: TextureRect:
	get:
		return hud.portrait

var view_safe: Rect2:
	get:
		return hud.view_safe
	set(value):
		hud.view_safe = value

var joy_center: Vector2:
	get:
		return hud.joy_center

var joy_radius: float:
	get:
		return hud.joy_radius

var profile_target: Button:
	get:
		return hud.profile_target

var hotbar: GridContainer:
	get:
		return hud.hotbar

var quick_buttons: Array:
	get:
		return hud.quick_buttons

var total_currency: HBoxContainer:
	get:
		return merchant_screen.total_currency

var recruit_catalog: Dictionary:
	get:
		return village.recruit_catalog

var modal_back: Callable:
	get:
		return navigation.modal_back
	set(value):
		navigation.modal_back = value

var pending: Dictionary:
	get:
		return character.pending

var pending_add: Dictionary:
	get:
		return character.pending_add

var pending_preview: Label:
	get:
		return character.pending_preview

var apply_points: Button:
	get:
		return character.apply_points

var touch: int:
	get:
		return hud.touch

var buttons: Dictionary:
	get:
		return hud.buttons

var shell_title: Label:
	get:
		return navigation.shell_title

var detail_action_row: VBoxContainer:
	get:
		return navigation.detail_action_row

var profile_tab: String:
	get:
		return character.profile_tab

var contract_filter: String:
	get:
		return village.contract_filter

var achievement_toast: PanelContainer:
	get:
		return hud.achievement_toast

var fullscreen_equipment: bool:
	get:
		return navigation.fullscreen_equipment
	set(value):
		navigation.fullscreen_equipment = value

func _init(owner) -> void:
	game = owner

func _ready() -> void:
	root = Control.new()
	root.theme = UiSkin.THEME
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.initialize()
	start_screen = Startup.instantiate()
	start_screen.ui = self
	root.add_child(start_screen)
	start_screen.hide()
	root.resized.connect(hud.layout_hud)
	hud.layout_hud()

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
	hud.layout_hud()

func layout_combat(safe: Rect2) -> void:
	hud.layout_combat(safe)

func _input(event: InputEvent) -> void:
	hud.handle_input(event)

func release_touch() -> void:
	hud.release_touch()

func refresh_combat(job: String) -> void:
	hud.refresh_combat(job)

func refresh() -> void:
	if is_instance_valid(root):
		merchant_screen.merchant_countdown()
		hud.refresh()

func announce_achievements(ids: Array) -> void:
	hud.announce_achievements(ids)

func clear_achievement_toast() -> void:
	hud.clear_achievement_toast()

func close_panel() -> void:
	navigation.close_panel()

func open_panel(heading: String, width: int = 650, height: int = 443, fill_safe: bool = false) -> void:
	navigation.open_panel(heading, width, height, fill_safe)

func fit_panel() -> void:
	navigation.fit_panel()

func restore_scroll(target: ScrollContainer, value: int) -> void:
	navigation.restore_scroll(target, value)

func info(line: String) -> void:
	navigation.info(line)

func message_in_panel(line: String) -> void:
	navigation.message_in_panel(line)

func click(action: Callable) -> void:
	navigation.click(action)

func click_for(owner: PanelContainer, action: Callable) -> void:
	navigation.click_for(owner, action)

func button_on(parent: Container, label: String, action: Callable, enabled: bool = true, active: bool = false) -> Button:
	return navigation.button_on(parent, label, action, enabled, active)

func back() -> bool:
	return navigation.back()

func option(label: String, action: Callable, enabled: bool = true) -> void:
	navigation.option(label, action, enabled)

func grid() -> GridContainer:
	return navigation.grid()

func tile(deck: GridContainer, label: String, icon_id: String, caption: String, action: Callable,
		enabled: bool = true, accent: Color = UiSkin.LINE, selected: bool = false, portrait: bool = false, cost: int = -1) -> Button:
	return navigation.tile(deck, label, icon_id, caption, action, enabled, accent, selected, portrait, cost)

func top_row() -> HBoxContainer:
	return navigation.top_row()

func title() -> void:
	menus.title()

func start_settings() -> void:
	menus.start_settings()

func start_credits() -> void:
	menus.start_credits()

func request_title_quit() -> void:
	menus.request_title_quit()

func confirm_character_deletion(index: int, character: String) -> void:
	menus.confirm_character_deletion(index, character)

func class_picker(slot: int) -> void:
	menus.class_picker(slot)

func confirm_altar() -> void:
	village.confirm_altar()

func dungeon_gate() -> void:
	expedition.dungeon_gate()

func review_descent() -> void:
	expedition.review_descent()

func pause_menu() -> void:
	menus.pause_menu()

func confirm_quit() -> void:
	menus.confirm_quit()

func show_save_retry() -> void:
	menus.show_save_retry()

func show_result(raid_materials: Dictionary = {}) -> void:
	menus.show_result(raid_materials)

func inset_column(parent: Container, fill: Color = UiSkin.RECESSED, width: float = 0.0, margin: float = 12.0) -> VBoxContainer:
	return navigation.inset_column(parent, fill, width, margin)

func illustrated_line(parent: Container, icon: String, heading: String, description: String, extent: float = 40.0) -> void:
	navigation.illustrated_line(parent, icon, heading, description, extent)

func currency_row(bronze: int, point_size: int = 15, extent: float = 19.0) -> HBoxContainer:
	return navigation.currency_row(bronze, point_size, extent)

func fill_currency(row: HBoxContainer, bronze: int, point_size: int, extent: float) -> void:
	navigation.fill_currency(row, bronze, point_size, extent)

func show_map(origin: Callable = Callable()) -> void:
	expedition.show_map(origin)

func inventory() -> void:
	bag.inventory()

func dropdown(parent: Container, labels: Array, selected: String, on_change: Callable, width: int) -> void:
	navigation.dropdown(parent, labels, selected, on_change, width)

func choose_bag_tab(tab: String) -> void:
	bag.choose_bag_tab(tab)

func change_bag_filter(filter: String) -> void:
	bag.change_bag_filter(filter)

func select_bag_item(id: String) -> void:
	bag.select_bag_item(id)

func inspector(title_value: String, icon_id: String = "", portrait: bool = false, width_fraction: float = 0.40,
		art_size: int = 58, fixed_actions: bool = false, accent: Color = UiSkin.GOLD) -> VBoxContainer:
	return navigation.inspector(title_value, icon_id, portrait, width_fraction, art_size, fixed_actions, accent)

func inspect_line(column: Container, value: String, tone: Color = UiSkin.MUTED) -> void:
	navigation.inspect_line(column, value, tone)

func item_description(id: String) -> String:
	return bag.item_description(id)

func open_profile(origin: Callable, tab: String = "Profile") -> void:
	character.open_profile(origin, tab)

func switch_profile_tab(tab: String) -> void:
	character.switch_profile_tab(tab)

func equipped_in(category: String) -> Dictionary:
	return character.equipped_in(category)

func browse_profile_slot(category: String, id: String) -> void:
	character.browse_profile_slot(category, id)

func change_pending(stat: String, amount: int) -> void:
	character.change_pending(stat, amount)

func commit_allocation(origin: PanelContainer) -> void:
	character.commit_allocation(origin)

func gear_short_name(gear: Dictionary) -> String:
	return bag.gear_short_name(gear)

func rarity_name(gear: Dictionary) -> String:
	return bag.rarity_name(gear)

func pick(gear_list: Array, id: String) -> Dictionary:
	return bag.pick(gear_list, id)

func gear_display_name(gear: Dictionary) -> String:
	return bag.gear_display_name(gear)

func gear_details(side: VBoxContainer, gear: Dictionary, context: String, actions: VBoxContainer = null) -> void:
	bag.gear_details(side, gear, context, actions)

func service() -> void:
	village.service()

func open_gear_browser(context: String) -> void:
	village.open_gear_browser(context)

func panel_money(caption: String, amount: int) -> void:
	village.panel_money(caption, amount)

func gear_operation(id: String, operation: String, in_profile: bool = false) -> void:
	village.gear_operation(id, operation, in_profile)

func contracts() -> void:
	village.contracts()

func switch_contract_filter(filter: String) -> void:
	village.switch_contract_filter(filter)

func open_party(origin: Callable = Callable()) -> void:
	expedition.open_party(origin)

func party_management() -> void:
	expedition.party_management()

func party_name_dialog(id: String) -> void:
	expedition.party_name_dialog(id)

func expedition_roster() -> void:
	expedition.expedition_roster()

func assign_adventurer(id: String) -> void:
	expedition.assign_adventurer(id)

func open_contract(id: String, from_party: bool) -> void:
	village.open_contract(id, from_party)

func change_contract(id: String, job: String, dismiss: bool, from_party: bool = false) -> void:
	village.change_contract(id, job, dismiss, from_party)

func reset_attributes(in_profile: bool = false) -> void:
	character.reset_attributes(in_profile)

func dialog_copy(parent: Container, icon: String, description: String, problem: String) -> void:
	navigation.dialog_copy(parent, icon, description, problem)

func open_dialog(title_text: String) -> VBoxContainer:
	return navigation.open_dialog(title_text)

func dialog_actions(parent: VBoxContainer) -> HBoxContainer:
	return navigation.dialog_actions(parent)

func show_confirmation(title_text: String, description: String, action_text: String, action: Callable,
		problem: String = "", icon: String = "shield", amount: int = -1) -> void:
	navigation.show_confirmation(title_text, description, action_text, action, problem, icon, amount)

func dismiss_confirmation() -> bool:
	return navigation.dismiss_confirmation()

func guild_card(parent: Container, label: String, action: Callable, accent: Color = UiSkin.LINE,
		selected: bool = false) -> VBoxContainer:
	return navigation.guild_card(parent, label, action, accent, selected)

func progress_meter(value: int, maximum: int, tone: Color = MOSS) -> ProgressBar:
	return navigation.progress_meter(value, maximum, tone)

func coin_line(parent: Container, caption: String, amount: int) -> void:
	navigation.coin_line(parent, caption, amount)

func audio_settings(back: Callable) -> void:
	menus.audio_settings(back)

func present_boss_alert() -> void:
	expedition.present_boss_alert()

func switch_storage(withdraw: bool) -> void:
	storage_screen.switch_storage(withdraw)

func storage() -> void:
	storage_screen.storage()

func supplies() -> void:
	merchant_screen.supplies()

func gear_offers() -> void:
	merchant_screen.gear_offers()

func select_offer(id: String) -> void:
	merchant_screen.select_offer(id)

func confirm_supply_purchase(id: String, epoch: int, origin: PanelContainer) -> void:
	merchant_screen.confirm_supply_purchase(id, epoch, origin)

func sell() -> void:
	merchant_screen.sell()

func set_sale_bulk(enabled: bool) -> void:
	merchant_screen.set_sale_bulk(enabled)

func select_all_sale() -> void:
	merchant_screen.select_all_sale()

func quests() -> void:
	guild_journal.quests()

func open_quest_tab(tab: String) -> void:
	guild_journal.open_quest_tab(tab)

func confirm_abandon(id: String) -> void:
	guild_journal.confirm_abandon(id)
