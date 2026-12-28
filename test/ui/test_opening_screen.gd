extends GutTest

const TEST_PATH := "user://test_run.save"
const UNWRITABLE_PATH := "user://no_such_folder/run.save"

var game: Node
var opening: Node
var confirm: ConfirmationDialog


func before_each() -> void:
	SaveFile.new(TEST_PATH).delete()


func after_each() -> void:
	SaveFile.new(TEST_PATH).delete()
	await get_tree().process_frame


func _open_game(path: String = TEST_PATH) -> void:
	var added: Node = load("res://game/main.tscn").instantiate()
	added.save_path = path
	game = add_child_autofree(added)
	opening = game.get_node("UI/OpeningScreen")
	confirm = game.get_node("UI/Confirm")


func _write_save(hour: int) -> void:
	var state := GameState.new(Balance.load_default(), 1)
	state.hour = hour
	SaveFile.new(TEST_PATH).write({"seed": 1, "hour": hour, "state": state.to_save()})


func _write_bytes(bytes: PackedByteArray) -> void:
	var file := FileAccess.open(TEST_PATH, FileAccess.WRITE)
	file.store_buffer(bytes)
	file.close()


func _status() -> String:
	return SaveFile.new(TEST_PATH).read()["status"]


func _choose_from_menu(id: int) -> void:
	game.get_node("UI/Hud").menu_button.get_popup().id_pressed.emit(id)


func test_first_time_offers_only_a_new_run() -> void:
	_open_game()
	assert_true(opening.visible)
	var title: Label = opening._list.get_child(0)
	assert_eq(title.text, "DEEP YIELD")
	assert_eq(title.get_theme_font_size("font_size"), 28)
	assert_eq(title.horizontal_alignment, HORIZONTAL_ALIGNMENT_CENTER)
	assert_true(title.visible)
	assert_false(opening._continue_button.visible)
	assert_false(opening._day_label.visible)
	assert_false(opening._message_label.visible)
	opening._new_run_button.pressed.emit()
	assert_false(confirm.visible)
	assert_false(opening.visible)
	assert_true(game.run_active)


func test_continue_shows_the_day_and_opens_the_run() -> void:
	_write_save(37)
	_open_game()
	assert_true(opening._continue_button.visible)
	assert_eq(opening._day_label.text, "Day 2, 13:00")
	assert_false(opening._message_label.visible)
	opening._continue_button.pressed.emit()
	assert_eq(game.state.hour, 37)
	assert_eq(game.clock.speed, "paused")
	assert_false(opening.visible)
	assert_true(game.run_active)


func test_new_run_warns_before_replacing() -> void:
	_write_save(37)
	_open_game()
	opening._new_run_button.pressed.emit()
	assert_eq(_status(), "ok")
	assert_true(confirm.visible)
	assert_eq(confirm.dialog_text, "This replaces your run at Day 2, 13:00.")
	assert_eq(confirm.ok_button_text, "New run")
	confirm.confirmed.emit()
	assert_eq(game.state.hour, 0)
	assert_true(game.run_active)
	assert_false(opening.visible)
	assert_eq(_status(), "none")


func test_canceling_keeps_the_save() -> void:
	_write_save(37)
	_open_game()
	opening._new_run_button.pressed.emit()
	confirm.canceled.emit()
	assert_eq(_status(), "ok")
	assert_true(opening.visible)
	assert_false(game.run_active)


func test_damaged_save_message() -> void:
	_write_bytes("not a save".to_utf8_buffer())
	_open_game()
	assert_false(opening._continue_button.visible)
	assert_eq(opening._message_label.text, "Your saved run couldn't be read.")
	assert_true(opening._message_label.visible)
	opening._new_run_button.pressed.emit()
	assert_false(confirm.visible)
	assert_true(game.run_active)


func test_newer_save_message() -> void:
	var newer := SaveFile.encode({"version": SaveFile.VERSION + 1})
	_write_bytes(newer)
	_open_game()
	assert_false(opening._continue_button.visible)
	assert_eq(opening._message_label.text, "Your saved run is from a newer version of the game.")
	assert_true(opening._message_label.visible)
	opening._new_run_button.pressed.emit()
	assert_eq(confirm.dialog_text, "This replaces the run from a newer version.")
	assert_true(confirm.visible)
	confirm.canceled.emit()
	game.notification(NOTIFICATION_WM_CLOSE_REQUEST)
	assert_eq(FileAccess.get_file_as_bytes(TEST_PATH), newer)


func test_space_does_nothing_on_the_opening_screen() -> void:
	_open_game()
	var event := InputEventKey.new()
	event.keycode = KEY_SPACE
	event.pressed = true
	game._unhandled_input(event)
	assert_eq(game.clock.speed, "paused")


func test_hidden_when_saving_is_off() -> void:
	_open_game("")
	assert_false(opening.visible)


func test_menu_asks_before_ending_the_run() -> void:
	_open_game()
	game.new_run(1)
	game.state.hour = 37
	game.set_speed("fast")
	_choose_from_menu(game.get_node("UI/Hud").MENU_END_RUN)
	assert_eq(game.clock.speed, "paused")
	assert_true(confirm.visible)
	assert_eq(confirm.dialog_text, "This ends your run at Day 2, 13:00. You can't continue it afterward.")
	assert_eq(confirm.ok_button_text, "End run")
	assert_eq(game.state.outcome, "")


func test_menu_asks_before_replacing_the_run() -> void:
	_open_game()
	game.new_run(1)
	game.state.hour = 37
	game.set_speed("fast")
	_choose_from_menu(game.get_node("UI/Hud").MENU_NEW_RUN)
	assert_eq(game.clock.speed, "paused")
	assert_true(confirm.visible)
	assert_eq(confirm.dialog_text, "This replaces your run at Day 2, 13:00.")
	assert_eq(confirm.ok_button_text, "New run")
	assert_eq(game.state.hour, 37)


func test_confirmation_starts_on_cancel() -> void:
	_open_game()
	game.new_run(1)
	_choose_from_menu(game.get_node("UI/Hud").MENU_END_RUN)
	assert_eq(confirm.gui_get_focus_owner(), confirm.get_cancel_button())


func test_menu_offers_save_and_quit() -> void:
	_open_game()
	var popup: PopupMenu = game.get_node("UI/Hud").menu_button.get_popup()
	assert_eq(popup.get_item_text(popup.get_item_index(game.get_node("UI/Hud").MENU_SAVE_AND_QUIT)), "Save and quit")


func test_save_and_quit_asks_when_saving_fails() -> void:
	_open_game(UNWRITABLE_PATH)
	game.new_run(1)
	game.save_and_quit()
	assert_true(confirm.visible)
	assert_eq(confirm.dialog_text, "This run couldn't be saved. Quit anyway?")
	assert_eq(confirm.ok_button_text, "Quit")
