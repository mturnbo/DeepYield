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


# Prices and cargo set by hand, so the totals are exact.
func _docked_state() -> GameState:
	var state := Helpers.trading_state()
	Helpers.dock_freighter(state)
	state.freighter.prices = {
		"platinum": 360.0, "palladium": 300.0, "nickel": 33.0, "aluminum": 30.0, "silicon": 27.0,
		"magnesium": 18.0, "iron": 15.0, "helium": 14.0, "nitrogen": 8.0, "hydrogen": 6.0,
	}
	state.freighter.cargo = {
		"module_part": {"amount": 10, "price": 130.0}, "robot": {"amount": 2, "price": 500.0},
		"argon": {"amount": 15, "price": 40.0}, "nitrogen": {"amount": 30, "price": 16.0},
		"iron": {"amount": 20, "price": 30.0},
	}
	state.trading.cash = 4200.0
	state.stock.items["platinum"] = 14.0
	state.stock.items["nickel"] = 30.0
	state.stock.items["iron"] = 0.0
	state.storage.take("helium", 1000.0)
	state.storage.add("helium", 60.0)
	state.storage.take("nitrogen", 1000.0)
	return state


func _assert_trade_refused(state: GameState, sells: Dictionary, buys: Dictionary, reason: String) -> void:
	var before := state.to_save()
	assert_eq(state.trading.check_trade(state, sells, buys), reason)
	assert_eq(state.trading.trade(state, sells, buys), reason)
	assert_eq_deep(state.to_save(), before)


func test_totals_add_up_the_sales_cuts_and_purchases() -> void:
	var state := _docked_state()
	var before := state.to_save()
	var totals := state.trading.totals(state, {"platinum": 10, "nickel": 30, "helium": 60}, {"module_part": 2})
	assert_almost_eq(totals["sales"], 5430.0, 0.0001)
	assert_almost_eq(totals["fee"], 244.35, 0.0001)
	assert_almost_eq(totals["crew_share"], 27.15, 0.0001)
	assert_almost_eq(totals["purchases"], 260.0, 0.0001)
	assert_almost_eq(totals["cash_after"], 9098.5, 0.0001)
	assert_eq_deep(state.to_save(), before)


func test_totals_with_nothing_chosen_are_zero() -> void:
	var state := _docked_state()
	var totals := state.trading.totals(state, {"platinum": 0}, {})
	assert_eq(totals["sales"], 0.0)
	assert_eq(totals["purchases"], 0.0)
	assert_eq(totals["cash_after"], 4200.0)


func test_a_trade_moves_the_goods_and_the_cash() -> void:
	var state := _docked_state()
	var sells := {"platinum": 10, "nickel": 30, "helium": 60}
	assert_eq(state.trading.check_trade(state, sells, {"module_part": 2}), "")
	var parts := state.stock.amount("module_part")
	assert_eq(state.trading.trade(state, sells, {"module_part": 2}), "")
	assert_eq(state.stock.amount("platinum"), 4.0)
	assert_eq(state.stock.amount("nickel"), 0.0)
	assert_eq(state.storage.amount("helium"), 0.0)
	assert_eq(state.stock.amount("module_part"), parts + 2.0)
	assert_almost_eq(state.trading.cash, 9098.5, 0.0001)
	assert_eq(state.trading.trades, 1)
	assert_eq(state.freighter.status, "")
	assert_eq_deep(state.freighter.cargo, {})


func test_bought_goods_go_where_they_belong() -> void:
	var state := _docked_state()
	var robots := state.robots
	var argon := state.stock.amount("argon")
	var buys := {"robot": 2, "argon": 15, "nitrogen": 30, "iron": 20}
	assert_eq(state.trading.trade(state, {}, buys), "")
	assert_eq(state.robots, robots + 2)
	assert_eq(state.stock.amount("argon"), argon + 15.0)
	assert_eq(state.storage.amount("nitrogen"), 30.0)
	assert_eq(state.stock.amount("iron"), 20.0)
	assert_almost_eq(state.trading.cash, 4200.0 - 1000.0 - 600.0 - 480.0 - 600.0, 0.0001)


func test_selling_everything_leaves_nothing_despite_float_dust() -> void:
	var state := _docked_state()
	state.stock.items["platinum"] = 13.99999999
	state.storage.take("helium", 1000.0)
	state.storage.add("helium", 59.99999999)
	assert_eq(state.trading.trade(state, {"platinum": 14, "helium": 60}, {}), "")
	assert_eq(state.stock.amount("platinum"), 0.0)
	assert_eq(state.storage.amount("helium"), 0.0)


func test_no_trade_without_a_docked_freighter() -> void:
	var state := Helpers.new_state()
	for status in ["", "coming", "waiting"]:
		state.freighter.status = status
		_assert_trade_refused(state, {}, {}, "No freighter is docked")


func test_something_must_be_chosen() -> void:
	var state := _docked_state()
	_assert_trade_refused(state, {}, {}, "Choose something to sell or buy")
	_assert_trade_refused(state, {"platinum": 0}, {"robot": 0}, "Choose something to sell or buy")


func test_you_cannot_sell_more_than_you_have() -> void:
	var state := _docked_state()
	state.stock.items["platinum"] = 14.9
	_assert_trade_refused(state, {"platinum": 15}, {"module_part": 11}, "You only have 14 platinum")


func test_you_cannot_buy_more_than_is_aboard() -> void:
	var state := _docked_state()
	_assert_trade_refused(state, {}, {"module_part": 11}, "Only 10 module parts aboard")
	_assert_trade_refused(state, {}, {"robot": 3}, "Only 2 robots aboard")
	_assert_trade_refused(state, {}, {"nitrogen": 31}, "Only 30 nitrogen aboard")
	state.freighter.cargo["robot"]["amount"] = 1
	_assert_trade_refused(state, {}, {"robot": 2}, "Only 1 robot aboard")
	_assert_trade_refused(state, {}, {"silicon": 1}, "Only 0 silicon aboard")


func test_bought_gas_needs_room_after_the_sale() -> void:
	var state := _docked_state()
	state.storage.add("nitrogen", 1000.0)
	_assert_trade_refused(state, {}, {"nitrogen": 1}, "No room for 1 nitrogen")
	_assert_trade_refused(state, {"nitrogen": 20}, {"nitrogen": 21}, "No room for 21 nitrogen")
	assert_eq(state.trading.trade(state, {"nitrogen": 20}, {"nitrogen": 20}), "")
	assert_eq(state.storage.amount("nitrogen"), 60.0)


func test_room_counts_the_fraction_already_stored() -> void:
	var state := _docked_state()
	state.storage.add("nitrogen", 40.5)
	_assert_trade_refused(state, {}, {"nitrogen": 20}, "No room for 20 nitrogen")
	assert_eq(state.trading.check_trade(state, {}, {"nitrogen": 19}), "")


func test_refined_metal_over_the_limit_only_stops_buying_metal() -> void:
	var state := _docked_state()
	state.stock.items["iron"] = 80.0
	_assert_trade_refused(state, {}, {"iron": 1}, "No room for 1 iron")
	assert_eq(state.trading.check_trade(state, {}, {"module_part": 1, "argon": 15, "robot": 2}), "")


func test_bought_metal_fits_up_to_the_limit() -> void:
	var state := _docked_state()
	state.stock.items["iron"] = 50.0
	assert_eq(state.trading.check_trade(state, {}, {"iron": 10}), "")
	_assert_trade_refused(state, {}, {"iron": 11}, "No room for 11 iron")


func test_you_cannot_buy_what_you_cannot_pay_for() -> void:
	var state := _docked_state()
	state.trading.cash = 20.0
	_assert_trade_refused(state, {}, {"module_part": 2}, "You can't pay for this: cash after would be -240 M")


func test_cash_after_of_exactly_zero_is_enough() -> void:
	var state := _docked_state()
	state.trading.cash = 260.0
	assert_eq(state.trading.trade(state, {}, {"module_part": 2}), "")
	assert_eq(state.trading.cash, 0.0)


func test_selling_is_allowed_in_debt_but_buying_is_not() -> void:
	var state := _docked_state()
	state.trading.cash = -500.0
	_assert_trade_refused(state, {"nickel": 1}, {"module_part": 1}, "You can't pay for this: cash after would be -599 M")
	assert_eq(state.trading.trade(state, {"nickel": 1}, {}), "")
	assert_almost_eq(state.trading.cash, -500.0 + 33.0 * 0.95, 0.0001)


func test_selling_may_go_below_the_keep_amount() -> void:
	var state := _docked_state()
	assert_gt(state.trading.keep["platinum"], 0)
	assert_eq(state.trading.trade(state, {"platinum": 14}, {}), "")
	assert_eq(state.stock.amount("platinum"), 0.0)


func test_sending_a_freighter_away_changes_no_cash_or_trades() -> void:
	var state := _docked_state()
	assert_eq(state.trading.send_away(state), "")
	assert_eq(state.freighter.status, "")
	assert_eq(state.trading.cash, 4200.0)
	assert_eq(state.trading.trades, 0)


func test_only_a_docked_freighter_can_be_sent_away() -> void:
	var state := Helpers.new_state()
	for status in ["", "coming", "waiting"]:
		state.freighter.status = status
		assert_eq(state.trading.send_away(state), "No freighter is docked")
		assert_eq(state.freighter.status, status)


func test_a_new_call_works_straight_after_a_trade_or_sending_away() -> void:
	var state := _docked_state()
	state.stock.items["platinum"] = 40.0
	assert_eq(state.trading.trade(state, {"nickel": 1}, {}), "")
	Helpers.dock_freighter(state)
	assert_eq(state.trading.send_away(state), "")
	assert_eq(state.trading.call_freighter(state), "")
