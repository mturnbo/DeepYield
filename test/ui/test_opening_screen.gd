extends GutTest

const TEST_PATH := "user://test_run.save"
const UNWRITABLE_PATH := "user://no_such_folder/run.save"

var game: Node
var opening: Node
var confirm: ConfirmationDialog
var _window_size: Vector2i


# The headless window is too small to click anything in it.
func before_each() -> void:
	_window_size = get_window().size
	get_window().size = Vector2i(1152, 648)
	SaveFile.new(TEST_PATH).delete()


func after_each() -> void:
	SaveFile.new(TEST_PATH).delete()
	get_window().size = _window_size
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


func _press(keycode: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = keycode
		event.pressed = pressed
		get_viewport().push_input(event, true)


func _click(position: Vector2, button: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = button
		event.position = position
		event.pressed = pressed
		get_viewport().push_input(event, true)


func _ask_during_a_run() -> void:
	_open_game()
	game.new_run(1)
	await wait_process_frames(2)
	_choose_from_menu(game.get_node("UI/Hud").MENU_END_RUN)


func _fast_button_center() -> Vector2:
	var button: Button = game.get_node("UI/Hud")._speed_buttons["fast"]
	var center := button.get_global_rect().get_center()
	assert_false(Rect2(confirm.position, confirm.size).has_point(center), "the button is behind the dialog")
	return center


func _assert_keys_do_nothing_and_space_cancels() -> void:
	for keycode in [KEY_P, KEY_1, KEY_2]:
		_press(keycode)
		assert_eq(game.clock.speed, "paused", OS.get_keycode_string(keycode))
		assert_true(confirm.visible)
	_press(KEY_SPACE)
	await wait_process_frames(1)
	assert_eq(game.clock.speed, "paused")
	assert_false(confirm.visible)
	assert_eq(game.state.outcome, "")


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


# Headless can't send a real close request. Godot drops it while a child window is exclusive.
func test_a_close_request_reaches_the_game_while_a_question_shows() -> void:
	await _ask_during_a_run()
	assert_true(confirm.visible)
	assert_false(confirm.exclusive)
	game.notification(NOTIFICATION_WM_CLOSE_REQUEST)
	assert_eq(_status(), "ok")
	assert_eq(game.state.outcome, "")


func test_a_click_outside_a_question_reaches_nothing_behind_it() -> void:
	await _ask_during_a_run()
	var placement: Node = game.get_node("PlacementTool")
	var camera: Node = game.get_node("CameraRig")
	var zoom: float = camera.zoom
	placement.start("habitat")
	var outside := _fast_button_center()
	for button in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_WHEEL_UP]:
		_click(outside, button)
		assert_eq(game.clock.speed, "paused")
		assert_true(placement.placing)
		assert_eq(camera.zoom, zoom)
		assert_true(confirm.visible)


func test_game_keys_do_nothing_while_a_question_shows() -> void:
	await _ask_during_a_run()
	await _assert_keys_do_nothing_and_space_cancels()
	_press(KEY_P)
	assert_eq(game.clock.speed, "normal")


func test_game_keys_do_nothing_after_a_click_outside_a_question() -> void:
	await _ask_during_a_run()
	_click(_fast_button_center())
	assert_eq(confirm.gui_get_focus_owner(), confirm.get_cancel_button())
	await _assert_keys_do_nothing_and_space_cancels()


func test_enter_and_escape_cancel_after_a_click_outside_a_question() -> void:
	for keycode in [KEY_ENTER, KEY_ESCAPE]:
		await _ask_during_a_run()
		_click(_fast_button_center())
		_press(keycode)
		await wait_process_frames(1)
		assert_false(confirm.visible, OS.get_keycode_string(keycode))
		assert_eq(game.state.outcome, "")


func test_a_click_reaches_the_game_again_once_the_question_is_gone() -> void:
	await _ask_during_a_run()
	var outside := _fast_button_center()
	confirm.hide()
	_click(outside)
	assert_eq(game.clock.speed, "fast")
