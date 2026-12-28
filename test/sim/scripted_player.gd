extends RefCounted

const ICE_SHIP := 2
const WORN := 0.6

var test: GutTest
var state: GameState
var ids: Dictionary
var plant_placed := false
var habitat_placed := false
var ice_pass_served := -1
var hydrogen_reassigned := false


func _init(running_test: GutTest, run_state: GameState, starter_ids: Dictionary) -> void:
	test = running_test
	state = run_state
	ids = starter_ids


func assign_ships(second_ship_metals: Array) -> void:
	test.assert_eq(state.assign_ship(0, "asteroids", ["iron", "aluminum"]), "")
	test.assert_eq(state.assign_ship(1, "asteroids", second_ship_metals), "")
	test.assert_eq(state.assign_ship(2, "asteroids", ["silicon", "platinum"]), "")
	test.assert_eq(state.assign_ship(3, "nebula", ["nitrogen", "argon"]), "")


func queue_production(module_parts: int) -> void:
	for i in module_parts:
		test.assert_eq(state.queue_item("factory", "module_part"), "")
	test.assert_eq(state.queue_item("assembly", "electrolysis_plant"), "")
	test.assert_eq(state.queue_item("assembly", "habitat"), "")


func react() -> void:
	_place_assembled_modules()
	_fetch_ice_when_in_reach()
	_switch_to_hydrogen_when_core_runs_low()
	_repair_worn_ships()


func _place_assembled_modules() -> void:
	if not plant_placed and state.assembled.get("electrolysis_plant", 0) > 0:
		test.assert_eq(state.place(ids["metal_storage"], 3, 3, "electrolysis_plant"), "")
		plant_placed = true
	if not habitat_placed and state.assembled.get("habitat", 0) > 0:
		test.assert_eq(state.place(ids["gas_storage"], 1, 2, "habitat"), "")
		habitat_placed = true


func _fetch_ice_when_in_reach() -> void:
	var pass_index := state.comets.current(state.hour)
	if pass_index == -1 or pass_index == ice_pass_served:
		return
	if state.fetch_ice(ICE_SHIP, 3000) == "":
		ice_pass_served = pass_index
		state.dump_cargo(ICE_SHIP)


func _switch_to_hydrogen_when_core_runs_low() -> void:
	if hydrogen_reassigned or state.power.fuel_core_mwh > 20000.0:
		return
	test.assert_eq(state.assign_ship(2, "nebula", ["hydrogen"]), "")
	state.dump_cargo(2)
	hydrogen_reassigned = true


func _repair_worn_ships() -> void:
	for each_ship in state.fleet.ships:
		if each_ship.condition < WORN and not each_ship.repair_requested:
			test.assert_eq(state.request_repair(each_ship.id), "")
			_keep_a_module_part_coming()


func _keep_a_module_part_coming() -> void:
	var on_the_way: int = state.production.queues["factory"].size()
	if state.stock.amount("module_part") + on_the_way < 2.0:
		test.assert_eq(state.queue_item("factory", "module_part"), "")
