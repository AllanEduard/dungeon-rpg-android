extends Node2D

const CombatVisuals = preload("res://scripts/combat_visuals.gd")
const Rules = preload("res://scripts/rules.gd")
const Art = preload("res://scripts/rpg_art.gd")
const Maze = preload("res://scripts/maze.gd")
const UiSkin = preload("res://scripts/ui_skin.gd")
const MASONRY = preload("res://assets/dungeon_masonry.png")
const VILLAGE = preload("res://assets/village_world.png")
const ROOMS = preload("res://assets/village_interiors.png")
const CHESTS = preload("res://assets/dungeon_chests.png")
const SIGN_NAMES := ["Home", "General Shop", "Blacksmith", "Alchemist", "Guild Hall", "Enchanter"]
const COUNTER_SYMBOLS := ["bed", "coin", "hammer", "potion", "book", "rune"]
const THEMES := [Color("#373b3b"), Color("#39364a"), Color("#4c3d35"), Color("#30404b"), Color("#382f42")]
const INK := Color("#171d25")
const PAPER := Color("#ffe4ad")

var game
var ground := Node2D.new()
var ground_maze: DungeonMaze
var ground_region := Rect2i()
var ground_visible_count := -1
var ground_torches := PackedVector2Array()

func _ready() -> void:
	ground.show_behind_parent = true
	add_child(ground)
	ground.draw.connect(draw_ground)

func refresh_ground() -> void:
	ground.visible = game.world == "Dungeon"
	if not ground.visible:
		return
	var bounds := visibility_bounds()
	var region := Rect2i(Maze.tile_at(bounds.position), Maze.tile_at(bounds.end) - Maze.tile_at(bounds.position) + Vector2i.ONE)
	if game.maze != ground_maze or region != ground_region or game.revealed.size() != ground_visible_count:
		ground_maze = game.maze
		ground_region = region
		ground_visible_count = game.revealed.size()
		ground.queue_redraw()

var counter_icons: Array[Texture2D] = []
var fallen: Array[Dictionary] = []
var effects := CombatVisuals.new()
var equipment_index := {}
var equipment_revision := -1
var equipment_slot := -1
var altar_rune := Art.icon("rune")
var cache_mark := Art.icon("pack")
var feather_art := Art.icon("feather")
var rune_art := Art.icon("rune")
const AURA := Color("#efbf66")
const ARCANE := Color("#86c9fd")
const EMERALD := Color("#7af5b3")
const FLAME := Color("#ff9351")

func _init(owner) -> void:
	game = owner
	for symbol in COUNTER_SYMBOLS:
		counter_icons.append(Art.icon(symbol))

func _draw() -> void:
	match game.world:
		"Village":
			draw_village()
		"Interior":
			draw_interior()
		"Dungeon":
			draw_dungeon()
		_:
			draw_village()
			return
	var player_face: Vector2 = game.facing
	var slot: Dictionary = game.slot
	update_equipment_index(slot)
	var player_pose := motion_frame(Art.WALK, 0.58) if game.walking and not game.blocked and not game.background else motion_frame(Art.IDLE, 1.24)
	if game.world == "Dungeon":
		player_pose = combat_pose(game.combat.player, player_pose)
		if game.combat.player.get("visual_until", 0.0) > game.active_time:
			player_face = game.combat.player.get("face", player_face)
		if not game.combat.casting.is_empty():
			player_pose = Art.animated_frame(Art.CAST, game.combat.cast_fraction() * 0.85)
	actor_sprite(game.pos, slot["class"], player_face, player_pose, 1.0)
	draw_wearables(game.pos, player_face, player_pose, slot.get("equipped", {}), slot["class"], 1.0)
	if game.world == "Dungeon":
		draw_consumable_status(game.pos, game.combat.player, true)
		draw_channel()
		var visible := visibility_bounds()
		effects.render_frost_projectiles(self, game.combat.frost_projectiles, game.active_time, visible, game.revealed)
		effects.render(self, game.active_time, visible, game.revealed)
	elif game.teleport_until > Time.get_ticks_msec():
		var t := clampf((game.teleport_until - Time.get_ticks_msec()) / 420.0, 0.0, 1.0)
		draw_arc(game.pos, 20.0 + 34.0 * (1.0 - t), 0, TAU, 32, Color(ARCANE, t), 4)
		orbit_particles(game.pos, 1.0 - t, 23, ARCANE, 10, t)

func visibility_bounds() -> Rect2:
	var view_size := get_viewport_rect().size
	return Rect2(game.camera.position - view_size * 0.5, view_size).grow(82.0)

func push_fx(kind: String, from: Vector2, target: Vector2, radius: float = 0.0, value: String = "") -> void:
	if game.world == "Dungeon":
		effects.emit(kind, from, target, game.active_time, radius, value, visibility_bounds())

func clear_combat_visuals() -> void:
	effects.clear()
	fallen.clear()

func update_equipment_index(slot: Dictionary) -> void:
	if equipment_revision == slot.revision and equipment_slot == slot.slot:
		return
	equipment_revision = slot.revision
	equipment_slot = slot.slot
	equipment_index.clear()
	for gear in slot.gear:
		equipment_index[gear.id] = Art.gear_art(gear)

func title_at(text: String, position: Vector2, color: Color = PAPER, size: int = 16) -> void:
	var font: Font = UiSkin.THEME.default_font
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	draw_string_outline(font, position - Vector2(width * 0.5, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 5, INK)
	draw_string(font, position - Vector2(width * 0.5, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)

func draw_village() -> void:
	draw_backdrop(Color("#344538"))
	draw_texture_rect(VILLAGE, Rect2(Vector2.ZERO, game.layout.village_size), false)
	for index in game.DOORS.size():
		title_at(SIGN_NAMES[index], game.DOORS[index] + Vector2(0, -43), PAPER, 13)
	title_at("Dungeon", game.GATE - Vector2(0, 90), PAPER, 14)
	var pulse := 0.45 + sin(Time.get_ticks_msec() / 330.0) * 0.2
	var portal: Vector2 = game.GATE - Vector2(0, 18)
	draw_arc(portal, 12.0, PI, TAU, 18, Color(ARCANE, pulse), 2.0)
	draw_arc(portal, 16.0, PI, TAU, 20, Color(ARCANE, pulse * 0.55), 1.0)

func draw_backdrop(color: Color) -> void:
	var extent := get_viewport_rect().size
	var origin: Vector2 = game.camera.position - extent
	draw_rect(Rect2(origin, extent * 2), color)

func draw_interior() -> void:
	draw_backdrop(Color("#252629"))
	var index: int = game.building
	var source := Rect2((index % 2) * 480, floori(index / 2.0) * 270, 480, 270)
	draw_texture_rect_region(ROOMS, Rect2(0, 0, 960, 540), source)
	var counter: Rect2 = game.layout.counters[index]
	actor_sprite(Vector2(counter.get_center().x, counter.position.y - 3), Art.NPC_KEYS[index], Vector2.DOWN, motion_frame(Art.IDLE, 1.5), 1.05)
	var surfaces := [Color("#986e4e"), Color("#8e6950"), Color("#666063"), Color("#68574b"), Color("#835941"), Color("#625171")]
	var surface: Color = surfaces[index]
	draw_rect(counter, surface.darkened(0.60))
	draw_rect(Rect2(counter.position + Vector2(2, 2), counter.size - Vector2(4, 9)), surface)
	draw_rect(Rect2(counter.position + Vector2(2, 3), Vector2(counter.size.x - 4, 3)), surface.lightened(0.26))
	for panel_x in range(7, int(counter.size.x) - 10, 21):
		draw_rect(Rect2(counter.position + Vector2(panel_x, 10), Vector2(16, counter.size.y - 15)), surface.darkened(0.24))
		draw_rect(Rect2(counter.position + Vector2(panel_x + 4, 13), Vector2(5, 2)), Color("#cca66c"))
	draw_texture_rect(counter_icons[index],
		Rect2(counter.position + Vector2(10, 1), Vector2(22, 22)), false)

func chest_sprite(at: Vector2, opened: bool) -> void:
	draw_texture_rect_region(CHESTS, Rect2(at - Vector2(18, 13), Vector2(36, 17)),
		Rect2(32 if opened else 0, 0, 32, 15))

func draw_encounter() -> void:
	var encounter = game.encounter
	if encounter.kind.is_empty() or not game.revealed.has(Maze.tile_at(encounter.position)):
		return
	var at: Vector2 = encounter.position.round()
	var claimed: bool = encounter.claimed()
	match encounter.kind:
		"Guarded Treasure":
			chest_sprite(at, claimed)
			if not claimed and encounter.guarded():
				draw_rect(Rect2(at + Vector2(-4, -8), Vector2(8, 7)), Color("#d69c66"))
				draw_rect(Rect2(at + Vector2(-1, -6), Vector2(2, 4)), Color("#563a35"))
		"Cursed Altar":
			draw_rect(Rect2(at + Vector2(-15, 2), Vector2(30, 7)), Color("#24212c"))
			draw_rect(Rect2(at + Vector2(-11, -11), Vector2(22, 16)), Color("#51435d"))
			draw_rect(Rect2(at + Vector2(-13, -12), Vector2(26, 4)), Color("#9872a5"))
			draw_texture_rect(altar_rune, Rect2(at + Vector2(-11, -25), Vector2(22, 22)),
				false, Color("#687079") if claimed else Color("#e0a3ec"))
		_:
			draw_rect(Rect2(at + Vector2(-16, -11), Vector2(32, 20)), Color("#282825"))
			draw_rect(Rect2(at + Vector2(-14, -9), Vector2(28, 15)), Color("#806346") if not claimed else Color("#544537"))
			for side in [-1, 1]:
				draw_rect(Rect2(at + Vector2(side * 10 - 1, -9), Vector2(3, 15)), Color("#ab8966"))
			if not claimed:
				draw_texture_rect(cache_mark, Rect2(at + Vector2(-7, -13), Vector2(14, 14)), false, Color("#d1ddb0"))

func draw_ground() -> void:
	if game.world != "Dungeon" or game.maze == null:
		return
	var floor_index: int = game.slot.raid.floor
	var base: Color = THEMES[floor_index]
	var visible_world := visibility_bounds()
	ground_torches.clear()
	for y in range(ground_region.position.y, ground_region.end.y):
		for x in range(ground_region.position.x, ground_region.end.x):
			var tile := Vector2i(x, y)
			if not game.revealed.has(tile):
				continue
			var position := Vector2(tile) * Maze.TILE
			var arena_tile: bool = game.maze.arena.has_point(tile)
			var stone := base.lerp(Color("#573f48"), 0.52) if arena_tile else base
			var pattern := absi(x * 13 + y * 31) % 8
			ground.draw_texture_rect_region(MASONRY, Rect2(position, Vector2.ONE * Maze.TILE),
				Rect2(pattern * 32, floor_index * 32, 32, 32), Color("#e0b6aa") if arena_tile else Color.WHITE)
			if not game.maze.open.has(tile + Vector2i.UP):
				ground.draw_rect(Rect2(position, Vector2(32, 8)), base.darkened(0.28))
				ground.draw_rect(Rect2(position, Vector2(31, 4)), base.lightened(0.23))
				ground.draw_line(position + Vector2(1, 1), position + Vector2(29, 1), base.lightened(0.36))
			if not game.maze.open.has(tile + Vector2i.LEFT):
				ground.draw_rect(Rect2(position, Vector2(4, 32)), base.darkened(0.35))
			if absi(x * 31 + y * 53) % 19 == 0:
				ground.draw_rect(Rect2(position + Vector2(10, 12), Vector2(13, 5)), stone.lightened(0.18))
			if absi(x * 17 + y * 11) % (13 if arena_tile else 23) == 0 and not game.maze.open.has(tile + Vector2i.UP):
				ground_torches.append(position + Vector2(16, 10))
	for pillar in game.maze.pillars:
		if not visible_world.has_point(Maze.center_at(pillar)):
			continue
		if game.revealed.has(pillar + Vector2i.LEFT) or game.revealed.has(pillar + Vector2i.RIGHT):
			var foot := Maze.center_at(pillar)
			ground.draw_rect(Rect2(foot - Vector2(14, 30), Vector2(28, 43)), Color("#241e25"))
			ground.draw_rect(Rect2(foot - Vector2(10, 29), Vector2(20, 34)), base.lightened(0.33))
			ground.draw_rect(Rect2(foot - Vector2(11, 30), Vector2(22, 7)), base.lightened(0.50))
			ground_torches.append(foot + Vector2(0, -18))

func draw_dungeon() -> void:
	var floor_index: int = game.slot.raid.floor
	var visible_world := visibility_bounds()
	for torch in ground_torches:
		draw_torch(torch)
	for chest in game.chests:
		if visible_world.has_point(chest) and game.revealed.has(Maze.tile_at(chest)):
			chest_sprite(chest, false)
	for chest in game.opened_chests:
		if visible_world.has_point(chest) and game.revealed.has(Maze.tile_at(chest)):
			chest_sprite(chest, true)
	draw_encounter()
	if game.slot.raid.cleared:
		var stairs := Maze.center_at(game.maze.stairs)
		for index in range(5):
			draw_rect(Rect2(stairs + Vector2(-14, index * 5 - 12), Vector2(28, 4)), PAPER.darkened(index * 0.15))
		title_at("Dungeon exit" if floor_index == 4 else "Stairs", stairs + Vector2(0, -22))
	for index in range(fallen.size() - 1, -1, -1):
		var body: Dictionary = fallen[index]
		var age: float = game.active_time - body.time
		if age < 0.0 or age >= 0.62 or body.floor != floor_index:
			fallen.remove_at(index)
		elif game.revealed.has(Maze.tile_at(body.pos)):
			actor_sprite(body.pos, body.species, body.face, Art.animated_frame(Art.DEATH, age / 0.56),
				1.4 if body.boss else 0.9, Color(1, 1, 1, clampf(1.7 - age * 2.7, 0.0, 1.0)))
	for enemy in game.enemies:
		if not visible_world.has_point(enemy.pos) or not game.revealed.has(Maze.tile_at(enemy.pos)):
			continue
		if enemy.wind > game.active_time:
			draw_telegraph(enemy)
		monster(enemy)
	for entry in game.slot.contracts:
		var actor: Dictionary = game.combat.party.get(entry.id, {})
		if actor.is_empty() or not visible_world.has_point(actor.pos) or not game.revealed.has(Maze.tile_at(actor.pos)):
			continue
		var sprite_id: String = entry.id if Art.COMPANION_ROWS.has(entry.id) else "ally_" + entry["class"]
		var face: Vector2 = actor.get("face", Vector2.DOWN)
		var pose := motion_frame(Art.DOWN, 1.36) if entry.down > 0.0 else combat_pose(actor)
		actor_sprite(actor.pos, sprite_id, face, pose, 0.96)
		draw_wearables(actor.pos, face, pose, entry.get("equipped", {}), entry["class"], 0.96)
		var bar := Rect2(actor.pos + Vector2(-11, 12), Vector2(22, 3))
		draw_rect(bar, INK)
		var amount: float = game.combat.shown_hp(actor, entry.hp) / Rules.max_hp(game.slot)
		draw_rect(Rect2(bar.position, Vector2(22.0 * amount, 3)), Color("#86a77f"))
		draw_consumable_status(actor.pos, actor, false)
		if entry.down > 0.0:
			title_at("%ds" % ceili(entry.down), actor.pos + Vector2(0, -22), PAPER, 13)
	var wave_age: float = game.active_time - game.combat.recovery_wave
	if wave_age >= 0.0 and wave_age < 0.9:
		var radius := 18.0 + wave_age * 127.0
		draw_arc(game.pos, radius, 0.0, TAU, 38, Color(EMERALD, (1.0 - wave_age / 0.9) * 0.66), 3.0)
		draw_arc(game.pos, radius * 0.88, 0.0, TAU, 30, Color(AURA, (1.0 - wave_age / 0.9) * 0.55), 1.0)

func draw_telegraph(enemy: Dictionary) -> void:
	var radius: float = game.combat.strike_radius(enemy)
	var duration: float = enemy.get("wind_duration", 0.45)
	var progress := 1.0 - clampf((enemy.wind - game.active_time) / duration, 0.0, 1.0)
	var color := Color("#f58b58")
	if enemy.boss:
		color = [Color("#ffb269"), Color("#b6df77"), Color("#ff836e"), Color("#f5b974"), Color("#e0a3fa")][game.slot.raid.floor]
	draw_circle(enemy.aim, radius, Color(color, 0.13 + progress * 0.12))
	draw_arc(enemy.aim, radius, 0, TAU, 28, Color(color, 0.66), 2.0)
	draw_arc(enemy.aim, radius, -PI / 2, -PI / 2 + TAU * progress, 28, color, 3.0)
	if enemy.ranged:
		draw_line(enemy.pos - Vector2(0, 9), enemy.aim, Color(color, 0.40), 2.0)

func draw_torch(point: Vector2) -> void:
	draw_rect(Rect2(point + Vector2(-3, -2), Vector2(6, 9)), Color("#754936"))
	if game.audio.quality == "Performance":
		draw_rect(Rect2(point - Vector2(3, 8), Vector2(6, 10)), FLAME)
		return
	var pulse := sin(game.active_time * 8.0 + point.x) * 2.0
	draw_texture_rect(preload("res://assets/branding/torch-glow.png"), Rect2(point - Vector2(34, 38), Vector2.ONE * (68 + pulse)), false, Color("#ffc07488"))
	draw_circle(point - Vector2(0, 3), 12.0 + pulse, Color("#e57d2e28"))
	draw_colored_polygon(PackedVector2Array([point + Vector2(-5, 1), point + Vector2(0, -11), point + Vector2(5, 0), point + Vector2(1, 4)]), FLAME)
	draw_rect(Rect2(point + Vector2(-2, -4), Vector2(4, 6)), AURA)

func draw_consumable_status(position: Vector2, actor: Dictionary, player_actor: bool) -> void:
	var remaining: float = game.combat.immune_remaining(actor)
	var center := position - Vector2(0, 8)
	if actor.get("guard", 0.0) > game.active_time:
		effects.shield(self, position, 0.0, Color(ARCANE, 0.62))
	if actor.get("dot", 0.0) > game.active_time:
		orbit_particles(center, game.active_time, 10.0, Color("#b1dc72"), 3, 0.64)
	if actor.get("slow", 0.0) > game.active_time:
		draw_arc(position, 13, 0, TAU, 16, Color(ARCANE, 0.44), 1.0)
	if remaining > 0.0:
		draw_arc(center, 22, 0.0, TAU, 22, Color(AURA, 0.72), 2.0)
		if not player_actor:
			title_at("%ds" % ceili(remaining), position - Vector2(0, 34), AURA, 12)
	if actor.get("immune_impact", 0.0) > game.active_time and remaining > 0.0:
		draw_arc(center, 27, 0.0, TAU, 18, Color("#fff0a5bf"), 3.0)
		title_at("Immune", position - Vector2(0, 47), AURA, 13)
	var recovery: Dictionary = actor.get("recovery", {})
	if recovery.is_empty():
		return
	var age: float = game.active_time - recovery.start
	if age >= 0.95:
		return
	var color: Color = {"elixir": AURA, "revive": FLAME, "sanctuary": AURA, "stamina": ARCANE,
		"antidote": Color("#bde29b"), "superior": EMERALD}.get(recovery.effect, EMERALD)
	if recovery.effect in ["large", "medium", "superior", "sanctuary", "elixir"]:
		var range_size := 18.0 + age * (35.0 if recovery.effect in ["large", "elixir"] else 20.0)
		draw_arc(position, range_size, 0.0, TAU, 24, Color(color, (1.0 - age) * 0.74), 2.0)
	orbit_particles(center, age, 11.0 + age * 22.0, color, 7, 1.0 - age)
	var item_icon: String = {"small": "heal_small", "medium": "heal_medium", "large": "heal_large",
		"superior": "heal_superior", "stamina": "stamina", "elixir": "elixir", "antidote": "antidote"}.get(recovery.effect, "")
	if not item_icon.is_empty() and age < 0.42:
		draw_texture_rect(Art.icon(item_icon), Rect2(center - Vector2(6, 14 + age * 22.0), Vector2(12, 12)), false, Color(1, 1, 1, 1.0 - age * 1.3))
	if recovery.effect == "revive" and age < 0.52:
		var wake := center - Vector2(0, 15 + age * 36.0)
		var wing := 15.0 + age * 24.0
		draw_polyline(PackedVector2Array([wake + Vector2(-wing, -8), wake + Vector2(-9, 1), wake + Vector2(0, 8),
			wake + Vector2(9, 1), wake + Vector2(wing, -8)]), Color(FLAME, 1.0 - age), 3.0)
		draw_rect(Rect2(wake - Vector2(2, 8), Vector2(4, 20)), Color(AURA, 1.0 - age))
	if recovery.amount > 0:
		title_at("+%d HP" % recovery.amount, center - Vector2(0, 26 + age * 12.0), Color(color, 1.0 - age * 0.82), 13)

func orbit_particles(center: Vector2, time: float, radius: float, color: Color, count: int, opacity: float) -> void:
	count = maxi(2, count / 3) if game.audio.quality == "Performance" else (maxi(3, count * 2 / 3) if game.audio.quality == "Balanced" else count)
	for index in count:
		var angle := index * TAU / count + time * 2.2
		var position := center + Vector2(cos(angle) * radius, sin(angle) * radius * 0.65 - fmod(time * 31.0 + index * 7, 26))
		draw_rect(Rect2(position.round(), Vector2(2, 3)), Color(color, opacity))

func draw_channel() -> void:
	var id: String = game.combat.casting
	if id.is_empty():
		return
	var progress: float = game.combat.cast_fraction()
	var time: float = game.active_time - game.combat.cast_started
	if id == "Return":
		draw_arc(game.pos, 31 + 4 * progress, 0.0, TAU, 30, Color(ARCANE, 0.38 + 0.54 * progress), 2.0)
		draw_arc(game.pos, 25, -PI / 2, -PI / 2 + TAU * progress, 26, AURA, 3.0)
		draw_texture_rect(rune_art, Rect2(game.pos - Vector2(12, 12), Vector2(24, 24)), false, Color(ARCANE, 0.40 + 0.25 * progress))
		orbit_particles(game.pos, time, 20.0, ARCANE, 9, 0.48 + progress * 0.46)
	elif game.combat.party.has(id):
		var center: Vector2 = game.combat.party[id].pos
		var lift := Vector2(0, -30 - sin(time * 5.0) * 4.0)
		draw_texture_rect(feather_art, Rect2(center + lift - Vector2(13, 13), Vector2(26, 26)), false, AURA.lightened(0.35))
		draw_arc(center, 24, 0.0, TAU, 20, Color(FLAME, 0.7), 2.0)
		orbit_particles(center, time, 21.0, FLAME, 8, 0.75)

func actor_sprite(position: Vector2, id: String, facing: Vector2, pose: int, scale_value: float,
		tint: Color = Color.WHITE, canvas: CanvasItem = null) -> void:
	if canvas == null:
		canvas = self
	var feet := position.round()
	canvas.draw_set_transform(feet, 0.0, Vector2(scale_value, 0.38 * scale_value))
	canvas.draw_circle(Vector2(0, 12), 11.0, Color(0.06, 0.06, 0.08, 0.44 * tint.a))
	canvas.draw_set_transform(Vector2.ZERO)
	var direction := Art.face(facing)
	var deformation: Vector3 = Art.POSE_DEFORM[pose]
	var source := Art.region(id, direction, pose)
	if deformation == Vector3.ZERO:
		canvas.draw_texture_rect_region(Art.actor_atlas(id), Rect2((feet - Vector2(24, 37) * scale_value).round(),
			Vector2.ONE * Art.SIZE * scale_value), source, tint)
		return
	canvas.draw_set_transform_matrix(pose_transform(direction, pose, scale_value, feet))
	canvas.draw_texture_rect_region(Art.actor_atlas(id), Rect2(Vector2(-24, -37), Vector2.ONE * Art.SIZE),
		source, tint)
	canvas.draw_set_transform(Vector2.ZERO)

func pose_transform(direction: int, pose: int, size: float, feet: Vector2 = Vector2.ZERO) -> Transform2D:
	var deformation: Vector3 = Art.POSE_DEFORM[pose]
	var flip := -1.0 if direction == 3 else 1.0
	var squat := (43.0 - deformation.y) / 43.0
	return Transform2D(deg_to_rad(-deformation.z * flip), Vector2.ZERO).scaled(Vector2(size, size * squat)).translated(
		feet + Vector2(deformation.x * flip, (37.0 * squat + deformation.y - 37.0)) * size)

func draw_wearables(position: Vector2, facing: Vector2, pose: int, equipped: Dictionary,
		job: String, size: float, canvas: CanvasItem = null) -> void:
	if canvas == null:
		canvas = self
	if pose in [6, 23, 24]:
		return
	var strike := pose in [3, 13, 14, 15, 16]
	var casting := pose in [4, 17, 18, 19, 20, 22]
	var needs_weapon := (casting or strike) and job in ["Marksman", "Mage", "Cleric"]
	if equipped.is_empty() and not needs_weapon:
		return
	var direction := Art.face(facing)
	var flip := -1.0 if direction == 3 else 1.0
	var side := 1.0 if direction in [1, 3] else 0.0
	var deformation: Vector3 = Art.POSE_DEFORM[pose]
	var angle_offset := deg_to_rad(-deformation.z * flip)
	var extension := (4.0 if strike else 0.0) * flip
	var lean := (2.0 if strike else -2.0 if pose in Art.HIT and pose != 0 else 0.0) * flip
	var step := 2.2 if pose in [1, 9] else -2.2 if pose in [2, 11] else 0.0
	var anchors := {
		"Helmet": Vector2(lean + side * 2.0 * flip, -27),
		"Armor": Vector2(lean, -13),
		"Boots": Vector2(step * 0.35 * flip + lean, 1),
		"Gloves": Vector2(lean + flip * 7.0 + extension, -11.0 - (4.0 if casting else 0.0) + step),
		"Shield": Vector2(lean - flip * (9.5 if not casting else 6.0), -9.0 - (4.0 if casting else 0.0)),
		"Weapon": Vector2(flip * (9.0 + side * 2.0) + lean + extension, -14 - (7.0 if casting else 0.0) + step)
	}
	for key in ["Boots", "Armor", "Helmet", "Gloves", "Shield", "Weapon"]:
		var icon: String = equipment_index.get(equipped.get(key, ""), "")
		if icon.is_empty() and key == "Weapon" and needs_weapon:
			icon = Art.gear_art({"class": job, "slot": "Weapon"})
		if icon.is_empty():
			continue
		var extent: Vector2 = {"Boots": Vector2(15, 8), "Helmet": Vector2(16, 14),
			"Armor": Vector2(19, 15), "Gloves": Vector2(7, 7), "Shield": Vector2(15, 20),
			"Weapon": Vector2(22, 22)}[key]
		var angle := 0.0
		if key == "Weapon" and strike:
			angle = float({13: -62, 14: -18, 3: 26, 15: 68, 16: 82}.get(pose, 0)) * PI / 180.0
		var origin := (pose_transform(direction, pose, size, position) * Vector2(anchors[key])).round()
		canvas.draw_set_transform(origin, angle * flip + angle_offset, Vector2(flip, 1.0))
		canvas.draw_texture_rect(Art.icon(icon), Rect2(extent * size * -0.5, extent * size), false,
			Color(1, 1, 1, 0.72) if direction == 2 else Color.WHITE)
		canvas.draw_set_transform(Vector2.ZERO)

func combat_pose(actor: Dictionary, idle: int = -1) -> int:
	var time: float = game.active_time
	var recovery: Dictionary = actor.get("recovery", {})
	if recovery.get("effect", "") == "revive" and time - recovery.start < 0.58:
		return Art.animated_frame(Art.REVIVE, (time - recovery.start) / 0.58)
	if actor.get("hit_until", 0.0) > time:
		return Art.animated_frame(Art.HIT, 1.0 - (actor.hit_until - time) / 0.20)
	if actor.get("visual_until", 0.0) > time:
		var begin: float = actor.get("visual_started", actor.visual_until - 0.24)
		var phase := (time - begin) / maxf(0.05, actor.visual_until - begin)
		var style: int = actor.get("visual", 3)
		return Art.animated_frame(Art.CAST if style == 4 else Art.GUARD if style == 22 else Art.MELEE, phase)
	if actor.get("walk_until", 0.0) > time:
		return motion_frame(Art.WALK, 0.58)
	return motion_frame(Art.IDLE, 1.24) if idle < 0 else idle

func motion_frame(sequence: Array, duration: float) -> int:
	var ms: float = game.active_time if game.world == "Dungeon" else Time.get_ticks_msec() / 1000.0
	return Art.animated_frame(sequence, fmod(ms, duration) / duration)

func record_fall(enemy: Dictionary) -> void:
	if fallen.size() >= 16:
		fallen.pop_front()
	fallen.append({"pos": enemy.pos, "species": enemy.species, "boss": enemy.boss, "time": game.active_time,
		"face": enemy.get("face", Vector2.DOWN), "floor": game.slot.raid.floor})

func monster(enemy: Dictionary) -> void:
	var p: Vector2 = enemy.pos
	var boss: bool = enemy.boss
	var elite: bool = enemy.get("elite", false) or (not boss and game.combat.multiplier() >= 1.2)
	var size := 1.42 if boss else (1.03 if elite else 0.90)
	var pose := combat_pose(enemy)
	if enemy.wind > game.active_time and pose != 5:
		var phase := 1.0 - clampf((enemy.wind - game.active_time) / enemy.get("wind_duration", 0.45), 0.0, 1.0)
		pose = Art.animated_frame([13, 22, 18] if enemy.ranged or (boss and enemy.pattern % 3 == 0) else [13, 14, 22], phase)
	var tint := Color("#ffd1bb") if pose in [5, 21] else Color.WHITE
	var frosted: bool = enemy.get("slow", 0.0) > game.active_time
	if frosted:
		tint = tint.lerp(Color("#8fd4ff"), 0.52)
	if elite:
		draw_arc(p + Vector2(0, 6), 18, 0.0, TAU, 16, Color("#b383c0bb"), 2.0)
		tint = tint.lerp(Color("#ccb4ec"), 0.24)
	actor_sprite(p, enemy.species, enemy.get("face", Vector2.DOWN), pose, size, tint)
	if enemy.get("taunt_until", 0.0) > game.active_time:
		title_at("!", p - Vector2(0, 43), Color("#ffb281"), 16)
	if frosted:
		draw_arc(p, 13.0 * size, 0.0, TAU, 18, Color(ARCANE, 0.62), 1.5)
		var mark := p - Vector2(7, 48 if not boss else 66)
		draw_texture_rect(Art.icon("combat:frost_nova"), Rect2(mark.round(), Vector2(14, 14)), false)
	var width := 40.0 if boss else 23.0
	var bar_y := 17.0 if boss else 13.0
	draw_rect(Rect2(p + Vector2(-width * 0.5, bar_y), Vector2(width, 4)), INK)
	draw_rect(Rect2(p + Vector2(-width * 0.5, bar_y), Vector2(width * enemy.ratio, 3)), Color("#cd7868"))
	if boss:
		title_at(enemy.species, p - Vector2(0, 51))
