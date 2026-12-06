class_name SaveStore
extends RefCounted

var directory: String
var write_error := ""

func _init(path: String = "user://slots") -> void:
	directory = path
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(directory))

func read(slot: int) -> Dictionary:
	if slot < 1 or slot > 3 or FileAccess.file_exists(_path(slot) + ".deleted"):
		return {}
	var current := _read_file(_path(slot), slot)
	var backup := _read_file(_path(slot) + ".bak", slot)
	return current if current.get("revision", -1) >= backup.get("revision", -1) else backup

func has_files(slot: int) -> bool:
	var path := _path(slot)
	return not FileAccess.file_exists(path + ".deleted") and (
		FileAccess.file_exists(path) or FileAccess.file_exists(path + ".bak") or FileAccess.file_exists(path + ".tmp"))

func last_played_msec(snapshot: Dictionary) -> int:
	var activity := ConfigFile.new()
	activity.load(directory.path_join("activity.cfg"))
	var key := "%d:%s" % [snapshot.slot, str(snapshot.get("seed", ""))]
	return maxi(snapshot.last_seen * 1000, int(activity.get_value("played", key, 0)))

func record_played(snapshot: Dictionary) -> void:
	var path := directory.path_join("activity.cfg")
	var activity := ConfigFile.new()
	activity.load(path)
	var prefix := "%d:" % snapshot.slot
	if activity.has_section("played"):
		for key in activity.get_section_keys("played"):
			if key.begins_with(prefix):
				activity.erase_section_key("played", key)
	activity.set_value("played", prefix + str(snapshot.get("seed", "")), int(Time.get_unix_time_from_system() * 1000))
	if activity.save(path + ".tmp") == OK:
		DirAccess.rename_absolute(path + ".tmp", path)

func delete(slot: int) -> bool:
	if slot < 1 or slot > 3:
		return false
	var path := _path(slot)
	# Hide every generation together, even if the process ends during cleanup.
	var marker := FileAccess.open(path + ".deleted", FileAccess.WRITE)
	if marker == null:
		return false
	marker.close()
	_remove_generations(path)
	return true

func backup_wearable_migration(snapshot: Dictionary) -> bool:
	var path := _path(snapshot.slot)
	return _archive_migration(snapshot, path, _read_file(path, snapshot.slot), _read_file(path + ".bak", snapshot.slot))

func _archive_migration(snapshot: Dictionary, path: String, current: Dictionary, backup: Dictionary) -> bool:
	var version: int = snapshot.get("wearable_version", 0)
	if version < 1:
		return true
	var source := path if current.get("revision", -1) >= backup.get("revision", -1) else path + ".bak"
	var saved := current if source == path else backup
	if saved.is_empty() or saved.get("wearable_version", 0) >= version:
		return true
	var archive := path + (".pre-tierless" if version >= 2 else ".pre-advancement")
	if FileAccess.file_exists(archive):
		return true
	var staged := archive + ".tmp"
	return DirAccess.copy_absolute(source, staged) == OK and DirAccess.rename_absolute(staged, archive) == OK

func write(snapshot: Dictionary) -> bool:
	write_error = "Save failed. Check storage and retry."
	var slot: int = snapshot.get("slot", 0)
	if slot < 1 or slot > 3:
		return false
	var original := _path(slot)
	var temp := original + ".tmp"
	var marker := original + ".deleted"
	var recreating := FileAccess.file_exists(marker)
	if recreating and not _remove_generations(original):
		return false
	var candidate := snapshot.duplicate()
	candidate.revision += 1
	var payload := var_to_bytes(candidate)
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		return false
	file.store_32(0x42545631)
	file.store_buffer(_digest(payload))
	file.store_buffer(payload)
	file.flush()
	file.close()
	if _read_file(temp, slot).is_empty():
		return false
	var existing := _read_file(original, slot)
	var backup := _read_file(original + ".bak", slot)
	if not _archive_migration(snapshot, original, existing, backup):
		write_error = "Could not back up this save."
		return false
	if not existing.is_empty() and existing.revision >= backup.get("revision", -1):
		if DirAccess.rename_absolute(original, original + ".bak") != OK:
			return false
	if DirAccess.rename_absolute(temp, original) != OK:
		return false
	if recreating and DirAccess.remove_absolute(marker) != OK:
		return false
	snapshot.revision = candidate.revision
	write_error = ""
	return true

func _remove_generations(path: String) -> bool:
	for suffix in [".tmp", ".bak", ".pre-advancement", ".pre-advancement.tmp", ".pre-tierless", ".pre-tierless.tmp", ""]:
		if FileAccess.file_exists(path + suffix) and DirAccess.remove_absolute(path + suffix) != OK:
			return false
	return true

func _path(slot: int) -> String:
	return directory.path_join("slot-%d.sav" % slot)

func _read_file(path: String, slot: int) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var length := file.get_length()
	if length < 40 or length > 8 * 1024 * 1024:
		return {}
	if file.get_32() != 0x42545631:
		return {}
	var checksum := file.get_buffer(32)
	var payload := file.get_buffer(length - 36)
	if checksum != _digest(payload):
		return {}
	var value: Variant = bytes_to_var(payload)
	if not value is Dictionary or value.get("schema") != 1 or value.get("slot") != slot:
		return {}
	for key in ["raid", "items", "attributes", "storage", "last_result"]:
		if not value.get(key) is Dictionary:
			return {}
	for key in ["contracts", "gear", "overflow", "achievements"]:
		if not value.get(key) is Array:
			return {}
	for key in ["revision", "bronze", "level", "points", "available_at", "last_seen"]:
		if not value.get(key) is int or value[key] < 0:
			return {}
	if not value.get("class") is String or not value.get("equipped") is Dictionary:
		return {}
	if not value.get("hp") is float and not value.get("hp") is int:
		return {}
	return value

func _digest(payload: PackedByteArray) -> PackedByteArray:
	var context := HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	context.update(payload)
	return context.finish()
