class_name Trading
extends RefCounted

const SAVED: Array[String] = ["cash", "keep", "trades"]

var cash := 0.0
var keep: Dictionary = {}
var trades := 0
var _trade: Dictionary


func _init(trade_balance: Dictionary) -> void:
	_trade = trade_balance
	cash = float(_trade["starting_cash"])
	for material in _trade["keep"]:
		keep[material] = int(_trade["keep"][material])


func hourly_cost(crew: int, supply_trend: float) -> float:
	var pay := float(_trade["crew_cost"])
	var supplies := float(_trade["crew_supplies"]) * supply_trend
	return crew * (pay + supplies)


func hours_of_cash(state: GameState) -> float:
	return cash / hourly_cost(state.crew, state.market.supply_trend(state.hour))


func charge(crew: int, supply_trend: float) -> void:
	cash -= hourly_cost(crew, supply_trend)


func have(state: GameState, material: String) -> int:
	var units := state.storage.amount(material)
	if Production.METALS.has(material):
		units = state.stock.amount(material)
	return int(floor(units + Stock.TOLERANCE))


func spare(state: GameState, material: String) -> int:
	return maxi(have(state, material) - keep[material], 0)


func spare_value(state: GameState) -> float:
	var total := 0.0
	for material in state.market.materials():
		total += spare(state, material) * state.market.price(material, state.hour)
	return total


func set_keep(material: String, units: int) -> void:
	keep[material] = maxi(units, 0)


func check_call(state: GameState) -> String:
	if not state.trade_port_running():
		return "The trade port isn't running"
	if state.freighter.status == "coming":
		return "A freighter is already on its way"
	if state.freighter.status != "":
		return "A freighter is already here"
	var value := spare_value(state)
	var minimum := float(_trade["call_minimum"])
	if value < minimum:
		return "Your spare stock is worth %s. A freighter needs %s" % [Money.text(value), Money.text(minimum)]
	return ""


func call_freighter(state: GameState) -> String:
	var reason := check_call(state)
	if reason != "":
		return reason
	state.freighter.set_out()
	return ""


func totals(state: GameState, sells: Dictionary, buys: Dictionary) -> Dictionary:
	var sales := 0.0
	for material in sells:
		sales += sells[material] * state.freighter.prices[material]
	var purchases := 0.0
	for item in buys:
		purchases += buys[item] * state.freighter.cargo[item]["price"]
	var fee := sales * float(_trade["fee"])
	var crew_share := sales * float(_trade["crew_share"])
	return {
		"sales": sales,
		"fee": fee,
		"crew_share": crew_share,
		"purchases": purchases,
		"cash_after": cash + sales - fee - crew_share - purchases,
	}


func check_trade(state: GameState, sells: Dictionary, buys: Dictionary) -> String:
	if state.freighter.status != "docked":
		return "No freighter is docked"
	if not _any_chosen(sells) and not _any_chosen(buys):
		return "Choose something to sell or buy"
	var reason := _check_held(state, sells)
	if reason == "":
		reason = _check_aboard(state, buys)
	if reason == "":
		reason = _check_room(state, sells, buys)
	if reason == "":
		reason = _check_payment(state, sells, buys)
	return reason


func trade(state: GameState, sells: Dictionary, buys: Dictionary) -> String:
	var reason := check_trade(state, sells, buys)
	if reason != "":
		return reason
	cash = totals(state, sells, buys)["cash_after"]
	for material in sells:
		_hand_over(state, material, sells[material])
	for item in buys:
		_take_aboard(state, item, buys[item])
	trades += 1
	state.freighter.leave()
	return ""


func send_away(state: GameState) -> String:
	if state.freighter.status != "docked":
		return "No freighter is docked"
	state.freighter.leave()
	return ""


func _any_chosen(amounts: Dictionary) -> bool:
	return amounts.values().any(func(units: int) -> bool: return units > 0)


func _check_held(state: GameState, sells: Dictionary) -> String:
	for material in sells:
		var held := have(state, material)
		if sells[material] > held:
			return "You only have " + _counted(material, held)
	return ""


func _check_aboard(state: GameState, buys: Dictionary) -> String:
	for item in buys:
		var aboard: int = state.freighter.cargo.get(item, {}).get("amount", 0)
		if buys[item] > aboard:
			return "Only %s aboard" % _counted(item, aboard)
	return ""


func _check_room(state: GameState, sells: Dictionary, buys: Dictionary) -> String:
	for item in buys:
		if buys[item] > 0 and not _fits(state, item, buys[item] - sells.get(item, 0)):
			return "No room for " + _counted(item, buys[item])
	return ""


# Argon, module parts and robots have no limit.
func _fits(state: GameState, item: String, gained: int) -> bool:
	if Production.METALS.has(item):
		var limit := float(state.balance["refinery"]["limit"])
		return state.stock.amount(item) + gained <= limit + Stock.TOLERANCE
	if _is_stored_gas(state, item):
		return state.storage.amount(item) + gained <= state.storage.capacity(item) + Stock.TOLERANCE
	return true


func _check_payment(state: GameState, sells: Dictionary, buys: Dictionary) -> String:
	var cash_after: float = totals(state, sells, buys)["cash_after"]
	if _any_chosen(buys) and cash_after < 0.0:
		return "You can't pay for this: cash after would be " + Money.text(cash_after)
	return ""


func _hand_over(state: GameState, material: String, units: int) -> void:
	if Production.METALS.has(material):
		state.stock.take_all({material: float(units)})
	else:
		state.storage.take(material, units)


func _take_aboard(state: GameState, item: String, units: int) -> void:
	if item == "robot":
		state.robots += units
	elif _is_stored_gas(state, item):
		state.storage.add(item, units)
	else:
		state.stock.add(item, units)


func _is_stored_gas(state: GameState, item: String) -> bool:
	return state.balance["storage"]["gas_storage"].has(item)


func _counted(item: String, units: int) -> String:
	var words := item.replace("_", " ")
	if units != 1 and (item == "module_part" or item == "robot"):
		words += "s"
	return "%d %s" % [units, words]
