extends GutTest

const Helpers = preload("res://test/sim/helpers.gd")
const AmountBox = preload("res://game/ui/amount_box.gd")
const TradePortRows = preload("res://game/ui/trade_port_rows.gd")

var game: Node
var panel: Node
var original_size: Vector2i


func before_each() -> void:
	original_size = get_window().size
	get_window().size = Vector2i(1152, 648)
	game = add_child_autofree(load("res://game/main.tscn").instantiate())
	game.state = Helpers.trading_state()
	panel = game.get_node("UI/ModulePanel")
	# The player only clicks once the top bar has its height.
	await wait_process_frames(3)


func after_each() -> void:
	Input.action_release("ui_up")
	get_window().size = original_size
	await get_tree().process_frame


func _node_of(kind: String) -> int:
	return game.state.layout.built_nodes(kind)[0].id


func _open_port() -> Node:
	panel.open(_node_of("trade_port"))
	await wait_process_frames(3)
	return panel._trade_rows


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


func _click(position: Vector2, button: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = button
		event.position = position
		event.global_position = position
		event.pressed = pressed
		get_viewport().push_input(event, true)


func _click_into(box: SpinBox) -> void:
	panel._scroll.ensure_control_visible(box)
	await wait_process_frames(2)
	_click(box.get_line_edit().get_global_rect().get_center())
	await wait_process_frames(2)


func _focus_owner() -> Control:
	return get_viewport().gui_get_focus_owner()


func _set_waves(material: String, phase: float) -> void:
	game.state.market.waves[material] = [{"period": 400.0, "phase": phase}, {"period": 160.0, "phase": phase}]


func _module_click_point() -> Dictionary:
	var camera := get_viewport().get_camera_3d()
	var window := Rect2(Vector2.ZERO, Vector2(1152, 648))
	var covered: Array[Rect2] = [panel.get_global_rect()]
	for path in ["UI/BuildMenu", "UI/Hud/TopBar", "UI/Hud/SidePanel"]:
		covered.append(game.get_node(path).get_global_rect())
	for node in game.state.layout.nodes:
		if node.kind == "trade_port":
			continue
		var point := camera.unproject_position(Vector3(node.center.x, 0.0, node.center.y))
		if window.has_point(point) and not covered.any(func(rect: Rect2) -> bool: return rect.has_point(point)):
			return {"id": node.id, "point": point}
	return {}


func test_price_text_above_below_and_normal() -> void:
	game.state.hour = 0
	_set_waves("platinum", PI / 2.0)
	assert_eq(TradePortRows.price_text(game.state, "platinum"), "Platinum  450 M, 25% above normal")
	_set_waves("platinum", -PI / 2.0)
	assert_eq(TradePortRows.price_text(game.state, "platinum"), "Platinum  270 M, 25% below normal")
	_set_waves("platinum", 0.01)
	assert_eq(TradePortRows.price_text(game.state, "platinum"), "Platinum  361 M, normal")
	_set_waves("platinum", -0.01)
	assert_eq(TradePortRows.price_text(game.state, "platinum"), "Platinum  359 M, normal")


func test_port_shows_ten_materials() -> void:
	game.state.stock.add("iron", 14.0 - game.state.stock.amount("iron"))
	var rows := await _open_port()
	assert_eq(rows.keep_boxes.keys(), game.state.market.materials())
	assert_eq(rows.keep_boxes.size(), 10)
	assert_eq(rows._price_labels["iron"].text, TradePortRows.price_text(game.state, "iron"))
	assert_eq(rows._have_labels["iron"].text, "Have 14, keep")
	assert_eq(int(rows.keep_boxes["iron"].value), 40)
	assert_eq(rows.spare_label.text, "Spare stock is worth " + Money.text(game.state.trading.spare_value(game.state)))


func test_refinery_shows_no_trading_rows() -> void:
	await _open_port()
	panel.open(_node_of("refinery"))
	assert_null(panel._trade_rows)
	assert_eq(panel._list.find_children("*", "SpinBox", true, false).size(), 0)


func test_box_maximum_is_the_limit_or_capacity() -> void:
	var rows := await _open_port()
	assert_eq(rows.keep_boxes["iron"].max_value, 60.0)
	assert_eq(rows.keep_boxes["hydrogen"].max_value, game.state.storage.capacity("hydrogen"))


func test_high_keep_amount_is_not_cut_down_by_opening() -> void:
	game.state.trading.set_keep("iron", 500)
	var rows := await _open_port()
	panel.refresh()
	assert_eq(game.state.trading.keep["iron"], 500)
	assert_eq(int(rows.keep_boxes["iron"].value), 500)
	assert_eq(rows.keep_boxes["iron"].max_value, 500.0)


func test_setting_a_keep_box_to_zero_changes_keep_and_spare_value_at_once() -> void:
	game.state.stock.add("platinum", 30.0)
	var rows := await _open_port()
	var before: String = rows.spare_label.text
	rows.keep_boxes["platinum"].value = 0
	assert_eq(game.state.trading.keep["platinum"], 0)
	assert_ne(rows.spare_label.text, before)
	assert_eq(rows.spare_label.text, "Spare stock is worth " + Money.text(game.state.trading.spare_value(game.state)))


func test_call_button_is_disabled_with_the_reason_then_calls() -> void:
	for material in game.state.market.materials():
		game.state.trading.set_keep(material, 1000)
	var rows := await _open_port()
	assert_true(rows.call_button.disabled)
	assert_true(rows.reason_label.visible)
	assert_eq(rows.reason_label.text, game.state.trading.check_call(game.state))
	game.state.trading.set_keep("platinum", 0)
	game.state.stock.add("platinum", 30.0)
	panel.refresh()
	await wait_process_frames(2)
	assert_false(rows.call_button.disabled)
	assert_false(rows.reason_label.visible)
	panel._scroll.ensure_control_visible(rows.call_button)
	await wait_process_frames(2)
	_click(rows.call_button.get_global_rect().get_center())
	assert_eq(game.state.freighter.status, "coming")
	assert_true(rows.call_button.disabled)
	assert_true(rows.reason_label.visible)
	assert_eq(rows.reason_label.text, "A freighter is already on its way")
	assert_null(_focus_owner())


func test_calling_while_paused_shows_the_freighter_alert_at_once() -> void:
	game.state.stock.add("platinum", 30.0)
	var rows := await _open_port()
	var hud: Node = game.get_node("UI/Hud")
	assert_eq(game.clock.speed, "paused")
	assert_false(hud._alerts.has_node("freighter_coming"))
	panel._scroll.ensure_control_visible(rows.call_button)
	await wait_process_frames(2)
	_click(rows.call_button.get_global_rect().get_center())
	assert_true(hud._alerts.has_node("freighter_coming"))


func test_clicking_into_a_box_selects_it_all_and_typing_replaces_it() -> void:
	var rows := await _open_port()
	var box: SpinBox = rows.keep_boxes["iron"]
	await _click_into(box)
	assert_eq(_focus_owner(), box.get_line_edit())
	assert_eq(box.get_line_edit().get_selected_text(), "40")
	_type("12")
	assert_eq(box.get_line_edit().text, "12")


func test_stepping_does_not_overwrite_or_rebuild_a_box_being_typed_in() -> void:
	var rows := await _open_port()
	var box: SpinBox = rows.keep_boxes["iron"]
	await _click_into(box)
	_type("12")
	game.state.step()
	game.stepped.emit()
	await wait_process_frames(2)
	assert_eq(panel._trade_rows, rows)
	assert_eq(box.get_line_edit().text, "12")
	assert_eq(_focus_owner(), box.get_line_edit())


func test_enter_and_escape_keep_the_value_and_give_the_keys_back() -> void:
	var rows := await _open_port()
	var box: SpinBox = rows.keep_boxes["iron"]
	for entry in [[KEY_ENTER, "12"], [KEY_KP_ENTER, "13"], [KEY_ESCAPE, "14"]]:
		await _click_into(box)
		_type(entry[1])
		_key(entry[0])
		assert_null(_focus_owner(), entry[1])
		assert_eq(game.state.trading.keep["iron"], int(entry[1]))
		assert_true(panel.visible, "the panel stays open")
	game.set_speed("normal")
	_key(KEY_SPACE, 32)
	assert_eq(game.clock.speed, "paused")
	_key(KEY_ESCAPE)
	assert_false(panel.visible, "Escape works on the panel again")


func test_game_keys_go_to_the_box_while_typing() -> void:
	var rows := await _open_port()
	await _click_into(rows.keep_boxes["iron"])
	game.set_speed("normal")
	_key(KEY_SPACE, 32)
	_key(KEY_2, 50)
	assert_eq(game.clock.speed, "normal")


func test_digits_typed_into_a_keep_box_while_placing_are_all_kept() -> void:
	var rows := await _open_port()
	var tool: Node = game.get_node("PlacementTool")
	tool.start("habitat")
	await _click_into(rows.keep_boxes["iron"])
	_type("14")
	_key(KEY_ENTER)
	assert_eq(game.state.trading.keep["iron"], 14)
	assert_true(tool.placing)


func test_camera_does_not_pan_while_typing() -> void:
	var rows := await _open_port()
	await _click_into(rows.keep_boxes["iron"])
	var camera: Node3D = game.get_node("CameraRig")
	var start: Vector3 = camera.position
	var held := InputEventKey.new()
	held.keycode = KEY_UP
	held.pressed = true
	Input.parse_input_event(held)
	Input.flush_buffered_events()
	await wait_process_frames(5)
	assert_eq(camera.position, start)
	rows.keep_boxes["iron"].get_line_edit().release_focus()
	await wait_process_frames(5)
	assert_ne(camera.position, start)
	held = held.duplicate()
	held.pressed = false
	Input.parse_input_event(held)
	Input.flush_buffered_events()


func test_a_click_on_the_panel_keeps_the_value_and_leaves_the_box() -> void:
	var rows := await _open_port()
	var box: SpinBox = rows.keep_boxes["iron"]
	await _click_into(box)
	_type("12")
	_click(rows._price_labels["iron"].get_global_rect().get_center())
	assert_null(_focus_owner())
	assert_eq(game.state.trading.keep["iron"], 12)


func test_a_click_on_a_module_keeps_the_value_and_picks_the_module() -> void:
	var rows := await _open_port()
	await _click_into(rows.keep_boxes["iron"])
	_type("12")
	var target := _module_click_point()
	_click(target["point"])
	assert_null(_focus_owner())
	assert_eq(game.state.trading.keep["iron"], 12)
	assert_eq(panel._node_id, target["id"])


func test_a_click_where_a_scrolled_away_box_would_be_leaves_it() -> void:
	var rows := await _open_port()
	var box: SpinBox = rows.keep_boxes["platinum"]
	await _click_into(box)
	_type("2")
	panel._scroll.scroll_vertical = 100000
	await wait_process_frames(2)
	assert_false(panel._scroll.get_global_rect().has_point(box.get_global_rect().get_center()))
	_click(box.get_global_rect().get_center())
	assert_null(_focus_owner())
	assert_eq(game.state.trading.keep["platinum"], 2)


func test_scrolling_over_a_box_scrolls_the_panel_and_changes_no_amount() -> void:
	var rows := await _open_port()
	var box: SpinBox = rows.keep_boxes["iron"]
	for typing in [false, true]:
		panel._scroll.scroll_vertical = 0
		await wait_process_frames(2)
		if typing:
			await _click_into(box)
		else:
			panel._scroll.ensure_control_visible(box)
		await wait_process_frames(2)
		var before: int = panel._scroll.scroll_vertical
		_click(box.get_line_edit().get_global_rect().get_center(), MOUSE_BUTTON_WHEEL_DOWN)
		await wait_process_frames(2)
		assert_gt(panel._scroll.scroll_vertical, before, "typing: %s" % typing)
		assert_eq(int(box.value), 40)
		assert_eq(game.state.trading.keep["iron"], 40)


func test_typed_value_applies_before_the_click_outside_acts() -> void:
	var layer: CanvasLayer = add_child_autofree(CanvasLayer.new())
	layer.layer = 128
	var row := HBoxContainer.new()
	layer.add_child(row)
	var box := AmountBox.new()
	box.max_value = 100
	row.add_child(box)
	var button := Button.new()
	button.text = "Trade"
	button.focus_mode = Control.FOCUS_NONE
	row.add_child(button)
	var seen: Array[int] = []
	button.pressed.connect(func() -> void: seen.append(int(box.value)))
	await wait_process_frames(2)
	_click(box.get_line_edit().get_global_rect().get_center())
	await wait_process_frames(1)
	_type("37")
	_click(button.get_global_rect().get_center())
	assert_eq(seen, [37])
	assert_null(_focus_owner())


func _add_amount_box(held: int) -> SpinBox:
	var layer: CanvasLayer = add_child_autofree(CanvasLayer.new())
	layer.layer = 128
	var box := AmountBox.new()
	box.max_value = 100
	box.value = held
	layer.add_child(box)
	return box


func _arrow_point(box: SpinBox, height: float) -> Vector2:
	var rect := box.get_global_rect()
	var x := (box.get_line_edit().get_global_rect().end.x + rect.end.x) / 2.0
	return Vector2(x, rect.position.y + rect.size.y * height)


func test_an_arrow_click_applies_what_was_typed_then_steps() -> void:
	var box := _add_amount_box(41)
	await wait_process_frames(2)
	for entry in [[0.25, 13], [0.75, 11]]:
		_click(box.get_line_edit().get_global_rect().get_center())
		await wait_process_frames(2)
		_type("12")
		_click(_arrow_point(box, entry[0]))
		await wait_process_frames(2)
		assert_eq(int(box.value), entry[1])
		assert_eq(box.get_line_edit().text, str(entry[1]))
		assert_null(_focus_owner())


func test_an_arrow_click_leaves_nothing_focused() -> void:
	var box := _add_amount_box(41)
	await wait_process_frames(2)
	for entry in [[0.25, 42], [0.75, 41]]:
		_click(_arrow_point(box, entry[0]))
		await wait_process_frames(2)
		assert_eq(int(box.value), entry[1])
		assert_eq(box.get_line_edit().text, str(entry[1]))
		assert_null(_focus_owner())
	_click(Vector2(600, 600))
	assert_eq(int(box.value), 41)


func test_a_typed_fraction_or_negative_number_ends_up_whole_and_in_range() -> void:
	var box := _add_amount_box(41)
	await wait_process_frames(2)
	for entry in [["12.7", 13], ["12.2", 12], ["-5", 0]]:
		_click(box.get_line_edit().get_global_rect().get_center())
		await wait_process_frames(2)
		_type(entry[0])
		_click(Vector2(600, 600))
		assert_eq(box.value, float(entry[1]), entry[0])
		assert_eq(box.get_line_edit().text, str(entry[1]))


func test_amount_box_keeps_whole_numbers_within_its_range() -> void:
	var rows := await _open_port()
	var box: SpinBox = rows.keep_boxes["iron"]
	for entry in [["999", "60"], ["999", "60"], ["7", "7"]]:
		await _click_into(box)
		_type(entry[0])
		_key(KEY_ENTER)
		assert_eq(box.get_line_edit().text, entry[1])
		assert_eq(game.state.trading.keep["iron"], int(entry[1]))


func test_a_lower_keep_amount_is_shown_without_being_cut_down() -> void:
	var rows := await _open_port()
	game.state.trading.set_keep("iron", 500)
	panel.refresh()
	game.state.trading.set_keep("iron", 5)
	panel.refresh()
	assert_eq(game.state.trading.keep["iron"], 5)
	assert_eq(int(rows.keep_boxes["iron"].value), 5)
	assert_eq(rows.keep_boxes["iron"].max_value, 60.0)


func test_panel_stays_inside_the_window_and_scrolls() -> void:
	await _open_port()
	var rect: Rect2 = panel.get_global_rect()
	assert_gte(rect.position.y, game.get_node("UI/Hud").bar_bottom())
	assert_lte(rect.end.y, 648.0)
	assert_gt(panel._list.size.y, panel._scroll.size.y)


func test_longest_texts_wrap_inside_the_panel() -> void:
	game.state.hour = 0
	game.state.market._trade["prices"]["magnesium"] = 13.5
	_set_waves("magnesium", PI / 2.0)
	for material in game.state.market.materials():
		game.state.trading.set_keep(material, 100000)
	game.state.storage.add("hydrogen", 100000.0)
	var rows := await _open_port()
	assert_eq(rows._price_labels["magnesium"].text, "Magnesium  25.3 M, 25% above normal")
	rows.reason_label.text = "Your spare stock is worth 1.20 B. A freighter needs 3.00 B"
	await wait_process_frames(3)
	var inside: Rect2 = panel._scroll.get_global_rect()
	var right: float = inside.end.x - panel._scroll.get_v_scroll_bar().size.x
	for control in rows.find_children("*", "Control", true, false):
		if control.get_parent() is SpinBox:
			continue
		assert_lte(control.get_global_rect().end.x, right + 0.5, str(control))
	assert_eq(panel.size.x, panel.WIDTH)
	assert_gt(rows._price_labels["magnesium"].get_line_count(), 1)
