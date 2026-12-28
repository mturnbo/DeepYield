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
