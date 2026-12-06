extends Node

const SOUNDS := {
	"hit": preload("res://assets/hit.wav"),
	"loot": preload("res://assets/loot.wav"),
	"select": preload("res://assets/select.wav")
}
const VILLAGE := preload("res://assets/village.wav")
const DUNGEON := preload("res://assets/dungeon.wav")

var ambience := AudioStreamPlayer.new()
var effect := AudioStreamPlayer.new()
var config := ConfigFile.new()

var quality := "Balanced"
var damage_text := true

func _ready() -> void:
	config.load("user://audio.cfg")
	quality = config.get_value("graphics", "quality", "Balanced")
	damage_text = config.get_value("graphics", "damage_text", true)
	Engine.max_fps = 30 if quality == "Performance" else 60
	add_child(ambience)
	add_child(effect)
	ambience.finished.connect(ambience.play)
	apply_volumes()
	set_area(false)

func set_area(dungeon: bool) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var track := DUNGEON if dungeon else VILLAGE
	if ambience.stream != track:
		ambience.stream = track
		ambience.play()

func play_sound(id: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	effect.stream = SOUNDS[id]
	effect.play()

func set_quality(value: String) -> void:
	if value not in ["Performance", "Balanced", "High"]:
		return
	quality = value
	Engine.max_fps = 30 if value == "Performance" else 60
	config.set_value("graphics", "quality", value)
	config.save("user://audio.cfg")

func set_damage_text(enabled: bool) -> void:
	damage_text = enabled
	config.set_value("graphics", "damage_text", enabled)
	config.save("user://audio.cfg")

func volume(id: String) -> float:
	return config.get_value("audio", id, 0.65 if id == "Effects" else 0.40)

func set_volume(id: String, value: float) -> void:
	config.set_value("audio", id, value)
	apply_volumes()
	config.save("user://audio.cfg")

func apply_volumes() -> void:
	ambience.volume_db = linear_to_db(maxf(0.00001, volume("Ambience")))
	effect.volume_db = linear_to_db(maxf(0.00001, volume("Effects")))
	ambience.stream_paused = volume("Ambience") == 0.0
