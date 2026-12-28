extends GutTest

const Helpers = preload("res://test/sim/helpers.gd")


func _market(run_seed: int) -> Market:
	return Market.new(Balance.load_default()["trade"], run_seed)


func _flat_at_hour_zero(market: Market) -> void:
	for material in market.waves:
		for wave in market.waves[material]:
			wave["phase"] = 0.0


func _prices(market: Market, hour: int) -> Array:
	return market.materials().map(func(material): return market.price(material, hour))


func test_sells_the_priced_materials_in_balance_order() -> void:
	assert_eq(_market(1).materials(), [
		"platinum", "palladium", "nickel", "aluminum", "silicon", "magnesium", "iron",
		"helium", "nitrogen", "hydrogen",
	])


func test_prices_wander_within_a_quarter_of_normal() -> void:
	var market := _market(1)
	for material in market.materials():
		var lowest := 0.0
		var highest := 0.0
		var largest_move := 0.0
		var before := market.above_normal(material, 0)
		for hour in range(0, 5001):
			var now := market.above_normal(material, hour)
			lowest = minf(lowest, now)
			highest = maxf(highest, now)
			largest_move = maxf(largest_move, absf(now - before))
			before = now
		assert_between(highest, 0.15, 0.25, material + " high")
		assert_between(lowest, -0.25, -0.15, material + " low")
		assert_lte(largest_move, 0.01, material + " move in an hour")


func test_metals_sell_at_the_refined_markup() -> void:
	var market := _market(1)
	_flat_at_hour_zero(market)
	assert_almost_eq(market.price("platinum", 0), 360.0, 0.001)
	assert_almost_eq(market.price("nickel", 0), 33.0, 0.001)
	assert_almost_eq(market.price("helium", 0), 14.0, 0.001)


func test_prices_rise_with_the_trend() -> void:
	var market := _market(1)
	for material in market.materials():
		var start := market.price(material, 0) / (1.0 + market.above_normal(material, 0))
		var later := market.price(material, 1000) / (1.0 + market.above_normal(material, 1000))
		assert_almost_eq(later / start, 1.05, 0.0001, material)


func test_supplies_rise_with_their_own_trend() -> void:
	var market := _market(1)
	assert_almost_eq(market.supply_trend(0), 1.0, 0.0001)
	assert_almost_eq(market.supply_trend(1000), 1.06, 0.0001)


func test_the_seed_decides_the_prices() -> void:
	assert_eq(_prices(_market(5), 700), _prices(_market(5), 700))
	assert_ne(_prices(_market(5), 700), _prices(_market(6), 700))


func test_materials_do_not_move_together() -> void:
	var market := _market(1)
	assert_ne(market.waves["platinum"], market.waves["nickel"])
	var apart := 0.0
	for hour in range(0, 5001, 100):
		apart = maxf(apart, absf(market.above_normal("platinum", hour) - market.above_normal("nickel", hour)))
	assert_gt(apart, 0.1)


func test_periods_and_phases_stay_in_range() -> void:
	var market := _market(1)
	for material in market.materials():
		var waves: Array = market.waves[material]
		assert_eq(waves.size(), 2, material)
		assert_between(waves[0]["period"], 300.0, 500.0, material)
		assert_between(waves[1]["period"], 120.0, 200.0, material)
		for wave in waves:
			assert_between(wave["phase"], 0.0, TAU, material)


func test_the_market_leaves_the_comets_alone() -> void:
	var balance := Balance.load_default()
	var generator := RandomNumberGenerator.new()
	generator.seed = 5
	var comets := Comets.new(balance["comets"], generator)
	var state := GameState.new(balance, 5)
	assert_eq(state.comets.passes, comets.passes)
	assert_eq(state.rng.state, generator.state)


func test_prices_survive_a_save_and_the_run_continuing() -> void:
	var state := GameState.new(Balance.load_default(), 5)
	Helpers.place_starter(state)
	state.step()
	var stored: Dictionary = bytes_to_var(var_to_bytes(state.to_save()))
	var continued := GameState.from_save(Balance.load_default(), 1, stored)
	assert_eq_deep(continued.market.waves, state.market.waves)
	for i in 100:
		state.step()
		continued.step()
	assert_eq(_prices(continued.market, continued.hour), _prices(state.market, state.hour))
