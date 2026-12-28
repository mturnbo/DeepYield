extends GutTest

const Helpers = preload("res://test/sim/helpers.gd")
const ModulePanel = preload("res://game/ui/module_panel.gd")

const TEST_PATH := "user://test_run.save"
const WINDOW := Vector2(1152, 648)

var game: Node
var screen: Node
var original_size: Vector2i


func before_each() -> void:
	original_size = get_window().size
	get_window().size = Vector2i(WINDOW)
	game = _add_game("")
	game.state = Helpers.trading_state()
	screen = game.get_node("UI/TradeScreen")
	await wait_process_frames(3)


func after_each() -> void:
	SaveFile.new(TEST_PATH).delete()
	get_window().size = original_size
	await get_tree().process_frame


func _add_game(path: String) -> Node:
	var added: Node = load("res://game/main.tscn").instantiate()
	added.save_path = path
	return add_child_autofree(added)


func _call_freighter(hours_away: int) -> void:
	game.state.stock.add("platinum", 30.0)
	assert_eq(game.state.trading.call_freighter(game.state), "")
	while game.state.freighter.hours_left > hours_away:
		game.state.step()


func _dock() -> void:
	Helpers.dock_freighter(game.state)
	game.stepped.emit()
	await wait_process_frames(3)


func _dock_at_speed(speed: String) -> void:
	_call_freighter(1)
	game.set_speed(speed)
	game._process(2.0)
	await wait_process_frames(3)


func _key(keycode: Key, unicode: int = 0) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = keycode
		event.unicode = unicode
		event.pressed = pressed
		get_viewport().push_input(event, true)


func _type(digits: String) -> void:
	for digit in digits:
		_key(digit.unicode_at(0) as Key, digit.unicode_at(0))


func _mouse(position: Vector2, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = position
	event.global_position = position
	event.pressed = pressed
	get_viewport().push_input(event, true)


func _click(position: Vector2) -> void:
	_mouse(position, true)
	_mouse(position, false)


func _press(button: Button) -> void:
	_click(button.get_global_rect().get_center())
	await wait_process_frames(3)


func _drag_from(position: Vector2) -> void:
	_mouse(position, true)
	var motion := InputEventMouseMotion.new()
	motion.position = position + Vector2(2, 0)
	motion.global_position = motion.position
	motion.relative = Vector2(2, 0)
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	get_viewport().push_input(motion, true)
	_mouse(motion.position, false)


func _click_into(box: SpinBox) -> void:
	screen._scroll.ensure_control_visible(box)
	await wait_process_frames(2)
	_click(box.get_line_edit().get_global_rect().get_center())
	await wait_process_frames(2)


func test_a_freighter_docking_mid_frame_stops_the_clock_there() -> void:
	_call_freighter(2)
	var docking_hour: int = game.state.hour + 2
	game.set_speed("fast")
	game._process(0.5 * 8)
	assert_eq(game.state.freighter.status, "docked")
	assert_eq(game.state.hour, docking_hour)
	assert_eq(game.clock.speed, "paused")
	assert_true(screen.visible)


func test_docking_at_the_start_of_a_day_still_saves() -> void:
	game = _add_game(TEST_PATH)
	game.new_run(1)
	game.state = Helpers.trading_state()
	_call_freighter(2)
	while (game.state.hour + 2) % 24 != 0:
		game.state.step()
		game.state.freighter.hours_left = 2
	var docking_hour: int = game.state.hour + 2
	game.set_speed("fast")
	game._process(0.5 * 8)
	assert_eq(game.state.hour, docking_hour)
	assert_eq(SaveFile.new(TEST_PATH).read()["data"]["hour"], docking_hour)


func test_time_cannot_be_started_while_docked() -> void:
	await _dock_at_speed("fast")
	var hour: int = game.state.hour
	for keycode in [KEY_SPACE, KEY_P, KEY_1, KEY_2]:
		_key(keycode)
		assert_eq(game.clock.speed, "paused", OS.get_keycode_string(keycode))
	game.set_speed("fast")
	game.set_speed("normal")
	assert_eq(game.clock.speed, "paused")
	game._process(10.0)
	assert_eq(game.state.hour, hour)


func test_a_drag_beside_the_screen_turns_the_camera_but_not_on_it() -> void:
	await _dock()
	var camera: Node3D = game.get_node("CameraRig")
	var yaw: float = camera.yaw_deg
	var rect: Rect2 = screen.get_global_rect()
	_drag_from(rect.position + Vector2(4, 4))
	assert_eq(camera.yaw_deg, yaw)
	_drag_from(Vector2(rect.end.x + screen.SIDE_GAP / 2.0, rect.get_center().y))
	assert_ne(camera.yaw_deg, yaw)


func test_a_click_on_the_screen_picks_nothing_behind_it() -> void:
	await _dock()
	var picker: Node = game.get_node("WorldPicker")
	_mouse(screen.get_global_rect().position + Vector2(4, 4), true)
	assert_false(picker._pressed)
	_mouse(screen.get_global_rect().position + Vector2(4, 4), false)


func test_it_lists_what_you_have_and_what_is_aboard() -> void:
	game.state.stock.take_all({"iron": game.state.stock.amount("iron")})
	await _dock()
	game.state.freighter.cargo["robot"]["amount"] = 0
	game.run_started.emit()
	await wait_process_frames(3)
	var trading: Trading = game.state.trading
	assert_false(screen.sell_boxes.has("iron"))
	assert_false(screen.buy_boxes.has("robot"))
	for material in screen.sell_boxes:
		var box: SpinBox = screen.sell_boxes[material]
		assert_eq(int(box.value), trading.spare(game.state, material), material)
		assert_eq(int(box.max_value), trading.have(game.state, material), material)
	for item in screen.buy_boxes:
		var box: SpinBox = screen.buy_boxes[item]
		assert_eq(int(box.value), 0, item)
		assert_eq(int(box.max_value), int(game.state.freighter.cargo[item]["amount"]), item)


func test_trade_sells_closes_and_returns_to_the_speed() -> void:
	await _dock_at_speed("fast")
	var platinum: int = game.state.trading.have(game.state, "platinum")
	var sold := int(screen.sell_boxes["platinum"].value)
	assert_eq(sold, game.state.trading.spare(game.state, "platinum"))
	var expected: String = screen.cash_after_label.text
	await _press(screen.trade_button)
	assert_eq(game.state.trading.trades, 1)
	assert_eq(game.state.trading.have(game.state, "platinum"), platinum - sold)
	assert_eq(Money.text(game.state.trading.cash), expected)
	assert_false(screen.visible)
	assert_eq(game.clock.speed, "fast")
	_key(KEY_SPACE, 32)
	assert_eq(game.clock.speed, "paused")
	_key(KEY_SPACE, 32)
	assert_eq(game.clock.speed, "fast")


func test_send_away_changes_no_cash_and_returns_to_the_speed() -> void:
	await _dock_at_speed("fast")
	var cash: float = game.state.trading.cash
	await _press(screen.away_button)
	assert_eq(game.state.freighter.status, "")
	assert_eq(game.state.trading.cash, cash)
	assert_false(screen.visible)
	assert_eq(game.clock.speed, "fast")


func test_a_clock_paused_before_docking_stays_paused() -> void:
	await _dock_at_speed("fast")
	await _press(screen.away_button)
	game.set_speed("paused")
	await _dock()
	assert_true(screen.visible)
	await _press(screen.away_button)
	assert_eq(game.clock.speed, "paused")
	_key(KEY_SPACE, 32)
	assert_eq(game.clock.speed, "fast")


func test_the_rest_of_the_ui_shows_the_trade_at_once() -> void:
	var panel: Node = game.get_node("UI/ModulePanel")
	await _dock()
	panel.open(game.state.layout.built_nodes("trade_port")[0].id)
	assert_eq(panel._trade_rows.reason_label.text, "A freighter is already here")
	game.state.trading.cash = 100.0
	game.stepped.emit()
	var hud: Node = game.get_node("UI/Hud")
	assert_true(hud._alerts.has_node("cash_low"))
	await _press(screen.trade_button)
	assert_eq(game.clock.speed, "paused")
	assert_eq(hud._cash_label.text, "Cash " + Money.text(game.state.trading.cash))
	assert_false(hud._alerts.has_node("cash_low"))
	assert_ne(panel._trade_rows.reason_label.text, "A freighter is already here")


func test_cash_after_fee_and_share_follow_the_boxes() -> void:
	await _dock()
	var before: String = screen.cash_after_label.text
	screen.buy_boxes["module_part"].value = 2
	assert_ne(screen.cash_after_label.text, before)
	var sells := {}
	for material in screen.sell_boxes:
		sells[material] = int(screen.sell_boxes[material].value)
	var totals: Dictionary = game.state.trading.totals(game.state, sells, {"module_part": 2})
	assert_eq(screen.cash_after_label.text, Money.text(totals["cash_after"]))
	assert_eq(screen._fee_label.text, "- " + Money.text(totals["fee"]))
	assert_eq(screen._crew_share_label.text, "- " + Money.text(totals["crew_share"]))


func test_a_purchase_you_cannot_pay_for_is_refused_without_moving_the_buttons() -> void:
	game.state.trading.cash = -5000.0
	await _dock()
	for material in screen.sell_boxes:
		screen.sell_boxes[material].value = 0
	await wait_process_frames(3)
	assert_eq(screen.reason_label.text, "Choose something to sell or buy")
	assert_true(screen.trade_button.disabled)
	screen.sell_boxes["platinum"].value = 1
	await wait_process_frames(3)
	assert_eq(screen.reason_label.text, "")
	assert_false(screen.trade_button.disabled)
	var trade_rect: Rect2 = screen.trade_button.get_global_rect()
	var away_rect: Rect2 = screen.away_button.get_global_rect()
	screen.buy_boxes["module_part"].value = 5
	await wait_process_frames(3)
	assert_true(screen.reason_label.text.begins_with("You can't pay for this"))
	assert_true(screen.trade_button.disabled)
	assert_eq(screen.trade_button.get_global_rect(), trade_rect)
	assert_eq(screen.away_button.get_global_rect(), away_rect)


func test_a_typed_amount_counts_when_trade_is_clicked() -> void:
	await _dock_at_speed("normal")
	var platinum: int = game.state.trading.have(game.state, "platinum")
	for material in screen.sell_boxes:
		screen.sell_boxes[material].value = 0
	await _click_into(screen.sell_boxes["platinum"])
	_type("3")
	await _press(screen.trade_button)
	assert_eq(game.state.trading.have(game.state, "platinum"), platinum - 3)
	assert_null(get_viewport().gui_get_focus_owner())
	_key(KEY_SPACE, 32)
	assert_eq(game.clock.speed, "paused")


func _start_placing() -> Node:
	game.state.assembled["habitat"] = 1
	var build_menu: Node = game.get_node("UI/BuildMenu")
	build_menu.refresh()
	await wait_process_frames(3)
	await _press(build_menu._buttons["assembled:habitat"])
	var tool: Node = game.get_node("PlacementTool")
	assert_true(tool.placing)
	return tool


func test_digits_typed_into_a_sell_box_while_placing_are_all_sold() -> void:
	await _dock()
	var tool: Node = await _start_placing()
	var platinum: int = game.state.trading.have(game.state, "platinum")
	await _click_into(screen.sell_boxes["platinum"])
	_type("14")
	await _press(screen.trade_button)
	assert_eq(game.state.trading.have(game.state, "platinum"), platinum - 14)
	assert_true(tool.placing)


func test_placement_keys_still_work_with_no_box_focused() -> void:
	await _dock()
	var tool: Node = await _start_placing()
	for entry in [[KEY_1, 1], [KEY_3, 3], [KEY_2, 2]]:
		_key(entry[0])
		assert_eq(tool.run, entry[1])
	await _click_into(screen.sell_boxes["platinum"])
	_type("3")
	_key(KEY_ENTER)
	assert_eq(tool.run, 2)
	_key(KEY_1)
	assert_eq(tool.run, 1)
	_key(KEY_ESCAPE)
	assert_false(tool.placing)


func test_a_run_saved_while_docked_opens_it_and_stays_paused() -> void:
	game = _add_game(TEST_PATH)
	game.new_run(1)
	game.state = Helpers.trading_state()
	Helpers.dock_freighter(game.state)
	game.save_run()
	game.continue_run(game.saved_run()["data"])
	screen = game.get_node("UI/TradeScreen")
	await wait_process_frames(3)
	assert_true(screen.visible)
	await _press(screen.trade_button)
	assert_eq(game.state.trading.trades, 1)
	assert_false(screen.visible)
	assert_eq(game.clock.speed, "paused")


func test_new_run_and_end_run_from_the_menu_close_it() -> void:
	var hud: Node = game.get_node("UI/Hud")
	for choice in [hud.MENU_NEW_RUN, hud.MENU_END_RUN]:
		game.state = Helpers.trading_state()
		await _dock()
		assert_true(screen.visible)
		hud.menu_button.get_popup().id_pressed.emit(choice)
		game.get_node("UI/Confirm").confirmed.emit()
		game.get_node("UI/Confirm").hide()
		assert_false(screen.visible, str(choice))


func test_it_fits_the_window_with_everything_listed_and_scrolls() -> void:
	for material in game.state.market.materials():
		if Production.METALS.has(material):
			game.state.stock.add(material, 20.0)
		else:
			game.state.storage.add(material, 20.0)
	Helpers.dock_freighter(game.state)
	game.state.freighter.cargo["robot"]["amount"] = 1
	game.stepped.emit()
	await wait_process_frames(5)
	assert_eq(screen.sell_boxes.size(), 10)
	assert_eq(screen.buy_boxes.size(), 5)
	var window := Rect2(Vector2.ZERO, WINDOW)
	assert_true(window.encloses(screen.trade_button.get_global_rect()))
	assert_true(window.encloses(screen.away_button.get_global_rect()))
	var rect: Rect2 = screen.get_global_rect()
	assert_true(window.encloses(rect), str(rect))
	var hud: Node = game.get_node("UI/Hud")
	assert_gte(rect.position.y, hud.bar_bottom())
	assert_lte(rect.end.x, WINDOW.x + hud.side_panel_left())
	assert_gte(rect.position.x, game.get_node("UI/BuildMenu").get_global_rect().end.x)
	assert_gt(screen._grid.size.y, screen._scroll.size.y)
	assert_lte(screen._grid.size.x, screen._scroll.size.x)
