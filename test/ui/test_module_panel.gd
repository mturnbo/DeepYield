extends GutTest

const Helpers = preload("res://test/sim/helpers.gd")
const ModulePanel = preload("res://game/ui/module_panel.gd")
const WorldPicker = preload("res://game/view/world_picker.gd")

var game: Node
var panel: Node
var ids: Dictionary
var original_size: Vector2i


func before_each() -> void:
	original_size = get_tree().root.size
	game = add_child_autofree(load("res://game/main.tscn").instantiate())
	panel = game.get_node("UI/ModulePanel")
	ids = Helpers.place_starter(game.state)


func after_each() -> void:
	get_tree().root.size = original_size
	await get_tree().process_frame


func _mouse_event(pressed: bool, position: Vector2) -> InputEventMouseButton:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	event.position = position
	return event


func _finish_building() -> void:
	Helpers.finish_construction(game.state)
	game.state.step()


func test_status_under_construction_shows_percent() -> void:
	game.state.step()
	var progress: float = game.state.construction.progress(ids["factory"])
	assert_eq(ModulePanel.status_text(game.state, ids["factory"]), "Under construction %d%%" % int(progress * 100.0))


func test_status_no_operator() -> void:
	_finish_building()
	game.state.power.operated[ids["factory"]] = false
	assert_eq(ModulePanel.status_text(game.state, ids["factory"]), "No operator")


func test_status_no_power() -> void:
	_finish_building()
	game.state.power.powered[ids["factory"]] = false
	game.state.power.on_battery = false
	assert_eq(ModulePanel.status_text(game.state, ids["factory"]), "No power")


func test_status_on_battery() -> void:
	_finish_building()
	game.state.power.on_battery = true
	assert_eq(ModulePanel.status_text(game.state, ids["factory"]), "On battery")


func test_status_running() -> void:
	_finish_building()
	assert_eq(ModulePanel.status_text(game.state, ids["factory"]), "Running")


func test_status_uncrewed_module_without_power_says_no_power() -> void:
	_finish_building()
	game.state.power.powered[ids["gas_storage"]] = false
	assert_eq(ModulePanel.status_text(game.state, ids["gas_storage"]), "No power")


func test_nearest_node_picks_closest_within_half_size() -> void:
	var first: PlatformNode = game.state.layout.node(ids["command"])
	assert_eq(WorldPicker.nearest_node(game.state, first.center + Vector2(first.size / 2.0 - 1.0, 0)).id, ids["command"])


func test_nearest_node_misses_outside_half_size() -> void:
	var first: PlatformNode = game.state.layout.node(ids["command"])
	assert_null(WorldPicker.nearest_node(game.state, first.center + Vector2(first.size / 2.0 + 1.0, 0)))


func test_nearest_node_chooses_closer_of_two() -> void:
	var near: PlatformNode = game.state.layout.node(ids["factory"])
	var picked := WorldPicker.nearest_node(game.state, near.center + Vector2(2, 2))
	assert_eq(picked.id, ids["factory"])


func test_open_replaces_previous_panel() -> void:
	panel.open(ids["factory"])
	panel.open(ids["refinery"])
	assert_true(panel.visible)
	assert_eq(panel._title_label.text, "Refinery")


func test_close_button_hides_panel() -> void:
	panel.open(ids["factory"])
	panel._close_button.pressed.emit()
	assert_false(panel.visible)


func test_escape_closes_panel() -> void:
	panel.open(ids["factory"])
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.pressed = true
	panel._unhandled_input(escape)
	assert_false(panel.visible)


func test_takes_in_and_puts_out_lines() -> void:
	panel.open(ids["refinery"])
	assert_eq(panel._takes_label.text, "Takes in: " + ModulePanel.FLOWS["refinery"]["in"])
	assert_eq(panel._puts_label.text, "Puts out: " + ModulePanel.FLOWS["refinery"]["out"])
	panel.open(ids["command"])
	assert_eq(panel._takes_label.text, "Takes in: " + ModulePanel.FLOWS["command"]["in"])


func test_every_kind_has_flow_lines() -> void:
	for kind in game.state.balance["modules"]:
		assert_true(ModulePanel.FLOWS.has(kind), kind)
	assert_eq(ModulePanel.FLOWS["junction"]["in"], "—")


func test_add_button_queues_module_part_and_remove_unqueues() -> void:
	_finish_building()
	for material in {"iron": 3, "aluminum": 1, "silicon": 1}:
		game.state.stock.add(material, 5.0)
	panel.open(ids["factory"])
	panel._add_buttons["module_part"].pressed.emit()
	assert_eq(game.state.production.queues["factory"], ["module_part"])
	assert_eq(panel._remove_buttons.size(), 1)
	panel._remove_buttons[0].pressed.emit()
	assert_eq(game.state.production.queues["factory"], [])
	assert_eq(panel._remove_buttons.size(), 0)


func test_queued_module_part_finishes() -> void:
	_finish_building()
	for material in {"iron": 3, "aluminum": 1, "silicon": 1}:
		game.state.stock.add(material, 5.0)
	panel.open(ids["factory"])
	panel._add_buttons["module_part"].pressed.emit()
	var parts_before: float = game.state.stock.amount("module_part")
	for i in 6:
		game.state.step()
	assert_eq(game.state.stock.amount("module_part"), parts_before + 1.0)


func test_current_job_shows_progress() -> void:
	_finish_building()
	for material in {"iron": 3, "aluminum": 1, "silicon": 1}:
		game.state.stock.add(material, 5.0)
	game.state.queue_item("factory", "module_part")
	game.state.queue_item("factory", "frame_piece")
	game.state.step()
	game.state.step()
	panel.open(ids["factory"])
	assert_eq(panel._job_label.text, "Making Module part")
	assert_gt(panel._job_bar.value, 0.0)
	assert_lt(panel._job_bar.value, 1.0)
	assert_eq(panel._remove_buttons.size(), 1)


func test_idle_factory_shows_idle() -> void:
	_finish_building()
	panel.open(ids["factory"])
	assert_eq(panel._job_label.text, "Idle")


func test_repair_entries_have_no_remove_button() -> void:
	_finish_building()
	game.state.production.add_repair(1)
	game.state.production.queues["assembly"].append("habitat")
	panel.open(ids["assembly"])
	assert_eq(panel._queue_rows.size(), 2)
	assert_eq(panel._queue_rows[0], "Ship repair — Ship 2")
	assert_eq(panel._remove_buttons.size(), 1)


func test_repair_job_in_progress_shows_ship() -> void:
	_finish_building()
	game.state.stock.add("module_part", 1.0)
	game.state.production.add_repair(0)
	game.state.step()
	panel.open(ids["assembly"])
	assert_eq(panel._job_label.text, "Ship repair — Ship 1")


func test_assembly_has_no_add_button_for_repair() -> void:
	panel.open(ids["assembly"])
	assert_false(panel._add_buttons.has("ship_repair"))
	assert_true(panel._add_buttons.has("habitat"))


func test_add_button_tooltip_lists_inputs_and_hours() -> void:
	panel.open(ids["factory"])
	assert_eq(panel._add_buttons["module_part"].tooltip_text, "3 iron, 1 aluminum, 1 silicon · 4 h")


func test_refusal_reason_shows_in_red() -> void:
	panel.open(ids["factory"])
	panel._on_add("habitat")
	assert_eq(panel._refusal_label.text, "Factory can't make that")
	assert_true(panel._refusal_label.visible)
	assert_eq(game.state.production.queues["factory"], [])


func test_refusal_clears_after_successful_add() -> void:
	panel.open(ids["factory"])
	panel._on_add("habitat")
	panel._on_add("frame_piece")
	assert_false(panel._refusal_label.visible)


func test_storage_rows_show_amounts_and_capacity() -> void:
	_finish_building()
	game.state.storage.add("iron", 12.0)
	panel.open(ids["metal_storage"])
	var capacity: float = game.state.storage.capacity("iron")
	assert_eq(panel._storage_rows.size(), 7)
	assert_eq(panel._storage_rows["iron"]["label"].text, "Iron  12 / %d u" % int(capacity))
	assert_eq(panel._storage_rows["iron"]["bar"].value, 12.0 / capacity)


func test_gas_storage_lists_three_gases() -> void:
	_finish_building()
	panel.open(ids["gas_storage"])
	assert_eq(panel._storage_rows.keys(), ["hydrogen", "helium", "nitrogen"])


func test_refresh_on_step_updates_storage() -> void:
	_finish_building()
	panel.open(ids["metal_storage"])
	game.state.storage.add("nickel", 5.0)
	game.stepped.emit()
	assert_eq(panel._storage_rows["nickel"]["label"].text, "Nickel  5 / %d u" % int(game.state.storage.capacity("nickel")))


func test_plant_shows_cradle_and_supply() -> void:
	_finish_building()
	var plant_id := _build_plant()
	game.state.cradle_ice = 120.0
	game.state.life.on_platform = 7
	panel.open(plant_id)
	assert_eq(panel._plant_label.text, "Cradle 120 / %d u\nSupplying 7 of %d people" % [int(game.state.cradle_capacity()), game.state.crew])


func _build_plant() -> int:
	game.state.stock.add("frame_piece", 10.0)
	game.state.assembled["electrolysis_plant"] = 1
	var placed := false
	for port in 4:
		placed = placed or game.state.place(ids["assembly"], port, 3, "electrolysis_plant") == ""
	assert_true(placed)
	Helpers.finish_construction(game.state)
	return game.state.layout.nodes.size() - 1


func test_is_click_within_slop_only() -> void:
	assert_true(WorldPicker.is_click(Vector2(10, 10), Vector2(12, 12)))
	assert_true(WorldPicker.is_click(Vector2(10, 10), Vector2(10, 10)))
	assert_false(WorldPicker.is_click(Vector2(10, 10), Vector2(40, 10)))


func test_picker_ignores_release_without_its_own_press() -> void:
	var picker: Node = game.get_node("WorldPicker")
	watch_signals(picker)
	picker._unhandled_input(_mouse_event(false, Vector2(500, 300)))
	assert_false(picker._pressed)
	assert_signal_not_emitted(picker, "node_clicked")
	picker._unhandled_input(_mouse_event(true, Vector2(500, 300)))
	assert_true(picker._pressed)
	picker._unhandled_input(_mouse_event(false, Vector2(900, 300)))
	assert_false(picker._pressed)
	assert_signal_not_emitted(picker, "node_clicked")


func test_stepping_keeps_the_same_buttons_when_nothing_changed() -> void:
	_finish_building()
	panel.open(ids["factory"])
	var button: Button = panel._add_buttons["module_part"]
	game.stepped.emit()
	game.state.step()
	game.stepped.emit()
	assert_same(panel._add_buttons["module_part"], button)
	assert_true(button.is_inside_tree())


func test_stepping_updates_status_and_job_bar_in_place() -> void:
	_finish_building()
	for material in {"iron": 3, "aluminum": 1, "silicon": 1}:
		game.state.stock.add(material, 5.0)
	game.state.queue_item("factory", "module_part")
	game.state.step()
	panel.open(ids["factory"])
	var bar: ProgressBar = panel._job_bar
	var before := bar.value
	game.state.step()
	game.stepped.emit()
	assert_same(panel._job_bar, bar)
	assert_gt(bar.value, before)
	game.state.power.on_battery = true
	game.stepped.emit()
	assert_eq(panel._status_label.text, "On battery")


func test_queue_change_rebuilds_rows() -> void:
	_finish_building()
	panel.open(ids["factory"])
	game.state.queue_item("factory", "frame_piece")
	game.stepped.emit()
	assert_eq(panel._queue_rows, ["Frame piece"])


func test_panel_leaves_the_side_panel_clear_when_a_fleet_row_is_long() -> void:
	var hud: Node = game.get_node("UI/Hud")
	var ship: MiningShip = game.state.fleet.ships[0]
	ship.state = "docked"
	ship.waiting_for_room = true
	hud.refresh()
	panel.open(ids["factory"])
	await get_tree().process_frame
	await get_tree().process_frame
	assert_lt(panel.get_global_rect().end.x, hud._side_panel.get_global_rect().position.x)


func test_assembly_panel_with_a_long_queue_stays_inside_the_window() -> void:
	get_tree().root.size = Vector2i(1152, 648)
	await get_tree().process_frame
	_finish_building()
	for i in 15:
		game.state.queue_item("assembly", "habitat")
	panel.open(ids["assembly"])
	await get_tree().process_frame
	await get_tree().process_frame
	var window := get_viewport().get_visible_rect()
	var bounds: Rect2 = panel.get_global_rect()
	assert_gte(bounds.position.y, game.get_node("UI/Hud").bar_bottom())
	assert_lte(bounds.end.y, window.end.y)
	assert_true(window.encloses(panel._title_label.get_global_rect()))
	assert_true(window.encloses(panel._close_button.get_global_rect()))
	assert_gt(panel._scroll.get_child(0).get_combined_minimum_size().y, panel._scroll.size.y)


func test_refinery_factory_and_assembly_show_refined_stock() -> void:
	_finish_building()
	game.state.stock.add("iron", 12.0)
	game.state.stock.add("argon", 5.0)
	game.state.stock.add("module_part", 7.0)
	panel.open(ids["refinery"])
	assert_eq(panel._stock_labels["iron"].text, "Iron  12 / 60")
	assert_eq(panel._stock_labels["argon"].text, "Argon  5")
	panel.open(ids["factory"])
	assert_eq(panel._stock_labels["module_part"].text, "Module part  7")
	assert_eq(panel._stock_labels["frame_piece"].text, "Frame piece  %d" % int(game.state.stock.amount("frame_piece")))
	panel.open(ids["assembly"])
	assert_eq(panel._stock_labels["module_part"].text, "Module part  7")
	assert_eq(panel._stock_labels["platinum"].text, "Platinum  0")


func test_refinery_metal_rows_show_the_limit() -> void:
	_finish_building()
	game.state.stock.add("iron", 42.0)
	game.state.stock.add("argon", 5.0)
	panel.open(ids["refinery"])
	assert_eq(panel._stock_labels["iron"].text, "Iron  42 / 60")
	assert_eq(panel._stock_labels["argon"].text, "Argon  5")
	panel.open(ids["factory"])
	assert_eq(panel._stock_labels["iron"].text, "Iron  42")


func test_stock_rows_update_in_place() -> void:
	_finish_building()
	panel.open(ids["refinery"])
	game.state.stock.add("nickel", 3.0)
	panel.refresh()
	assert_eq(panel._stock_labels["nickel"].text, "Nickel  3 / 60")


func test_blocked_queue_shows_the_exact_shortfall() -> void:
	_finish_building()
	game.state.stock.add("module_part", 3.0)
	game.state.stock.add("silicon", 1.0)
	game.state.queue_item("assembly", "habitat")
	panel.open(ids["assembly"])
	assert_true(panel._waiting_label.visible)
	assert_eq(panel._waiting_label.text, "Waiting for: 7 module parts, 3 silicon")


func test_waiting_text_names_a_single_part_and_the_metals_of_a_factory_recipe() -> void:
	_finish_building()
	game.state.stock.add("module_part", 5.0)
	game.state.queue_item("assembly", "gas_storage")
	game.state.queue_item("assembly", "robot")
	assert_eq(ModulePanel.waiting_text(game.state, "assembly"), "Waiting for: 1 module part")
	game.state.queue_item("factory", "module_part")
	game.state.stock.add("iron", 1.0)
	assert_eq(ModulePanel.waiting_text(game.state, "factory"), "Waiting for: 2 iron, 1 aluminum, 1 silicon")


func test_waiting_text_updates_when_stock_arrives() -> void:
	_finish_building()
	game.state.queue_item("assembly", "junction")
	panel.open(ids["assembly"])
	assert_eq(panel._waiting_label.text, "Waiting for: 2 module parts")
	game.state.stock.add("module_part", 1.0)
	panel.refresh()
	assert_eq(panel._waiting_label.text, "Waiting for: 1 module part")


func test_no_waiting_text_while_a_job_runs_or_the_queue_is_empty() -> void:
	_finish_building()
	panel.open(ids["assembly"])
	assert_false(panel._waiting_label.visible)
	game.state.stock.add("module_part", 2.0)
	game.state.queue_item("assembly", "junction")
	game.state.step()
	assert_false(game.state.production.current["assembly"].is_empty())
	assert_eq(ModulePanel.waiting_text(game.state, "assembly"), "")
	panel.open(ids["assembly"])
	assert_false(panel._waiting_label.visible)


func test_waiting_text_for_a_queued_repair_names_its_parts() -> void:
	_finish_building()
	game.state.production.add_repair(0)
	assert_eq(ModulePanel.waiting_text(game.state, "assembly"), "Waiting for: 1 module part")


func test_trade_port_shows_what_it_takes_in_and_puts_out() -> void:
	game.state.assembled["trade_port"] = 1
	assert_eq(game.state.place(ids["assembly"], 0, 2, "trade_port"), "")
	_finish_building()
	panel.open(game.state.layout.nodes.size() - 1)
	assert_eq(panel._takes_label.text, "Takes in: Refined metal and gas")
	assert_eq(panel._puts_label.text, "Puts out: Cash, module parts, robots and supplies")


func test_assembly_stock_includes_nickel() -> void:
	_finish_building()
	game.state.stock.add("nickel", 4.0)
	panel.open(ids["assembly"])
	assert_eq(panel._stock_labels["nickel"].text, "Nickel  4")
