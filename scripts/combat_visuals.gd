extends RefCounted

const Art = preload("res://scripts/rpg_art.gd")
const Maze = preload("res://scripts/maze.gd")
const MAX_EFFECTS := 64
const GOLD := Color("#ffc973")
const MINT := Color("#99eb8a")
const ICE := Color("#8fdcfd")
const RED := Color("#ff8770")
const PURPLE := Color("#d4a4fa")
const PAPER := Color("#fff1c6")
const TYPES := {
	"Whirlwind": [0.38, GOLD], "Power Strike": [0.38, GOLD],
	"Taunt": [0.46, RED], "Iron Defense": [0.45, ICE],
	"Shadow Step": [0.34, PURPLE], "Fatal Strike": [0.31, RED],
	"Piercing Arrow": [0.27, MINT], "Arrow Rain": [0.42, GOLD],
	"Fireball": [0.36, Color("#ff9d46")], "Frost Nova": [0.42, ICE],
	"Heal": [0.51, MINT], "Holy Sanctuary": [0.59, GOLD],
	"Melee": [0.24, PAPER], "Bolt": [0.26, ICE], "Arrow": [0.22, PAPER],
	"Enemy arrow": [0.30, GOLD], "Heavy shot": [0.30, Color("#c5a687")], "Venom": [0.31, MINT],
	"Enemy strike": [0.30, RED], "Boss pulse": [0.44, RED],
	"Summoning": [0.55, PURPLE], "Venom burst": [0.48, MINT],
	"Charge": [0.39, RED], "Broken armor": [0.50, GOLD],
	"Damage": [0.59, PAPER], "Critical": [0.74, GOLD], "Blocked": [0.49, ICE],
	"Miss": [0.38, Color("#bfbac7")], "Dodge": [0.26, ICE],
	"Level": [0.94, GOLD], "Chest": [0.68, GOLD], "Loot": [0.82, GOLD]
}

var entries: Array[Dictionary] = []

func emit(kind: String, from: Vector2, target: Vector2, time: float, radius: float,
		value: String, visible: Rect2) -> void:
	if not TYPES.has(kind):
		return
	var footprint := Rect2(from, Vector2.ZERO).expand(target).grow(maxf(24.0, radius))
	if not visible.intersects(footprint, true):
		return
	if entries.size() >= MAX_EFFECTS:
		entries.pop_front()
	entries.append({"kind": kind, "from": from, "at": target, "t": time, "r": radius, "value": value})

func clear() -> void:
	entries.clear()

func render(surface: Node2D, time: float, visible: Rect2, revealed: Dictionary, damage_text: bool) -> void:
	for i in range(entries.size() - 1, -1, -1):
		var event: Dictionary = entries[i]
		var style: Array = TYPES[event.kind]
		var progress: float = (time - event.t) / style[0]
		if progress >= 1.0 or progress < 0.0:
			entries.remove_at(i)
			continue
		if not revealed.has(Maze.tile_at(event.at)) and not revealed.has(Maze.tile_at(event.from)):
			continue
		if not visible.has_point(event.at) and not visible.has_point(event.from):
			continue
		paint(surface, event, progress, style[1], damage_text)

func render_frost_projectiles(surface: Node2D, projectiles: Array[Dictionary], time: float,
		visible: Rect2, revealed: Dictionary) -> void:
	for projectile in projectiles:
		var at: Vector2 = projectile.at
		if not visible.has_point(at) or not revealed.has(Maze.tile_at(at)):
			continue
		var age: float = time - projectile.started
		var direction: Vector2 = at.direction_to(projectile.aim)
		var lift := Vector2(0, -13)
		var crystal := at + lift
		if time < projectile.release:
			var formation := clampf(age / (projectile.release - projectile.started), 0.0, 1.0)
			surface.draw_circle(crystal, 5.0 + formation * 9.0, Color(ICE, formation * 0.20))
			surface.draw_arc(crystal, 8.0 + formation * 6.0, -2.6 + age * 12, 2.0, 16, Color(ICE, 0.75), 1.8)
			sparks(surface, crystal, 8.0 + formation * 9.0, 5, age * 4, ICE)
			draw_crystal(surface, crystal, direction, 9.0 + formation * 16.0)
			continue
		for side in [-1, 1]:
			var lateral: Vector2 = direction.orthogonal() * float(side)
			var tail := crystal - direction * 34
			var middle := crystal - direction * 16 + lateral * (3.0 + sin(time * 31) * 2)
			surface.draw_polyline(PackedVector2Array([tail, middle, crystal]), Color(ICE, 0.40), 2.0)
			for index in 3:
				var mote := crystal - direction * float(12 + index * 7) + lateral * (6.0 + sin(age * 32 + index) * 3.0)
				surface.draw_rect(Rect2(mote.round(), Vector2(2, 2)), Color(ICE, 0.81 - index * 0.19))
		draw_crystal(surface, crystal, direction, 28.0)

func draw_crystal(surface: Node2D, at: Vector2, direction: Vector2, size: float) -> void:
	surface.draw_set_transform(at.round(), direction.angle())
	surface.draw_texture_rect(Art.icon("combat:ice_crystal"), Rect2(Vector2.ONE * -size * 0.5, Vector2.ONE * size), false)
	surface.draw_set_transform(Vector2.ZERO)

func paint(surface: Node2D, event: Dictionary, t: float, color: Color, damage_text: bool) -> void:
	var from: Vector2 = event.from
	var at: Vector2 = event.at
	var fade := Color(color, minf(1.0, 1.38 - t * 1.35))
	var ray := from.direction_to(at)
	if ray == Vector2.ZERO:
		ray = Vector2.RIGHT
	var r: float = event.r
	match event.kind:
		"Whirlwind":
			var spin := TAU * t - PI * 0.5
			surface.draw_arc(at, r * (0.76 + 0.22 * t), spin - 2.1, spin + 1.47, 26, fade, 6.0 - t * 3.0)
			surface.draw_arc(at, r * (0.71 + 0.22 * t), spin - 2.0, spin + 1.31, 24, Color(PAPER, fade.a), 2.3)
			sparks(surface, at, r * (0.48 + t * 0.48), 8, t, fade)
		"Power Strike", "Fatal Strike", "Melee", "Enemy strike":
			var fan := 0.77 if event.kind == "Fatal Strike" else 1.12
			var angle := ray.angle()
			var reach := clampf(from.distance_to(at), 17.0, 61.0)
			surface.draw_arc(from - Vector2(0, 9), reach * (0.93 + t * 0.1), angle - fan + t, angle + fan + t, 18, fade, 5.0 * (1.0 - t) + 1)
			surface.draw_arc(from - Vector2(0, 9), reach * 0.86, angle - fan + t, angle + fan, 13, Color(PAPER, fade.a), 2)
			if event.kind != "Melee" or not event.value.is_empty():
				sparks(surface, at - Vector2(0, 8), 6.0 + t * 17.0, 6, t, fade)
		"Piercing Arrow", "Arrow", "Enemy arrow", "Bolt", "Heavy shot", "Venom", "Fireball":
			var head := from.lerp(at, minf(1.0, t * 2.85)) - Vector2(0, 8)
			var tail := head - ray * (22.0 if event.kind == "Piercing Arrow" else 15.0)
			if t < 0.73:
				surface.draw_line(tail, head, Color(color, fade.a * 0.45), 4.0)
				if event.kind in ["Fireball", "Bolt", "Heavy shot", "Venom"]:
					surface.draw_colored_polygon(PackedVector2Array([head + ray * 5, head + ray.orthogonal() * 5,
						head - ray * 8, head - ray.orthogonal() * 5]), fade)
					surface.draw_rect(Rect2(head.round() - Vector2.ONE * 2, Vector2.ONE * 4), Color(PAPER, fade.a))
				else:
					arrow(surface, head, ray, fade)
			if event.kind == "Fireball" and r > 0.0:
				surface.draw_arc(at, r * (0.55 + 0.45 * t), 0.0, TAU, 32, fade, 3)
				for index in 6:
					var pivot := at + Vector2.from_angle(index * TAU / 6.0 + 0.5) * r * (0.26 + 0.57 * t)
					var height := (27.0 + index % 3 * 6.0) * sin(PI * minf(1.0, t + 0.10))
					shard(surface, pivot, Vector2.UP, height, 7.0, fade)
			elif event.kind == "Venom" or event.value == "impact":
				sparks(surface, at - Vector2(0, 7), 5.0 + t * 12.0, 5, t, fade)
		"Arrow Rain":
			surface.draw_arc(at, r, 0.0, TAU, 32, fade, 2.0)
			for index in 7:
				var point := at + Vector2.from_angle(index * 2.4) * r * (0.21 + 0.093 * index)
				var height := maxf(0.0, 45.0 - (t * 1.5 + index * 0.035) * 45.0)
				arrow(surface, point - Vector2(0, height), Vector2(0.15, 1.0), fade)
				if height < 9.0:
					sparks(surface, point, 8.0, 4, t, fade)
		"Frost Nova":
			var edge := maxf(6.0, r * (0.18 + minf(t * 3.1, 0.82)))
			surface.draw_circle(at, edge, Color(ICE, fade.a * 0.14))
			surface.draw_arc(at, r, 0, TAU, 48, Color(ICE, fade.a * 0.28), 1.2)
			surface.draw_arc(at, edge, 0, TAU, 44, fade, 3.1)
			surface.draw_arc(at, maxf(3.0, edge - 4.0), 0, TAU, 36, Color(PAPER, fade.a * 0.60), 1.35)
			surface.draw_circle(at - Vector2(0, 4), maxf(1.0, 19.0 * (1.0 - t)), Color(ICE, fade.a * 0.34))
			for index in 10:
				var bearing := Vector2.from_angle(index * TAU / 10.0 + 0.14)
				var base := at + bearing * (edge * (0.60 + index % 3 * 0.14))
				var direction := (bearing * 0.57 + Vector2.UP).normalized()
				shard(surface, base, direction, minf(r - at.distance_to(base), (15.0 + index % 3 * 8.0) * (1.0 - t)),
					3.0 + float(index % 2), fade)
			sparks(surface, at, edge * 0.82, 7, t, fade)
		"Taunt", "Boss pulse", "Summoning", "Venom burst", "Broken armor":
			var edge := maxf(r, 14.0) * (0.28 + 0.72 * t)
			surface.draw_arc(at, edge, 0, TAU, 40, fade, 3.0)
			surface.draw_arc(at, edge * 0.72, 0, TAU, 32, Color(color, fade.a * 0.48), 1.4)
			sparks(surface, at, edge, 8, t, fade)
		"Iron Defense":
			shield(surface, at, t * 0.44, fade)
			sparks(surface, at - Vector2(0, 9), 16 + 12 * t, 6, t, fade)
		"Shadow Step", "Dodge", "Charge":
			for i in 5:
				var progress := i / 5.0
				var head := from.lerp(at, progress) + ray.orthogonal() * (i % 3 - 1) * 6
				var tail := head - ray * (10.0 + t * 14.0)
				surface.draw_line(tail - Vector2(0, 10), head - Vector2(0, 10), Color(color, fade.a * (0.3 + progress * 0.7)), 2 + i % 3)
			if event.kind == "Shadow Step":
				sparks(surface, at, 10.0 + 9 * t, 6, t, fade)
		"Heal", "Holy Sanctuary", "Level", "Chest", "Loot":
			var edge := 12.0 + t * maxf(r, 17.0)
			if event.kind in ["Holy Sanctuary", "Level"]:
				surface.draw_arc(at, edge, 0, TAU, 34, fade, 2.0)
				surface.draw_arc(at, edge * 0.79, 0, TAU, 28, fade, 1.1)
			sparks(surface, at - Vector2(0, 12.0 + 21.0 * t), edge * 0.68, 8, t, fade)
			if not event.value.is_empty():
				surface.draw_texture_rect(Art.icon(event.value), Rect2(at - Vector2(9, 26 + 17 * t), Vector2(18, 18)), false, Color(1, 1, 1, fade.a))
		"Damage", "Critical", "Blocked", "Miss":
			if event.kind == "Blocked":
				shield(surface, at, 0.2, fade)
			elif event.kind == "Critical":
				sparks(surface, at - Vector2(0, 12), 8.0 + t * 21.0, 7, t, fade)
			if damage_text and not event.value.is_empty():
				surface.title_at(event.value, at + Vector2(10.0 * t, -21.0 - t * 25.0), fade,
					18 if event.kind == "Critical" else 14)

func arrow(surface: Node2D, head: Vector2, ray: Vector2, color: Color) -> void:
	surface.draw_line(head - ray * 14.0, head, color, 1.8)
	var edge := head - ray * 5
	var wings := ray.orthogonal() * 2.7
	surface.draw_colored_polygon(PackedVector2Array([head + ray * 2, edge + wings, edge - wings]), color)

func shard(surface: Node2D, base: Vector2, aim: Vector2, height: float, width: float, color: Color) -> void:
	var left := aim.orthogonal() * width
	surface.draw_colored_polygon(PackedVector2Array([base - left, base + aim * height, base + left, base - aim * 2.0]), Color(color, color.a * 0.66))
	surface.draw_line(base, base + aim * height * 0.81, Color(PAPER, color.a), 1.0)

func sparks(surface: Node2D, center: Vector2, spread: float, count: int, phase: float, color: Color) -> void:
	for index in count:
		var direction := Vector2.from_angle(index * TAU / count + phase * 1.65)
		var dot := (center + direction * spread * (0.79 + index % 3 * 0.13)).round()
		surface.draw_rect(Rect2(dot, Vector2(2.0 + index % 2, 2)), color)

func shield(surface: Node2D, center: Vector2, phase: float, color: Color) -> void:
	var p := center - Vector2(0, 15)
	var x := 13.0 + phase * 9.0
	var y := 14.0 + phase * 8.0
	var points := PackedVector2Array([p + Vector2(-x, -y * 0.61), p - Vector2(0, y),
		p + Vector2(x, -y * 0.61), p + Vector2(x * 0.87, y * 0.35),
		p + Vector2(0, y), p + Vector2(-x * 0.87, y * 0.35), p + Vector2(-x, -y * 0.61)])
	surface.draw_colored_polygon(points.slice(0, 6), Color(color, color.a * 0.10))
	surface.draw_polyline(points, color, 2.0)
