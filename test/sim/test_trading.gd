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
