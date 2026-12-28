extends GutTest

const Helpers = preload("res://test/sim/helpers.gd")

const TEST_PATH := "user://test_run.save"
const UNWRITABLE_PATH := "user://no_such_folder/run.save"

var game: Node


func before_each() -> void:
	game = _add_game(TEST_PATH)
	game.new_run(1)


func after_each() -> void:
	SaveFile.new(TEST_PATH).delete()
	await get_tree().process_frame


func _add_game(path: String) -> Node:
	var added: Node = load("res://game/main.tscn").instantiate()
	added.save_path = path
	return add_child_autofree(added)


func _pass_hours(hours: int) -> void:
	game.set_speed("normal")
	for i in hours:
		game._process(2.0)


func _status() -> String:
	return SaveFile.new(TEST_PATH).read()["status"]


func _saved_hour() -> int:
	return SaveFile.new(TEST_PATH).read()["data"]["hour"]


func _damage_the_save() -> void:
	var file := FileAccess.open(TEST_PATH, FileAccess.WRITE)
	file.store_string("not a save")
	file.close()


func test_saves_at_the_start_of_each_day() -> void:
	_pass_hours(23)
	assert_eq(_status(), "none")
	_pass_hours(1)
	assert_eq(_status(), "ok")
	assert_eq(_saved_hour(), 24)
	_pass_hours(23)
	assert_eq(_saved_hour(), 24)
	_pass_hours(1)
	assert_eq(_saved_hour(), 48)


func test_a_day_passed_in_one_frame_saves_at_its_start() -> void:
	_pass_hours(20)
	game._process(2.0 * 8)
	assert_eq(game.state.hour, 28)
	assert_eq(_saved_hour(), 24)


func test_closing_the_window_saves() -> void:
	_pass_hours(5)
	game.notification(NOTIFICATION_WM_CLOSE_REQUEST)
	assert_eq(_saved_hour(), 5)


func test_continue_brings_the_run_back() -> void:
	Helpers.place_starter(game.state)
	_pass_hours(30)
	game.save_run()
	var expected: Dictionary = game.state.to_save()
	game.continue_run(game.saved_run()["data"])
	assert_eq_deep(game.state.to_save(), expected)
	assert_eq(game.clock.speed, "paused")
	assert_eq(game.run_seed, 1)
	assert_eq(game.get_node("PlatformView").visuals.size(), game.state.layout.nodes.size())


func test_continue_keeps_the_save_and_goes_on_saving() -> void:
	_pass_hours(24)
	var other := _add_game(TEST_PATH)
	other.continue_run(other.saved_run()["data"])
	assert_true(other.run_active)
	assert_eq(_saved_hour(), 24)
	other.set_speed("normal")
	other._process(2.0)
	other.save_run()
	assert_eq(_saved_hour(), 25)


func test_quitting_before_choosing_leaves_the_save_alone() -> void:
	_pass_hours(5)
	game.save_run()
	var other := _add_game(TEST_PATH)
	assert_false(other.run_active)
	other.notification(NOTIFICATION_WM_CLOSE_REQUEST)
	assert_eq(_saved_hour(), 5)


func test_ending_before_choosing_leaves_the_save_alone() -> void:
	_pass_hours(5)
	game.save_run()
	var other := _add_game(TEST_PATH)
	other.state.outcome = "collapsed"
	other._process(0.0)
	assert_eq(_saved_hour(), 5)
	other.end_run()
	assert_eq(_saved_hour(), 5)


func test_each_ending_deletes_the_save() -> void:
	for outcome in ["won", "collapsed"]:
		game.new_run(1)
		game.save_run()
		assert_eq(_status(), "ok")
		game.state.outcome = outcome
		game._process(0.0)
		assert_eq(_status(), "none")
		assert_false(game.run_active)


func test_end_run_deletes_the_save() -> void:
	game.save_run()
	game.end_run()
	assert_eq(_status(), "none")
	assert_eq(game.state.outcome, "ended")
	assert_true(game.get_node("UI/EndScreen").visible)


func test_end_run_from_the_menu_deletes_the_save() -> void:
	game.save_run()
	var popup: PopupMenu = game.get_node("UI/Hud").menu_button.get_popup()
	popup.id_pressed.emit(game.get_node("UI/Hud").MENU_END_RUN)
	game.get_node("UI/Confirm").confirmed.emit()
	assert_eq(_status(), "none")


func test_an_ended_run_deletes_its_save_only_once() -> void:
	game.end_run()
	SaveFile.new(TEST_PATH).write({"hour": 7})
	game._process(0.0)
	assert_eq(_saved_hour(), 7)


func test_closing_after_the_end_does_not_save() -> void:
	game.end_run()
	game.notification(NOTIFICATION_WM_CLOSE_REQUEST)
	assert_eq(_status(), "none")


func test_new_run_never_falls_back_to_the_old_one() -> void:
	_pass_hours(48)
	game.new_run(2)
	_pass_hours(24)
	_damage_the_save()
	assert_eq(_status(), "damaged")


func test_failed_save_shows_an_alert() -> void:
	game = _add_game(UNWRITABLE_PATH)
	game.new_run(1)
	_pass_hours(24)
	assert_true(game.save_failed)
	var alerts: VBoxContainer = game.get_node("UI/Hud")._alerts
	assert_true(alerts.has_node("save_failed"))
	game.new_run(2)
	assert_false(game.save_failed)
	assert_false(alerts.has_node("save_failed"))


func test_saving_is_off_by_default_in_tests() -> void:
	var other: Node = add_child_autofree(load("res://game/main.tscn").instantiate())
	assert_eq(other.save_path, "")
	assert_true(other.run_active)
	assert_eq(other.saved_run()["status"], "none")
