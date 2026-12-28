extends GutTest

const Helpers = preload("res://test/sim/helpers.gd")

var state: GameState
var ids: Dictionary


func before_each() -> void:
	state = Helpers.new_state()
	ids = Helpers.place_starter(state)
	Helpers.finish_construction(state)


func _steps(count: int) -> void:
	for i in count:
		state.step()


func test_refines_most_stored_metal() -> void:
	state.storage.add("iron", 10.0)
	state.storage.add("nickel", 4.0)
	var before := state.stock.amount("iron")
	state.production.refine(1.0, state.storage, state.stock)
	assert_eq(state.stock.amount("iron") - before, 2.0)
	assert_eq(state.storage.amount("iron"), 8.0)


func test_argon_needed_for_aluminum() -> void:
	state.storage.add("aluminum", 10.0)
	state.storage.add("iron", 2.0)
	state.production.refine(1.0, state.storage, state.stock)
	assert_eq(state.stock.amount("iron"), 2.0)
	assert_eq(state.stock.amount("aluminum"), 0.0)
	state.stock.add("argon", 1.0)
	state.production.refine(1.0, state.storage, state.stock)
	assert_eq(state.stock.amount("aluminum"), 2.0)
	assert_almost_eq(state.stock.amount("argon"), 1.0 - 2.0 / 30.0, 0.0001)


func test_argon_limits_amount_refined() -> void:
	state.storage.add("aluminum", 10.0)
	state.stock.add("argon", 0.05)
	state.production.refine(1.0, state.storage, state.stock)
	assert_almost_eq(state.stock.amount("aluminum"), 1.5, 0.0001)
	assert_almost_eq(state.stock.amount("argon"), 0.0, 0.0001)


func test_refinery_off_without_operator() -> void:
	state.storage.add("iron", 10.0)
	state.production.refine(0.0, state.storage, state.stock)
	assert_eq(state.storage.amount("iron"), 10.0)
	assert_eq(state.stock.amount("iron"), 0.0)


func test_refinery_stops_when_storage_empty() -> void:
	state.production.refine(1.0, state.storage, state.stock)
	assert_eq(state.stock.amount("iron"), 0.0)


func test_refine_takes_only_what_is_left() -> void:
	state.storage.add("iron", 1.0)
	state.production.refine(1.0, state.storage, state.stock)
	assert_eq(state.stock.amount("iron"), 1.0)
	assert_eq(state.storage.amount("iron"), 0.0)


func test_full_metal_is_skipped_for_the_next_one() -> void:
	state.stock.add("iron", 60.0)
	state.storage.add("iron", 20.0)
	state.storage.add("nickel", 5.0)
	state.production.refine(1.0, state.storage, state.stock)
	assert_eq(state.stock.amount("iron"), 60.0)
	assert_eq(state.stock.amount("nickel"), 2.0)
	assert_eq(state.storage.amount("iron"), 20.0)


func test_refinery_never_passes_the_limit() -> void:
	state.stock.add("iron", 59.0)
	state.storage.add("iron", 10.0)
	state.production.refine(1.0, state.storage, state.stock)
	assert_eq(state.stock.amount("iron"), 60.0)
	assert_eq(state.storage.amount("iron"), 9.0)


func test_metal_over_the_limit_is_kept_and_not_refined() -> void:
	state.stock.add("iron", 80.0)
	state.storage.add("iron", 10.0)
	state.production.refine(1.0, state.storage, state.stock)
	assert_eq(state.stock.amount("iron"), 80.0)
	assert_eq(state.storage.amount("iron"), 10.0)


func test_magnesium_at_its_limit_uses_no_argon() -> void:
	state.stock.add("magnesium", 60.0)
	state.stock.add("argon", 1.0)
	state.storage.add("magnesium", 10.0)
	state.production.refine(1.0, state.storage, state.stock)
	assert_eq(state.stock.amount("magnesium"), 60.0)
	assert_eq(state.storage.amount("magnesium"), 10.0)
	assert_eq(state.stock.amount("argon"), 1.0)


func test_factory_makes_module_part() -> void:
	state.stock.add("iron", 3.0)
	state.stock.add("aluminum", 1.0)
	state.stock.add("silicon", 1.0)
	assert_eq(state.queue_item("factory", "module_part"), "")
	_steps(3)
	assert_eq(state.stock.amount("module_part"), 0.0)
	_steps(1)
	assert_eq(state.stock.amount("module_part"), 1.0)


func test_job_waits_for_all_inputs() -> void:
	state.stock.add("iron", 3.0)
	state.stock.add("silicon", 1.0)
	state.stock.add("module_part", 2.0)
	state.queue_item("factory", "module_part")
	state.queue_item("assembly", "junction")
	_steps(10)
	assert_eq(state.stock.amount("iron"), 3.0)
	assert_eq(state.stock.amount("silicon"), 1.0)
	assert_eq(state.assembled.get("junction", 0), 1)
	assert_eq(state.production.queues["factory"].size(), 1)


func test_assembly_builds_module_for_placing() -> void:
	state.stock.add("module_part", 12.0)
	state.stock.add("platinum", 2.0)
	state.queue_item("assembly", "electrolysis_plant")
	_steps(50)
	assert_eq(state.assembled["electrolysis_plant"], 1)
	assert_true(state.can_place("electrolysis_plant"))


func test_battery_halves_speed() -> void:
	state.stock.add("iron", 3.0)
	state.stock.add("aluminum", 1.0)
	state.stock.add("silicon", 1.0)
	state.queue_item("factory", "module_part")
	for i in 7:
		var job := state.production.work("factory", 0.5, state.stock)
		assert_true(job.is_empty())
	assert_eq(state.production.work("factory", 0.5, state.stock)["item"], "module_part")


func test_zero_speed_does_not_start_job() -> void:
	state.stock.add("iron", 3.0)
	state.stock.add("aluminum", 1.0)
	state.stock.add("silicon", 1.0)
	state.queue_item("factory", "module_part")
	state.production.work("factory", 0.0, state.stock)
	assert_eq(state.stock.amount("iron"), 3.0)


func test_new_ship_and_robot_join() -> void:
	state.stock.add("module_part", 8.0)
	state.stock.add("magnesium", 4.0)
	state.stock.add("silicon", 4.0)
	state.queue_item("assembly", "mining_ship")
	state.queue_item("assembly", "robot")
	_steps(40)
	assert_eq(state.fleet.ships.size(), 5)
	assert_eq(state.robots, 20)
	_steps(16)
	assert_eq(state.robots, 21)


func test_repair_jumps_queue() -> void:
	state.stock.add("module_part", 7.0)
	state.queue_item("assembly", "habitat")
	state.queue_item("assembly", "gas_storage")
	_steps(5)
	var docked: MiningShip = null
	for each_ship in state.fleet.ships:
		if each_ship.state == "docked":
			docked = each_ship
	assert_not_null(docked)
	docked.condition = 0.5
	state.request_repair(docked.id)
	state.step()
	assert_eq(state.production.current["assembly"]["item"], "ship_repair")
	assert_eq(state.production.queues["assembly"], ["habitat", "gas_storage"])
	_steps(10)
	assert_eq(docked.condition, 1.0)
	assert_false(docked.repair_requested)


func test_repair_not_queued_twice() -> void:
	state.stock.items.erase("module_part")
	var docked: MiningShip = state.fleet.ships[0]
	docked.state = "docked"
	docked.bay = 0
	docked.repair_requested = true
	_steps(3)
	var repairs := 0
	for entry in state.production.queues["assembly"]:
		if entry.begins_with("ship_repair:"):
			repairs += 1
	assert_eq(repairs, 1)


func test_repairs_stay_in_order_requested() -> void:
	state.production.queues["assembly"].append("habitat")
	state.production.add_repair(2)
	state.production.add_repair(1)
	assert_eq(state.production.queues["assembly"], ["ship_repair:2", "ship_repair:1", "habitat"])


func test_queue_refusals() -> void:
	assert_eq(state.queue_item("factory", "habitat"), "Factory can't make that")
	assert_eq(state.queue_item("assembly", "module_part"), "Assembly can't make that")
	assert_eq(state.queue_item("assembly", "ship_repair"), "Assembly can't make that")
	assert_eq(state.queue_item("refinery", "iron"), "No such building")


func test_remove_queued() -> void:
	state.queue_item("factory", "frame_piece")
	state.queue_item("factory", "module_part")
	state.remove_queued("factory", 0)
	assert_eq(state.production.queues["factory"], ["module_part"])
	state.remove_queued("factory", 5)
	state.remove_queued("factory", -1)
	assert_eq(state.production.queues["factory"].size(), 1)


func test_repair_entry_cannot_be_removed() -> void:
	state.production.add_repair(0)
	state.remove_queued("assembly", 0)
	assert_eq(state.production.queues["assembly"].size(), 1)


func test_blocked_first_item_is_not_skipped() -> void:
	state.stock.add("iron", 7.0)
	state.stock.add("nickel", 1.0)
	state.stock.add("silicon", 1.0)
	state.queue_item("factory", "module_part")
	state.queue_item("factory", "frame_piece")
	var frames_before := state.stock.amount("frame_piece")
	_steps(10)
	assert_eq(state.stock.amount("iron"), 7.0)
	assert_eq(state.stock.amount("nickel"), 1.0)
	assert_eq(state.stock.amount("silicon"), 1.0)
	assert_true(state.production.current["factory"].is_empty())
	assert_eq(state.production.queues["factory"], ["module_part", "frame_piece"])
	assert_eq(state.stock.amount("frame_piece"), frames_before)


func _docked_worn_ship() -> MiningShip:
	var docked: MiningShip = state.fleet.ships[0]
	docked.state = "docked"
	docked.bay = 0
	docked.condition = 0.5
	return docked


func test_repair_refused_at_full_condition() -> void:
	var docked := _docked_worn_ship()
	docked.condition = 1.0
	assert_eq(state.request_repair(docked.id), "Already in full condition")
	assert_false(docked.repair_requested)


func test_repair_refused_without_a_built_assembly() -> void:
	var bare := Helpers.new_state()
	var worn: MiningShip = bare.fleet.ships[0]
	worn.condition = 0.5
	assert_eq(bare.request_repair(worn.id), "Build an assembly first")
	assert_false(worn.repair_requested)


func test_cancel_before_start_removes_queue_entry_and_ship_leaves() -> void:
	var docked := _docked_worn_ship()
	docked.assignment = {"site": "asteroids", "materials": ["iron"]}
	docked.docked_hours = 0
	assert_eq(state.request_repair(docked.id), "")
	state.queue_item("assembly", "habitat")
	state.step()
	assert_true(state.production.queues["assembly"].has("ship_repair:" + str(docked.id)))
	assert_eq(state.cancel_repair(docked.id), "")
	assert_false(docked.repair_requested)
	assert_false(state.production.queues["assembly"].has("ship_repair:" + str(docked.id)))
	assert_eq(state.production.queues["assembly"], ["habitat"])
	_steps(30)
	assert_ne(docked.state, "docked")


func test_cancel_before_the_ship_is_docked_just_clears_the_request() -> void:
	var away: MiningShip = state.fleet.ships[0]
	away.state = "working"
	away.condition = 0.5
	assert_eq(state.request_repair(away.id), "")
	assert_eq(state.cancel_repair(away.id), "")
	assert_false(away.repair_requested)


func test_cancel_after_the_repair_started_is_refused() -> void:
	var docked := _docked_worn_ship()
	state.stock.add("module_part", 1.0)
	state.request_repair(docked.id)
	state.step()
	assert_eq(state.production.current["assembly"]["item"], "ship_repair")
	assert_eq(state.cancel_repair(docked.id), "The repair has already started")
	assert_true(docked.repair_requested)


func test_cancel_without_a_request_is_refused() -> void:
	assert_eq(state.cancel_repair(0), "No repair requested")


func test_assembly_queues_one_trade_port() -> void:
	var fresh := Helpers.new_state()
	assert_eq(fresh.queue_item("assembly", "trade_port"), "")
	assert_eq(fresh.production.queues["assembly"], ["trade_port"])


func test_second_trade_port_refused_while_one_is_queued() -> void:
	var fresh := Helpers.new_state()
	fresh.queue_item("assembly", "trade_port")
	assert_eq(fresh.queue_item("assembly", "trade_port"), "You only need one trade port")
	assert_eq(fresh.production.queues["assembly"], ["trade_port"])


func test_second_trade_port_refused_while_one_is_being_made() -> void:
	var fresh := Helpers.new_state()
	fresh.stock.add("module_part", 10.0)
	fresh.stock.add("nickel", 4.0)
	fresh.queue_item("assembly", "trade_port")
	fresh.production.work("assembly", 1.0, fresh.stock)
	assert_eq(fresh.production.current["assembly"]["item"], "trade_port")
	assert_eq(fresh.queue_item("assembly", "trade_port"), "You only need one trade port")


func test_second_trade_port_refused_while_one_waits_to_be_placed() -> void:
	var fresh := Helpers.new_state()
	fresh.assembled["trade_port"] = 1
	assert_eq(fresh.queue_item("assembly", "trade_port"), "You only need one trade port")


func test_second_trade_port_refused_while_one_is_under_construction() -> void:
	var fresh := Helpers.new_state()
	var ids := Helpers.place_starter(fresh)
	fresh.assembled["trade_port"] = 1
	assert_eq(fresh.place(ids["assembly"], 0, 2, "trade_port"), "")
	assert_eq(fresh.queue_item("assembly", "trade_port"), "You only need one trade port")


func test_second_trade_port_refused_once_one_is_built() -> void:
	var trading := Helpers.trading_state()
	assert_eq(trading.queue_item("assembly", "trade_port"), "You only need one trade port")
