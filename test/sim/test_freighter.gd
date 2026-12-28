extends GutTest

const Helpers = preload("res://test/sim/helpers.gd")
const MATERIALS := ["hydrogen", "nitrogen", "argon", "iron", "nickel", "magnesium", "silicon", "aluminum"]


func _called(state: GameState) -> GameState:
	state.stock.add("platinum", 30.0)
	assert_eq(state.trading.call_freighter(state), "")
	return state


func _step(state: GameState, hours: int) -> void:
	for i in hours:
		state.step()


func _step_until_docked(state: GameState) -> int:
	var steps := 0
	while state.freighter.status != "docked" and steps < 200:
		state.step()
		steps += 1
	return steps


func _listed_materials(freighter: Freighter) -> Array:
	return freighter.cargo.keys().filter(func(item: String) -> bool: return item != "module_part" and item != "robot")


func _amounts(freighter: Freighter) -> Dictionary:
	var amounts := {}
	for item in freighter.cargo:
		amounts[item] = freighter.cargo[item]["amount"]
	return amounts


# The crew of 3 staffs the dock, refinery and assembly, so the port stands idle.
func _waiting() -> GameState:
	var state := _called(Helpers.trading_state())
	state.crew = 3
	_step(state, state.freighter.hours_left)
	assert_eq(state.freighter.status, "waiting")
	return state


func test_a_new_run_has_no_freighter() -> void:
	var freighter := Helpers.new_state().freighter
	assert_eq(freighter.status, "")
	assert_eq(freighter.hours_left, 0)
	assert_eq(freighter.visits, 0)
	assert_eq_deep(freighter.prices, {})
	assert_eq_deep(freighter.cargo, {})
	assert_eq(freighter.run_seed, 1)


func test_a_called_freighter_docks_after_the_drawn_hours() -> void:
	var state := _called(Helpers.trading_state())
	var hours := state.freighter.hours_left
	assert_between(hours, 40, 60)
	_step(state, hours - 1)
	assert_eq(state.freighter.status, "coming")
	assert_eq(state.freighter.hours_left, 1)
	state.step()
	assert_eq(state.freighter.status, "docked")
	assert_eq(state.freighter.hours_left, 0)


func test_it_comes_even_if_the_stock_is_gone() -> void:
	var state := _called(Helpers.trading_state())
	state.stock.items["platinum"] = 0.0
	assert_between(_step_until_docked(state), 40, 60)
	assert_eq(state.freighter.status, "docked")


func test_arrival_hours_stay_in_range_and_vary() -> void:
	var trade: Dictionary = Balance.load_default()["trade"]
	var seen := {}
	for seed in 50:
		var freighter := Freighter.new(trade, seed)
		freighter.set_out()
		assert_eq(freighter.status, "coming")
		assert_between(freighter.hours_left, 40, 60)
		seen[freighter.hours_left] = true
	assert_gt(seen.size(), 1)


func test_prices_are_the_market_s_at_the_docking_hour() -> void:
	var state := _called(Helpers.trading_state())
	_step_until_docked(state)
	assert_eq(state.freighter.prices.size(), state.market.materials().size())
	for material in state.market.materials():
		assert_eq(state.freighter.prices[material], state.market.price(material, state.hour), material)


func test_the_cargo_has_parts_robots_and_three_materials() -> void:
	var trade: Dictionary = Balance.load_default()["trade"]
	var market := Market.new(trade, 1)
	var trend := market.supply_trend(1000)
	var listed := {}
	for seed in 50:
		var freighter := Freighter.new(trade, seed)
		freighter.set_out()
		freighter.hours_left = 1
		freighter.step(true, market, 1000)
		var cargo := freighter.cargo
		assert_between(cargo["module_part"]["amount"], 5, 15)
		assert_typeof(cargo["module_part"]["amount"], TYPE_INT)
		assert_almost_eq(cargo["module_part"]["price"], 130.0 * trend, 0.0001)
		assert_between(cargo["robot"]["amount"], 0, 2)
		assert_typeof(cargo["robot"]["amount"], TYPE_INT)
		assert_almost_eq(cargo["robot"]["price"], 500.0 * trend, 0.0001)
		var materials := _listed_materials(freighter)
		assert_eq(materials.size(), 3)
		for material in materials:
			assert_has(MATERIALS, material)
			assert_between(cargo[material]["amount"], 10, 20)
			assert_typeof(cargo[material]["amount"], TYPE_INT)
			var price := 40.0 * trend if material == "argon" else 2.0 * market.price(material, 1000)
			assert_almost_eq(cargo[material]["price"], price, 0.0001, material)
			listed[material] = true
	assert_eq(listed.size(), MATERIALS.size())
	assert_eq(trade["cargo"]["materials"]["choices"].size(), MATERIALS.size())


func test_a_robot_amount_of_zero_stays_listed() -> void:
	var trade: Dictionary = Balance.load_default()["trade"]
	trade["cargo"]["robot"]["amount"] = [0, 0]
	var freighter := Freighter.new(trade, 1)
	freighter.set_out()
	freighter.hours_left = 1
	freighter.step(true, Market.new(trade, 1), 0)
	assert_eq(freighter.cargo["robot"]["amount"], 0)


func test_the_same_seed_and_visit_bring_the_same_freighter() -> void:
	var early := _called(Helpers.trading_state())
	var late := Helpers.trading_state()
	_step(late, 100)
	_called(late)
	assert_eq(late.freighter.hours_left, early.freighter.hours_left)
	_step_until_docked(early)
	_step_until_docked(late)
	assert_eq_deep(_amounts(late.freighter), _amounts(early.freighter))
	assert_eq_deep(late.freighter.cargo.keys(), early.freighter.cargo.keys())


func test_a_second_visit_differs_from_the_first() -> void:
	var state := _called(Helpers.trading_state())
	var first_hours := state.freighter.hours_left
	_step_until_docked(state)
	var first := _amounts(state.freighter)
	state.freighter.leave()
	_called(state)
	assert_eq(state.freighter.visits, 2)
	var second_hours := state.freighter.hours_left
	_step_until_docked(state)
	assert_ne([second_hours, _amounts(state.freighter)], [first_hours, first])


func test_calling_never_draws_from_the_run_s_generator() -> void:
	var state := Helpers.trading_state()
	var rng_state := state.rng.state
	Helpers.dock_freighter(state)
	assert_eq(state.rng.state, rng_state)


func test_leaving_clears_the_visit_but_not_the_count() -> void:
	var state := Helpers.trading_state()
	Helpers.dock_freighter(state)
	state.freighter.leave()
	assert_eq(state.freighter.status, "")
	assert_eq(state.freighter.hours_left, 0)
	assert_eq_deep(state.freighter.prices, {})
	assert_eq_deep(state.freighter.cargo, {})
	assert_eq(state.freighter.visits, 1)
	assert_eq(state.freighter.run_seed, 1)


func test_time_stands_still_while_docked() -> void:
	var state := Helpers.trading_state()
	Helpers.dock_freighter(state)
	var before := state.to_save()
	_step(state, 5)
	assert_eq_deep(state.to_save(), before)


func test_it_waits_for_a_port_that_is_not_running() -> void:
	var state := _waiting()
	assert_eq(state.freighter.hours_left, 48)
	state.crew = 12
	state.step()
	assert_eq(state.freighter.status, "docked")
	assert_eq(state.freighter.hours_left, 0)


func test_it_leaves_after_waiting_too_long() -> void:
	var state := _waiting()
	_step(state, 47)
	assert_eq(state.freighter.status, "waiting")
	assert_eq(state.freighter.hours_left, 1)
	state.step()
	assert_eq(state.freighter.status, "")
	assert_eq(state.trading.trades, 0)


func test_winning_on_the_docking_step_leaves_it_undocked() -> void:
	var state := Helpers.trading_state()
	var ids := {"metal_storage": state.layout.built_nodes("metal_storage")[0].id, "gas_storage": state.layout.built_nodes("gas_storage")[0].id}
	state.assembled["electrolysis_plant"] = 1
	assert_eq(state.place(ids["metal_storage"], 3, 3, "electrolysis_plant"), "")
	state.assembled["habitat"] = 1
	assert_eq(state.place(ids["gas_storage"], 1, 2, "habitat"), "")
	Helpers.finish_construction(state)
	state.cradle_ice = 3000.0
	state.storage.add("nitrogen", 60.0)
	_called(state)
	_step(state, state.freighter.hours_left - 1)
	state.comets.passes[1]["leaves"] = state.hour + 1
	state.step()
	assert_eq(state.outcome, "won")
	assert_eq(state.freighter.status, "coming")
