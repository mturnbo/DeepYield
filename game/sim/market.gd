class_name Market
extends RefCounted

const SAVED: Array[String] = ["waves"]

var waves: Dictionary = {}
var _trade: Dictionary


func _init(trade_balance: Dictionary, run_seed: int) -> void:
	_trade = trade_balance
	for material in materials():
		waves[material] = _draw_waves(material, run_seed)


func materials() -> Array:
	return _trade["prices"].keys()


func price(material: String, hour: int) -> float:
	var normal := float(_trade["prices"][material])
	if Production.METALS.has(material):
		normal *= float(_trade["refined_markup"])
	var trend := pow(1.0 + float(_trade["trend"]), hour / 1000.0)
	return normal * trend * (1.0 + above_normal(material, hour))


func above_normal(material: String, hour: int) -> float:
	var shares: Array = _trade["wave_shares"]
	var total := 0.0
	for i in shares.size():
		var wave: Dictionary = waves[material][i]
		total += float(shares[i]) * sin(TAU * hour / wave["period"] + wave["phase"])
	return float(_trade["wander"]) * total


func supply_trend(hour: int) -> float:
	return pow(1.0 + float(_trade["supply_trend"]), hour / 1000.0)


# A generator of its own, so the prices never move the run's other random draws.
func _draw_waves(material: String, run_seed: int) -> Array[Dictionary]:
	var generator := RandomNumberGenerator.new()
	generator.seed = hash("price:%s:%d" % [material, run_seed])
	var drawn: Array[Dictionary] = []
	for hours in _trade["wave_hours"]:
		var period := generator.randf_range(float(hours[0]), float(hours[1]))
		var phase := generator.randf_range(0.0, TAU)
		drawn.append({"period": period, "phase": phase})
	return drawn
