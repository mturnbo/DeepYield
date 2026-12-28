class_name SaveFile
extends RefCounted

const VERSION := 1
const CHECKSUM_BYTES := 32

var _path: String
var _backup_path: String
var _temporary_path: String


func _init(save_path: String) -> void:
	_path = save_path
	_backup_path = save_path + ".bak"
	_temporary_path = save_path + ".tmp"


static func encode(data: Dictionary) -> PackedByteArray:
	var payload := var_to_bytes(data)
	return _checksum(payload) + payload


static func _checksum(payload: PackedByteArray) -> PackedByteArray:
	var hashing := HashingContext.new()
	hashing.start(HashingContext.HASH_SHA256)
	hashing.update(payload)
	return hashing.finish()


func write(data: Dictionary) -> bool:
	var versioned := data.duplicate()
	versioned["version"] = VERSION
	if not _write_temporary(encode(versioned)):
		return false
	if _is_sound(_path) and DirAccess.rename_absolute(_path, _backup_path) != OK:
		return false
	return DirAccess.rename_absolute(_temporary_path, _path) == OK


func read() -> Dictionary:
	var save := _read_one(_path)
	if save["status"] == "ok" or save["status"] == "newer":
		return save
	var backup := _read_one(_backup_path)
	if backup["status"] == "ok" or backup["status"] == "newer":
		return backup
	if save["status"] == "none" and backup["status"] == "none":
		return save
	return _result("damaged")


func delete() -> void:
	# The save goes last: stopped halfway, this never brings back the older backup.
	for path in [_temporary_path, _backup_path, _path]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)


func _write_temporary(bytes: PackedByteArray) -> bool:
	var file := FileAccess.open(_temporary_path, FileAccess.WRITE)
	if file == null:
		return false
	var stored := file.store_buffer(bytes)
	file.close()
	return stored and _is_sound(_temporary_path)


# A damaged save must not be renamed over a good backup.
func _is_sound(path: String) -> bool:
	var status: String = _read_one(path)["status"]
	return status == "ok" or status == "newer"


func _read_one(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return _result("none")
	var bytes := FileAccess.get_file_as_bytes(path)
	if bytes.size() <= CHECKSUM_BYTES:
		return _result("damaged")
	var payload := bytes.slice(CHECKSUM_BYTES)
	if bytes.slice(0, CHECKSUM_BYTES) != _checksum(payload):
		return _result("damaged")
	var data: Dictionary = bytes_to_var(payload)
	if data["version"] > VERSION:
		return _result("newer")
	return _result("ok", data)


func _result(status: String, data: Dictionary = {}) -> Dictionary:
	return {"status": status, "data": data}
