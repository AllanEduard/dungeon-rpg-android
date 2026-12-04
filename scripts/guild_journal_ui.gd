extends RefCounted

const Achievements = preload("res://scripts/achievements.gd")
const AchievementRules = preload("res://scripts/achievement_rules.gd")
const GuildRules = preload("res://scripts/guild.gd")
const UiSkin = preload("res://scripts/ui_skin.gd")
const Art = preload("res://scripts/rpg_art.gd")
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

var ui
var quest_tab := "Available"
var quest_selected := ""
var quest_detail_open := false

func _init(interface) -> void:
	ui = interface

func guild_tabs() -> void:
	var tabs: HBoxContainer = ui.top_row()
	for tab in ["Available", "Active", "Achievements", "Sell Loot"]:
		var button: Button = ui.button_on(tabs, tab, open_quest_tab.bind(tab), true, tab == quest_tab)
		button.icon = Art.icon({"Available": "sword", "Active": "book", "Achievements": "crown", "Sell Loot": "coin"}[tab])
		button.add_theme_constant_override("icon_max_width", 19)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tabs.add_child(spacer)
	tabs.add_child(ui.currency_row(ui.game.slot.bronze, 14, 17))

func enter_tab(tab: String) -> void:
	quest_selected = ""
	quest_detail_open = false
	quest_tab = tab
	quests()

func quests() -> void:
	if quest_tab == "Sell Loot":
		ui.merchant_screen.begin_sell(leave_quests)
		return
	ui.open_panel("Adventurers’ Guild", 920, 506)
	guild_tabs()
	if quest_tab == "Achievements":
		ui.option("Back", leave_quests)
		achievement_gallery()
		return
	var active: Array = ui.game.slot.get("quests", []).filter(func(quest): return not quest.claimed)
	var viewing_active := quest_tab == "Active"
	var ids: Array = active.map(func(quest): return quest.id) if viewing_active else GuildRules.offers(ui.game.slot, ui.game.time())
	var summary := UiSkin.label("Active quests: %d / %d  •  %d open" % [
		active.size(), GuildRules.ACTIVE_LIMIT, maxi(0, GuildRules.ACTIVE_LIMIT - active.size())], 14, UiSkin.GOLD)
	ui.footer.add_child(summary)
	ui.footer.move_child(summary, 0)
	if ids.is_empty():
		ui.info("No active quests. Accept one from Available." if viewing_active else
			"No offers in this rotation. Check your active quests or return later.")
		ui.option("Back", leave_quests)
		return
	var split: bool = ui.panel.size.x >= 650.0
	if not ids.has(quest_selected):
		quest_selected = ids.front() if split else ""
		quest_detail_open = false
	if split or not quest_detail_open:
		for id in ids:
			quest_card(id, viewing_active, active.size())
	if quest_selected.is_empty() or (not split and not quest_detail_open):
		ui.option("Back", leave_quests)
		return
	var detail: VBoxContainer = ui.inspector(QUEST_TITLES[quest_selected], QUEST_ICONS[quest_selected], false, 0.44, 36) if split else ui.rows
	show_quest_detail(detail, ui.footer, quest_selected, viewing_active, active.size())
	ui.option("Back", leave_quests if split else close_quest_detail)

func leave_quests() -> void:
	if quest_tab == "Sell Loot":
		quest_tab = "Available"
	quest_detail_open = false
	ui.service()

func close_quest_detail() -> void:
	quest_detail_open = false
	quest_selected = ""
	quests()

func open_quest_tab(tab: String) -> void:
	if tab == quest_tab:
		return
	if is_instance_valid(ui.scroll):
		ui.scroll.scroll_vertical = 0
	quest_selected = ""
	quest_detail_open = false
	quest_tab = tab
	quests()

func select_quest(id: String) -> void:
	quest_selected = id
	quest_detail_open = true
	quests()

func quest_card(id: String, viewing_active: bool, active_count: int) -> void:
	var definition: Array = GuildRules.QUESTS[id]
	var column: VBoxContainer = ui.guild_card(ui.rows, QUEST_TITLES[id], select_quest.bind(id), UiSkin.GOLD, quest_selected == id)
	var line := HBoxContainer.new()
	column.add_child(line)
	line.add_theme_constant_override("separation", 8)
	line.add_child(UiSkin.image(Art.icon(QUEST_ICONS[id]), 25, 25))
	var copy := UiSkin.title(QUEST_TITLES[id], 17)
	copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(copy)
	line.add_child(ui.currency_row(definition[2], 13, 16))
	ui.inspect_line(column, definition[0], UiSkin.TEXT)
	if viewing_active:
		var value := mini(GuildRules.progress(ui.game.slot, GuildRules.record(ui.game.slot, id)), int(definition[1]))
		var label := "Ready to claim" if value >= definition[1] else "In progress"
		ui.inspect_line(column, "%s  •  %d / %d" % [label, value, definition[1]], UiSkin.GOOD if value >= definition[1] else UiSkin.MUTED)
		column.add_child(ui.progress_meter(value, definition[1]))
	else:
		ui.inspect_line(column, "Quest limit reached" if active_count >= GuildRules.ACTIVE_LIMIT else "Available",
			UiSkin.MUTED if active_count >= GuildRules.ACTIVE_LIMIT else UiSkin.GOOD)

func show_quest_detail(detail: VBoxContainer, actions: Container, id: String, viewing_active: bool,
		active_count: int) -> void:
	var definition: Array = GuildRules.QUESTS[id]
	if detail == ui.rows:
		detail.add_child(UiSkin.title(QUEST_TITLES[id], 19))
	ui.inspect_line(detail, definition[0], UiSkin.TEXT)
	ui.inspect_line(detail, QUEST_CONDITIONS[id])
	ui.coin_line(detail, "Reward", definition[2])
	if viewing_active:
		var value := mini(GuildRules.progress(ui.game.slot, GuildRules.record(ui.game.slot, id)), int(definition[1]))
		var complete: bool = value >= definition[1]
		ui.inspect_line(detail, "%d / %d  •  %s" % [value, definition[1], "Ready to claim" if complete else "In progress"])
		detail.add_child(ui.progress_meter(value, definition[1]))
		ui.button_on(actions, "Abandon", confirm_abandon.bind(id))
		if complete:
			ui.button_on(actions, "Claim", claim_quest.bind(id), true, true)
	else:
		var room := active_count < GuildRules.ACTIVE_LIMIT
		if not room:
			ui.inspect_line(detail, "All three quest slots are in use.", UiSkin.BAD)
			ui.button_on(actions, "View active", open_quest_tab.bind("Active"))
		ui.button_on(actions, "Accept", accept_quest.bind(id), room, true)

func achievement_gallery() -> void:
	var overview: HBoxContainer = ui.top_row()
	overview.add_child(UiSkin.image(Art.icon("crown"), 27, 27))
	var count: int = Achievements.ENTRIES.filter(func(entry): return entry[0] in ui.game.slot.achievements).size()
	var total: int = Achievements.ENTRIES.size()
	overview.add_child(UiSkin.label("Earned %d / %d (%d%%)" % [count, total, floori(100.0 * count / total)], 16, UiSkin.GOLD))
	var meter: ProgressBar = ui.progress_meter(count, total)
	meter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	meter.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	overview.add_child(meter)
	var groups := Achievements.gallery_groups()
	for category in Achievements.CATEGORIES:
		var header := HBoxContainer.new()
		header.add_child(UiSkin.image(Art.icon(Achievements.CATEGORIES[category]), 23, 23))
		var entries: Array = Achievements.ENTRIES.filter(func(entry): return entry[2] == category)
		var earned: int = entries.filter(func(entry): return entry[0] in ui.game.slot.achievements).size()
		header.add_child(UiSkin.title("%s   %d / %d" % [category, earned, entries.size()], 17))
		ui.rows.add_child(header)
		var deck := GridContainer.new()
		deck.mouse_filter = Control.MOUSE_FILTER_PASS
		deck.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		deck.add_theme_constant_override("h_separation", 12)
		deck.add_theme_constant_override("v_separation", 12)
		ui.rows.add_child(deck)
		deck.resized.connect(func(): deck.columns = clampi(floori((deck.size.x + 12.0) / 250.0), 1, 3))
		deck.columns = clampi(floori((ui.panel.size.x - 38.0) / 250.0), 1, 3)
		for group in groups:
			if group.members.front()[2] == category:
				achievement_card(deck, group)

func achievement_status(entry: Array) -> String:
	if AchievementRules.claimed(ui.game.slot, entry[0]):
		return "Claimed"
	if entry[0] in ui.game.slot.achievements:
		return "Earned · Unclaimed"
	return "In progress" if AchievementRules.progress(ui.game.slot, entry) > 0 else "Not started"

func achievement_card(deck: GridContainer, group: Dictionary) -> void:
	var members: Array = group.members
	var grouped := members.size() > 1
	var outstanding: Array = members.filter(func(member):
		return member[0] in ui.game.slot.achievements and not AchievementRules.claimed(ui.game.slot, member[0]))
	var entry: Array = outstanding.front() if not outstanding.is_empty() else AchievementRules.next_tier(members, ui.game.slot.achievements)
	var status_text := achievement_status(entry)
	var earned: bool = entry[0] in ui.game.slot.achievements
	var name_text: String = "%s, %s" % [entry[1], status_text]
	if grouped:
		name_text += ", view all tiers"
	var column: VBoxContainer = ui.guild_card(deck, name_text, achievement_detail.bind(group), UiSkin.GOOD if earned else UiSkin.LINE)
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
	ui.inspect_line(column, entry[3], UiSkin.TEXT)
	var value := AchievementRules.progress(ui.game.slot, entry)
	achievement_progress_line(column, entry, value, status_text, earned)
	column.add_child(ui.progress_meter(value, entry[6]))
	if grouped:
		ui.inspect_line(column, achievement_tier_summary(members), UiSkin.GOOD if earned else UiSkin.GOLD)

func achievement_tier_summary(members: Array) -> String:
	var count := members.filter(func(member): return member[0] in ui.game.slot.achievements).size()
	if count == members.size():
		return "All tiers earned  •  %d / %d" % [count, members.size()]
	return "%d / %d tiers earned" % [count, members.size()]

func achievement_progress_line(parent: Container, entry: Array, value: int, status_text: String, earned: bool) -> void:
	var tone: Color = UiSkin.GOOD if earned else UiSkin.MUTED
	if entry[5] != "wallet":
		ui.inspect_line(parent, "%s  ·  %d / %d" % [status_text, mini(value, entry[6]), entry[6]], tone)
		return
	ui.inspect_line(parent, status_text, tone)
	var line := HBoxContainer.new()
	parent.add_child(line)
	line.add_child(ui.currency_row(mini(value, entry[6]), 12, 15))
	line.add_child(UiSkin.label("/", 12))
	line.add_child(ui.currency_row(entry[6], 12, 15))

func achievement_detail(group: Dictionary, gallery_offset: int = -1) -> void:
	var offset: int = ui.scroll.scroll_vertical if gallery_offset < 0 else gallery_offset
	var members: Array = group.members
	var grouped := members.size() > 1
	ui.open_panel(group.label if grouped else "Achievement Detail", 840, 506)
	var header: HBoxContainer = ui.top_row()
	header.add_child(UiSkin.image(Art.icon(group.icon), 27, 27))
	header.add_child(UiSkin.label(achievement_tier_summary(members), 16, UiSkin.GOLD))
	for entry in members:
		var sheet: VBoxContainer = ui.inset_column(ui.rows)
		sheet.add_theme_constant_override("separation", 6)
		var earned: bool = entry[0] in ui.game.slot.achievements
		var frame := HBoxContainer.new()
		frame.add_theme_constant_override("separation", 16)
		sheet.add_child(frame)
		var condition := VBoxContainer.new()
		condition.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		frame.add_child(condition)
		ui.illustrated_line(condition, entry[4], entry[1], entry[3], 28)
		var value := AchievementRules.progress(ui.game.slot, entry)
		achievement_progress_line(condition, entry, value, achievement_status(entry), earned)
		var payout := VBoxContainer.new()
		payout.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		payout.custom_minimum_size.x = 146
		payout.add_theme_constant_override("separation", 5)
		frame.add_child(payout)
		var reward: Array = Achievements.REWARDS[entry[0]]
		if reward[0] > 0:
			ui.coin_line(payout, "Reward", reward[0])
		if reward[1] > 0:
			ui.inspect_line(payout, "+%d attribute points" % reward[1], UiSkin.GOLD)
		if reward.size() == 4:
			var line := HBoxContainer.new()
			line.add_child(UiSkin.image(Art.icon(Art.item_icon(reward[2])), 18, 18))
			ui.inspect_line(line, "%d × %s" % [reward[3], reward[2]])
			payout.add_child(line)
		if earned and not AchievementRules.claimed(ui.game.slot, entry[0]):
			ui.button_on(payout, "Claim reward", claim_achievement.bind(entry[0], group, offset), true, true)
		var timestamp: int = ui.game.slot.get("achievement_dates", {}).get(entry[0], 0)
		if timestamp > 0 and earned:
			ui.inspect_line(payout, "Earned " + Time.get_date_string_from_unix_time(timestamp))
		sheet.add_child(ui.progress_meter(value, entry[6]))
	ui.option("Back", func():
		quests()
		ui.restore_scroll(ui.scroll, offset))

func claim_achievement(id: String, group: Dictionary, offset: int) -> void:
	var next: Dictionary = ui.game.slot.duplicate(true)
	if not AchievementRules.claim(next, id):
		return
	if ui.game.commit(next):
		achievement_detail(group, offset)
		ui.message_in_panel("Reward claimed.")
	else:
		ui.message_in_panel(ui.game.message)

func confirm_abandon(id: String) -> void:
	var active := GuildRules.record(ui.game.slot, id)
	if not active.is_empty() and not active.claimed:
		var consequence := "Progress on this quest will be discarded."
		if id == "Materials":
			consequence = "This removes the quest from your journal. You keep the Goblin Ears in your pack."
		ui.show_confirmation("Abandon quest?", "%s\n\n%s" % [GuildRules.QUESTS[id][0], consequence],
			"Abandon", abandon_quest.bind(id), "", QUEST_ICONS[id])

func accept_quest(id: String) -> void:
	var next: Dictionary = ui.game.slot.duplicate(true)
	if not GuildRules.accept(next, id, ui.game.time()):
		ui.message_in_panel("This quest is unavailable or your journal is full.")
	elif ui.game.commit(next):
		quest_detail_open = false
		quests()
		ui.message_in_panel("Quest accepted.")

func claim_quest(id: String) -> void:
	var next: Dictionary = ui.game.slot.duplicate(true)
	if GuildRules.claim(next, id) and ui.game.commit(next):
		quest_detail_open = false
		quests()
		ui.panel_money("Quest reward claimed", GuildRules.QUESTS[id][2])

func abandon_quest(id: String) -> void:
	var next: Dictionary = ui.game.slot.duplicate(true)
	var active := GuildRules.record(next, id)
	if not active.is_empty() and not active.claimed:
		next.quests.erase(active)
		if ui.game.commit(next):
			quest_detail_open = false
			quests()
