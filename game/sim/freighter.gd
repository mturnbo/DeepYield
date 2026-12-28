class_name Freighter
extends RefCounted

const SAVED: Array[String] = ["run_seed", "status", "hours_left", "visits", "prices", "cargo"]

var run_seed := 0
var status := ""
var hours_left := 0
var visits := 0
var prices: Dictionary = {}
var cargo: Dictionary = {}
var _trade: Dictionary


func _init(trade_balance: Dictionary, seed_of_run: int) -> void:
	_trade = trade_balance
	run_seed = seed_of_run


func set_out() -> void:
	visits += 1
	status = "coming"
	hours_left = _draw_whole(_generator("arrival"), _trade["arrival"])


func step(port_running: bool, market: Market, hour: int) -> void:
	if status == "coming":
		_approach(port_running, market, hour)
	elif status == "waiting":
		_wait(port_running, market, hour)


func leave() -> void:
	status = ""
	hours_left = 0
	prices.clear()
	cargo.clear()


func _approach(port_running: bool, market: Market, hour: int) -> void:
	hours_left -= 1
	if hours_left > 0:
		return
	if port_running:
		_dock(market, hour)
		return
	status = "waiting"
	hours_left = int(_trade["wait_hours"])


func _wait(port_running: bool, market: Market, hour: int) -> void:
	if port_running:
		_dock(market, hour)
		return
	hours_left -= 1
	if hours_left <= 0:
		leave()


func _dock(market: Market, hour: int) -> void:
	status = "docked"
	hours_left = 0
	for material in market.materials():
		prices[material] = market.price(material, hour)
	_load_cargo(market, hour)


func _load_cargo(market: Market, hour: int) -> void:
	var generator := _generator("cargo")
	var goods: Dictionary = _trade["cargo"]
	var trend := market.supply_trend(hour)
	for item in ["module_part", "robot"]:
		_load_item(item, _draw_whole(generator, goods[item]["amount"]), float(goods[item]["price"]) * trend)
	var materials: Dictionary = goods["materials"]
	var choices: Array = materials["choices"].duplicate()
	for i in int(materials["count"]):
		var material: String = choices.pop_at(generator.randi_range(0, choices.size() - 1))
		var price := _material_price(material, market, hour)
		_load_item(material, _draw_whole(generator, materials["amount"]), price)


# Argon has no market price of its own, so it follows the supply trend.
func _material_price(material: String, market: Market, hour: int) -> float:
	var materials: Dictionary = _trade["cargo"]["materials"]
	if material == "argon":
		return float(materials["argon_price"]) * market.supply_trend(hour)
	return float(materials["markup"]) * market.price(material, hour)


func _load_item(item: String, amount: int, price: float) -> void:
	cargo[item] = {"amount": amount, "price": price}


func _draw_whole(generator: RandomNumberGenerator, limits: Array) -> int:
	return generator.randi_range(int(limits[0]), int(limits[1]))


# A generator of its own for each visit, so how you played never changes the freighter.
func _generator(purpose: String) -> RandomNumberGenerator:
	var generator := RandomNumberGenerator.new()
	generator.seed = hash("%s:%d:%d" % [purpose, run_seed, visits])
	return generator
