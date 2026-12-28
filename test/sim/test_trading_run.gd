extends GutTest

const Helpers = preload("res://test/sim/helpers.gd")
const ScriptedPlayer = preload("res://test/sim/scripted_player.gd")
const MAX_HOURS := 4000

var state: GameState
var ids: Dictionary
var player: ScriptedPlayer
var trade_port_placed := false
var running_costs := 0.0


func test_scripted_run_trades_and_reaches_goal() -> void:
	_start(Helpers.new_state())
	var starting_cash := state.trading.cash
	_play()
	assert_eq(state.outcome, "won", "collapse: %s at hour %d" % [state.collapse_reason, state.hour])
	assert_gte(state.trading.trades, 3)
	assert_gt(state.trading.cash, starting_cash - running_costs)


func _start(run_state: GameState) -> void:
	state = run_state
	ids = Helpers.place_starter(state)
	player = ScriptedPlayer.new(self, state, ids)
	player.assign_ships(["iron", "nickel"])
	player.queue_production(32)
	assert_eq(state.queue_item("assembly", "trade_port"), "")


# step() does nothing while a freighter is docked, so the steps are bounded too.
func _play() -> void:
	var steps := 0
	while state.outcome == "" and state.hour < MAX_HOURS and steps < MAX_HOURS:
		player.react()
		_place_trade_port()
		_call_or_trade()
		running_costs += state.trading.hourly_cost(state.crew, state.market.supply_trend(state.hour))
		state.step()
		steps += 1


func _place_trade_port() -> void:
	if not trade_port_placed and state.assembled.get("trade_port", 0) > 0:
		assert_eq(state.place(ids["assembly"], 0, 2, "trade_port"), "")
		trade_port_placed = true


func _call_or_trade() -> void:
	if state.freighter.status == "docked":
		_sell_spare()
	elif state.trading.check_call(state) == "":
		assert_eq(state.trading.call_freighter(state), "")


func _sell_spare() -> void:
	var sells := {}
	for material in state.market.materials():
		sells[material] = state.trading.spare(state, material)
	assert_eq(state.trading.trade(state, sells, {}), "")
