extends GutTest

const Helpers = preload("res://test/sim/helpers.gd")
const ScriptedPlayer = preload("res://test/sim/scripted_player.gd")
const MAX_HOURS := 4000
const MAX_ALUMINUM_WAIT := 300

var state: GameState
var aluminum_wait := 0


func test_scripted_run_reaches_goal() -> void:
	state = Helpers.new_state()
	var player := ScriptedPlayer.new(self, state, Helpers.place_starter(state))
	player.assign_ships(["iron", "aluminum"])
	player.queue_production(22)
	while state.outcome == "" and state.hour < MAX_HOURS:
		player.react()
		state.step()
		_count_ships_blocked_by_aluminum()
	assert_eq(state.outcome, "won", "collapse: %s at hour %d" % [state.collapse_reason, state.hour])
	assert_gte(state.hour, int(state.comets.passes[1]["leaves"]))
	assert_gte(state.first_all_on_platform_hour, 0)
	assert_lte(aluminum_wait, MAX_ALUMINUM_WAIT, "ship-hours spent waiting on a full aluminum bin")


func _count_ships_blocked_by_aluminum() -> void:
	if state.stock.amount("aluminum") >= float(state.balance["refinery"]["limit"]):
		return
	for each_ship in state.fleet.ships:
		if each_ship.waiting_for_room and each_ship.cargo.has("aluminum"):
			aluminum_wait += 1
