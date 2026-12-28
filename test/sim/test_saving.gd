extends GutTest

const Helpers = preload("res://test/sim/helpers.gd")
const NOT_SAVED := {
	"GameState": ["balance", "rng", "_arrival_ship"],
	"PlatformLayout": ["_layout"], "PlatformNode": [], "Storage": ["_balance"], "Stock": [],
	"Construction": ["_robots_per_job"], "Power": ["_modules", "_power", "_arrival_ship_mw"],
	"LifeSupport": ["_beds_per_habitat", "_places_per_plant", "_people_per_ice", "_person_hours_per_nitrogen"],
	"Comets": ["_in_reach", "_forecast"], "Fleet": ["_mining", "_comets"], "MiningShip": [],
	"Production": ["_refinery", "_recipes"], "Market": ["_trade"], "Trading": ["_trade"],
	"Freighter": ["_trade"],
}


func _continued(state: GameState) -> GameState:
	var stored: Dictionary = bytes_to_var(var_to_bytes(state.to_save()))
	return GameState.from_save(Balance.load_default(), 1, stored)


func _assert_plays_out_the_same(state: GameState, hours: int) -> void:
	var continued := _continued(state)
	assert_eq_deep(continued.to_save(), state.to_save())
	for i in hours:
		state.step()
		continued.step()
	assert_eq_deep(continued.to_save(), state.to_save())


func _finished_starter() -> GameState:
	var state := Helpers.new_state()
	Helpers.place_starter(state)
	Helpers.finish_construction(state)
	return state


func _step(state: GameState, hours: int) -> void:
	for i in hours:
		state.step()


# A part is an object of the run. Listing its name in NOT_SAVED doesn't excuse it.
func _is_part(state: GameState, property_name: String) -> bool:
	return property_name != "rng" and typeof(state.get(property_name)) == TYPE_OBJECT


func _assert_part_is_saved(state: GameState, property_name: String, checked: Array) -> void:
	assert_true(checked.has(state.get(property_name)), "GameState.%s is missing from parts in this test" % property_name)
	assert_true(state.to_save().has(property_name), "GameState.%s is missing from to_save()" % property_name)


func test_continues_during_setup() -> void:
	var state := Helpers.new_state()
	Helpers.place_starter(state)
	_step(state, 10)
	assert_false(state.construction.sites.is_empty())
	_assert_plays_out_the_same(state, 300)


func test_continues_with_ships_out() -> void:
	var state := _finished_starter()
	assert_eq(state.assign_ship(0, "asteroids", ["iron", "aluminum"]), "")
	assert_eq(state.assign_ship(1, "asteroids", ["iron", "aluminum"]), "")
	assert_eq(state.assign_ship(2, "asteroids", ["silicon", "platinum"]), "")
	assert_eq(state.assign_ship(3, "nebula", ["nitrogen", "argon"]), "")
	_step(state, 30)
	var away := state.fleet.ships.filter(func(ship): return ship.state in ["outbound", "working", "inbound"])
	assert_false(away.is_empty())
	_assert_plays_out_the_same(state, 300)


func test_continues_while_towing() -> void:
	var state := Helpers.new_state()
	var ids := Helpers.place_starter(state)
	state.assembled["electrolysis_plant"] = 1
	assert_eq(state.place(ids["metal_storage"], 3, 3, "electrolysis_plant"), "")
	Helpers.finish_construction(state)
	state.comets.passes[0]["arrives"] = state.hour
	state.comets.passes[0]["leaves"] = state.hour + 200
	state.comets.passes[0]["distance"] = 1.0
	assert_eq(state.fetch_ice(0, 3000), "")
	_step(state, 45)
	assert_eq(state.fleet.ship(0).state, "towing")
	_assert_plays_out_the_same(state, 300)


func test_continues_during_a_repair() -> void:
	var state := _finished_starter()
	state.stock.add("module_part", 1.0)
	state.fleet.ship(0).condition = 0.5
	assert_eq(state.request_repair(0), "")
	var steps := 0
	while not state.production.repair_started(0) and steps < 20:
		state.step()
		steps += 1
	assert_true(state.production.repair_started(0))
	_assert_plays_out_the_same(state, 300)


func test_continues_on_battery() -> void:
	var state := _finished_starter()
	state.power.fuel_core_mwh = 0.0
	state.storage.take("hydrogen", state.storage.amount("hydrogen"))
	_step(state, 2)
	assert_true(state.power.on_battery)
	_assert_plays_out_the_same(state, 3)


func test_continues_on_hydrogen() -> void:
	var state := _finished_starter()
	state.power.fuel_core_mwh = 0.0
	state.storage.add("hydrogen", 60.0)
	_step(state, 5)
	_assert_plays_out_the_same(state, 300)


func _called_freighter() -> GameState:
	var state := Helpers.trading_state()
	state.stock.add("platinum", 30.0)
	assert_eq(state.trading.call_freighter(state), "")
	return state


func test_continues_with_a_freighter_coming() -> void:
	var state := _called_freighter()
	_step(state, 10)
	assert_eq(state.freighter.status, "coming")
	_assert_plays_out_the_same(state, 300)


func test_continues_with_a_freighter_waiting() -> void:
	var state := _called_freighter()
	state.crew = 3
	_step(state, state.freighter.hours_left + 5)
	assert_eq(state.freighter.status, "waiting")
	_assert_plays_out_the_same(state, 300)


func test_continues_with_a_freighter_docked() -> void:
	var state := Helpers.trading_state()
	Helpers.dock_freighter(state)
	var continued := _continued(state)
	assert_eq_deep(continued.to_save(), state.to_save())
	state.freighter.leave()
	continued.freighter.leave()
	_step(state, 300)
	_step(continued, 300)
	assert_eq_deep(continued.to_save(), state.to_save())


func test_a_save_from_before_trading_plays_on() -> void:
	var data := _finished_starter().to_save()
	data.erase("market")
	data.erase("freighter")
	data.erase("trading")
	var continued := GameState.from_save(Balance.load_default(), 1, data)
	assert_eq(continued.trading.cash, 12000.0)
	assert_eq(continued.freighter.status, "")
	var hour := continued.hour
	_step(continued, 100)
	assert_eq(continued.hour, hour + 100)
	assert_eq(continued.outcome, "")


func test_whole_numbers_stay_whole() -> void:
	var state := Helpers.new_state()
	Helpers.place_starter(state)
	state.step()
	var continued := _continued(state)
	assert_typeof(continued.hour, TYPE_INT)
	assert_typeof(continued.kits["command"], TYPE_INT)
	assert_typeof(continued.fleet.ship(0).hours_left, TYPE_INT)


func test_missing_values_keep_their_new_run_value() -> void:
	var data := Helpers.new_state().to_save()
	data.erase("robots")
	data.erase("production")
	data["power"].erase("battery_hours_left")
	var continued := GameState.from_save(Balance.load_default(), 1, data)
	assert_eq(continued.robots, 20)
	assert_eq(continued.production.queues["factory"].size(), 0)
	assert_eq(continued.power.battery_hours_left, 12.0)


func test_the_save_wins_over_the_seed() -> void:
	var data := Helpers.new_state().to_save()
	var continued := GameState.from_save(Balance.load_default(), 2, data)
	assert_eq_deep(continued.to_save(), data)


func test_a_save_is_a_copy() -> void:
	var state := Helpers.new_state()
	var data := state.to_save()
	state.kits["command"] = 9
	state.fleet.ship(0).condition = 0.1
	assert_eq(data["kits"]["command"], 1)
	assert_eq(data["fleet"]["ships"][0]["condition"], 1.0)


func test_every_value_is_saved_or_listed_as_not_saved() -> void:
	var state := Helpers.new_state()
	Helpers.place_starter(state)
	var parts := {
		"GameState": state, "PlatformLayout": state.layout, "PlatformNode": state.layout.node(0),
		"Storage": state.storage, "Stock": state.stock, "Construction": state.construction,
		"Power": state.power, "LifeSupport": state.life, "Comets": state.comets,
		"Fleet": state.fleet, "MiningShip": state.fleet.ship(0), "Production": state.production,
		"Market": state.market, "Trading": state.trading,
		"Freighter": state.freighter,
	}
	for part_name in parts:
		var part: Object = parts[part_name]
		for property in part.get_script().get_script_property_list():
			if not property["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE:
				continue
			if part == state and _is_part(state, property["name"]):
				_assert_part_is_saved(state, property["name"], parts.values())
			else:
				var known: bool = part.SAVED.has(property["name"]) or NOT_SAVED[part_name].has(property["name"])
				assert_true(known, "%s.%s is neither saved nor listed as not saved" % [part_name, property["name"]])
