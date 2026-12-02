class_name LocalSave
extends RefCounted

const VERSION := 1
var directory := "user://srp_survival/"
var error := ""
var revision := 0
const PROGRESS_FILES := ["meta_progress", "active_run", "pending_result", "run_history"]
var before_replace: Callable
var after_replace: Callable

func read(name: String) -> Dictionary:
	if name in PROGRESS_FILES:
		var generation := _read_file("progress_generation")
		if not generation.is_empty():
			return generation.get(name, {}).duplicate(true)
	return _read_file(name)

func commit_progress(changes: Dictionary) -> bool:
	var generation := _read_file("progress_generation")
	if generation.is_empty():
		for name in PROGRESS_FILES:
			generation[name] = _read_file(name)
	generation.merge(changes, true)
	return _write_file("progress_generation", generation)

func write(name: String, data: Dictionary) -> bool:
	if name in PROGRESS_FILES:
		return commit_progress({name: data})
	return _write_file(name, data)


func _decode(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var parser := JSON.new()
	if parser.parse(FileAccess.get_file_as_string(path)) != OK:
		return {}
	var parsed = parser.data
	if not parsed is Dictionary:
		return {}
	if int(parsed.get("schema_version", 0)) > VERSION:
		error = "지원하지 않는 저장 버전: " + path.get_file()
		return {}
	if parsed.get("schema_version") != VERSION or not parsed.get("payload") is Dictionary:
		return {}
	if JSON.stringify(parsed.payload).sha256_text() != parsed.get("checksum"):
		return {}
	return parsed

func _read_file(name: String) -> Dictionary:
	var path := directory + name + ".json"
	var saved := _decode(path)
	if saved.is_empty() and error.is_empty():
		saved = _decode(directory + "backup/" + name + ".json")
	if saved.is_empty() and (FileAccess.file_exists(path) or FileAccess.file_exists(directory + "backup/" + name + ".json")) and error.is_empty():
		error = "저장 파일을 복구할 수 없습니다: " + name
	revision = maxi(revision, int(saved.get("save_revision", 0)))
	return saved.get("payload", {})

func _write_file(name: String, data: Dictionary) -> bool:
	if not error.is_empty():
		return false
	if DirAccess.make_dir_recursive_absolute(directory + "backup/") != OK:
		return false
	var path := directory + name + ".json"
	var canonical = JSON.parse_string(JSON.stringify(data))
	if not canonical is Dictionary:
		return false
	var file := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify({"schema_version": VERSION, "game_version": "dev04",
		"content_version": 1, "save_revision": revision + 1,
		"saved_at": Time.get_unix_time_from_system(), "payload": canonical,
		"checksum": JSON.stringify(canonical).sha256_text()}))
	file.flush()
	var file_error := file.get_error()
	file.close()
	if file_error != OK or _decode(path + ".tmp").is_empty():
		return false
	if not _decode(path).is_empty():
		var backup_path := directory + "backup/" + name + ".json"
		if DirAccess.copy_absolute(path, backup_path + ".tmp") != OK:
			return false
		if DirAccess.rename_absolute(backup_path + ".tmp", backup_path) != OK:
			return false
	if before_replace.is_valid() and not before_replace.call(name):
		return false
	if not error.is_empty() or DirAccess.rename_absolute(path + ".tmp", path) != OK:
		return false
	revision += 1
	if after_replace.is_valid():
		after_replace.call(name)
	return true

func erase(name: String) -> bool:
	for prefix in ["", "backup/"]:
		for suffix in [".json", ".json.tmp"]:
			var path: String = directory + prefix + name + suffix
			if FileAccess.file_exists(path) and DirAccess.remove_absolute(path) != OK:
				return false
	return true

static func rng_data(rng: RandomNumberGenerator) -> Dictionary:
	return {"seed": str(rng.seed), "state": str(rng.state)}

static func restore_rng(rng: RandomNumberGenerator, data: Dictionary) -> void:
	rng.seed = str(data.seed).to_int()
	rng.state = str(data.state).to_int()

func mirror(name: String) -> bool:
	var path := directory + name + ".json"
	if _decode(path).is_empty():
		return false
	var backup := directory + "backup/" + name + ".json"
	return DirAccess.copy_absolute(path, backup + ".tmp") == OK 		and DirAccess.rename_absolute(backup + ".tmp", backup) == OK
