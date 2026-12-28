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
