extends GutTest

const PATH := "user://test_run.save"


func before_each() -> void:
	SaveFile.new(PATH).delete()


func after_each() -> void:
	SaveFile.new(PATH).delete()


func _write_twice() -> SaveFile:
	var file := SaveFile.new(PATH)
	file.write({"n": 1})
	file.write({"n": 2})
	return file


func _put(path: String, bytes: PackedByteArray) -> void:
	var handle := FileAccess.open(path, FileAccess.WRITE)
	handle.store_buffer(bytes)
	handle.close()


func _change_last_byte(path: String) -> void:
	var bytes := FileAccess.get_file_as_bytes(path)
	bytes[-1] = (bytes[-1] + 1) % 256
	_put(path, bytes)


func _assert_reads_the_first_write(file: SaveFile) -> void:
	var result := file.read()
	assert_eq(result["status"], "ok")
	assert_eq(result["data"].get("n"), 1)


func test_reads_back_what_was_written() -> void:
	var file := SaveFile.new(PATH)
	assert_true(file.write({"a": 1.0 / 3.0, "n": 5}))
	var result := file.read()
	assert_eq(result["status"], "ok")
	assert_eq(result["data"].get("a"), 1.0 / 3.0)
	assert_eq(result["data"].get("n"), 5)
	assert_eq(typeof(result["data"].get("n")), TYPE_INT)
	assert_eq(result["data"].get("version"), SaveFile.VERSION)


func test_no_file() -> void:
	var result := SaveFile.new(PATH).read()
	assert_eq(result["status"], "none")
	assert_eq(result["data"], {})


func test_damaged_save_uses_the_backup() -> void:
	var file := _write_twice()
	_change_last_byte(PATH)
	_assert_reads_the_first_write(file)


func test_cut_short_save_uses_the_backup() -> void:
	var file := _write_twice()
	_put(PATH, FileAccess.get_file_as_bytes(PATH).slice(0, 10))
	_assert_reads_the_first_write(file)


func test_missing_save_uses_the_backup() -> void:
	var file := _write_twice()
	DirAccess.remove_absolute(PATH)
	_assert_reads_the_first_write(file)


func test_a_damaged_save_never_replaces_the_backup() -> void:
	var file := _write_twice()
	_change_last_byte(PATH)
	assert_true(file.write({"n": 3}))
	assert_eq(file.read()["data"].get("n"), 3)
	DirAccess.remove_absolute(PATH)
	_assert_reads_the_first_write(file)


func test_both_damaged() -> void:
	var file := _write_twice()
	_change_last_byte(PATH)
	_change_last_byte(PATH + ".bak")
	var result := file.read()
	assert_eq(result["status"], "damaged")
	assert_eq(result["data"], {})
	assert_true(FileAccess.file_exists(PATH))
	assert_true(FileAccess.file_exists(PATH + ".bak"))


func test_version_1_is_still_read() -> void:
	_put(PATH, SaveFile.encode({"version": 1, "n": 1}))
	_assert_reads_the_first_write(SaveFile.new(PATH))


func test_current_version_is_2() -> void:
	assert_eq(SaveFile.VERSION, 2)


func test_newer_version() -> void:
	var file := _write_twice()
	_put(PATH, SaveFile.encode({"version": SaveFile.VERSION + 1}))
	var result := file.read()
	assert_eq(result["status"], "newer")
	assert_eq(result["data"], {})


func test_failed_write() -> void:
	assert_false(SaveFile.new("user://no_such_folder/run.save").write({"n": 1}))


func test_failed_write_keeps_the_last_save() -> void:
	var file := SaveFile.new(PATH)
	file.write({"n": 1})
	DirAccess.make_dir_absolute(PATH + ".tmp")
	assert_false(file.write({"n": 2}))
	_assert_reads_the_first_write(file)
	DirAccess.remove_absolute(PATH + ".tmp")


func test_delete() -> void:
	var file := _write_twice()
	_put(PATH + ".tmp", PackedByteArray([1]))
	file.delete()
	assert_eq(file.read()["status"], "none")
	for suffix in ["", ".bak", ".tmp"]:
		assert_false(FileAccess.file_exists(PATH + suffix), "left " + PATH + suffix)
