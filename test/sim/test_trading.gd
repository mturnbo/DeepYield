extends GutTest

const Helpers = preload("res://test/sim/helpers.gd")


func _trading() -> Trading:
	return Trading.new(Balance.load_default()["trade"])


func test_a_new_run_starts_with_cash_no_trades_and_keep_amounts() -> void:
	var trading := Helpers.new_state().trading
	assert_eq(trading.cash, 12000.0)
	assert_eq(trading.trades, 0)
	assert_eq_deep(trading.keep, {
		"iron": 40, "silicon": 25, "aluminum": 20, "magnesium": 12, "nickel": 10,
		"platinum": 4, "palladium": 3, "helium": 0, "hydrogen": 60, "nitrogen": 60,
	})


func test_keep_amounts_are_whole_numbers() -> void:
	var trading := _trading()
	for material in trading.keep:
		assert_typeof(trading.keep[material], TYPE_INT, material)


func test_hourly_cost_is_pay_and_supplies_for_each_crew_member() -> void:
	assert_almost_eq(_trading().hourly_cost(12, 1.0), 18.0, 0.0001)
	assert_almost_eq(_trading().hourly_cost(1, 1.0), 1.5, 0.0001)
	assert_eq(_trading().hourly_cost(0, 1.0), 0.0)


func test_only_supplies_rise_with_the_supply_trend() -> void:
	assert_almost_eq(_trading().hourly_cost(12, 1.06), 18.36, 0.0001)


func test_hours_of_cash_is_cash_over_this_hour_s_cost() -> void:
	var state := Helpers.new_state()
	assert_almost_eq(state.trading.hours_of_cash(state), 12000.0 / 18.0, 0.0001)
	state.hour = 1000
	assert_almost_eq(state.trading.hours_of_cash(state), 12000.0 / 18.36, 0.0001)


func test_a_step_charges_before_anything_is_built() -> void:
	var state := Helpers.new_state()
	state.step()
	assert_almost_eq(state.trading.cash, 12000.0 - 18.0, 0.0001)


func test_a_step_charges_at_that_hour_s_supply_trend() -> void:
	var state := Helpers.new_state()
	state.hour = 1000
	state.step()
	assert_almost_eq(state.trading.cash, 12000.0 - 18.36, 0.0001)


func test_running_out_of_cash_does_not_end_the_run() -> void:
	var state := Helpers.new_state()
	for i in 700:
		state.step()
	assert_lt(state.trading.cash, 0.0)
	assert_eq(state.outcome, "")


func test_nothing_is_charged_once_the_run_is_over() -> void:
	var state := Helpers.new_state()
	state.end_run()
	state.step()
	assert_eq(state.trading.cash, 12000.0)


func test_cash_keep_and_trades_survive_a_save() -> void:
	var state := Helpers.new_state()
	state.trading.cash = -42.5
	state.trading.keep["iron"] = 7
	state.trading.trades = 3
	var stored: Dictionary = bytes_to_var(var_to_bytes(state.to_save()))
	var continued := GameState.from_save(Balance.load_default(), 1, stored)
	assert_eq(continued.trading.cash, -42.5)
	assert_eq(continued.trading.keep["iron"], 7)
	assert_eq(continued.trading.trades, 3)
	for material in continued.trading.keep:
		assert_typeof(continued.trading.keep[material], TYPE_INT, material)


func test_a_save_without_trading_keeps_the_new_run_values() -> void:
	var data := Helpers.new_state().to_save()
	data.erase("trading")
	var continued := GameState.from_save(Balance.load_default(), 1, data)
	assert_eq(continued.trading.cash, 12000.0)
	assert_eq(continued.trading.keep["iron"], 40)


# Flat prices: iron sells at 15, so 200 spare iron is worth exactly 3,000.
func _flat_price_state() -> GameState:
	var state := Helpers.trading_state()
	state.balance["trade"]["wander"] = 0.0
	state.balance["trade"]["trend"] = 0.0
	for material in state.trading.keep:
		state.trading.keep[material] = 100000
	state.trading.keep["iron"] = 0
	state.stock.items["iron"] = 0.0
	return state


func _assert_refused(state: GameState, reason: String) -> void:
	var before := state.to_save()
	assert_eq(state.trading.check_call(state), reason)
	assert_eq(state.trading.call_freighter(state), reason)
	assert_eq_deep(state.to_save(), before)


func test_have_counts_whole_units_of_metals_and_gases() -> void:
	var state := Helpers.trading_state()
	state.stock.items["iron"] = 14.9
	assert_eq(state.trading.have(state, "iron"), 14)
	state.storage.take("hydrogen", 1000.0)
	state.storage.add("hydrogen", 7.5)
	assert_eq(state.trading.have(state, "hydrogen"), 7)


func test_have_is_not_fooled_by_rounding_error() -> void:
	var state := Helpers.new_state()
	state.stock.items["iron"] = 14.99999999
	assert_eq(state.trading.have(state, "iron"), 15)


func test_spare_is_what_is_above_the_keep_amount() -> void:
	var state := Helpers.new_state()
	state.stock.items["iron"] = 55.0
	assert_eq(state.trading.spare(state, "iron"), 15)
	state.stock.items["iron"] = 40.0
	assert_eq(state.trading.spare(state, "iron"), 0)
	state.stock.items["iron"] = 5.0
	assert_eq(state.trading.spare(state, "iron"), 0)


func test_a_keep_amount_is_never_below_zero() -> void:
	var trading := _trading()
	trading.set_keep("iron", 7)
	assert_eq(trading.keep["iron"], 7)
	trading.set_keep("iron", -5)
	assert_eq(trading.keep["iron"], 0)


func test_spare_value_is_the_spare_at_this_hour_s_prices() -> void:
	var state := _flat_price_state()
	state.stock.items["iron"] = 100.0
	state.trading.keep["nickel"] = 2
	state.stock.items["nickel"] = 12.0
	assert_almost_eq(state.trading.spare_value(state), 100 * 15.0 + 10 * 33.0, 0.0001)


func test_a_call_needs_a_running_trade_port() -> void:
	var state := Helpers.new_state()
	state.stock.add("platinum", 30.0)
	_assert_refused(state, "The trade port isn't running")


func test_the_port_is_checked_before_the_freighter() -> void:
	var state := Helpers.new_state()
	state.freighter.status = "coming"
	_assert_refused(state, "The trade port isn't running")


func test_no_second_call_while_a_freighter_is_about() -> void:
	var state := _flat_price_state()
	state.freighter.status = "coming"
	_assert_refused(state, "A freighter is already on its way")
	state.freighter.status = "waiting"
	_assert_refused(state, "A freighter is already here")
	state.freighter.status = "docked"
	_assert_refused(state, "A freighter is already here")


func test_a_call_needs_enough_spare_stock() -> void:
	var state := _flat_price_state()
	state.stock.items["iron"] = 80.0
	_assert_refused(state, "Your spare stock is worth 1.20 B. A freighter needs 3.00 B")


func test_spare_stock_worth_exactly_the_minimum_is_enough() -> void:
	var state := _flat_price_state()
	state.stock.items["iron"] = 200.0
	assert_eq(state.trading.check_call(state), "")
	assert_eq(state.trading.call_freighter(state), "")
	assert_eq(state.freighter.status, "coming")
	assert_eq(state.freighter.visits, 1)
