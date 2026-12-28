extends Node3D
## Shows the visiting freighter: flying in from the west, holding above the trade
## port while it waits or trades, and flying off east when the visit ends.

const FleetView = preload("res://game/view/fleet_view.gd")
const SHIP_SCRIPT := "res://design/ships/freighter.gd"
const HOLD_HEIGHT := 32.0
const CRUISE_HEIGHT := 80.0
const FLIGHT_DISTANCE := 900.0
const FLIGHT_HOURS := 12
const ARRIVAL_DESCENT_START := 0.75
const DEPARTURE_CLIMB_END := 0.25
const FADE_IN_END := 0.2
const FADE_OUT_START := 0.8

var _game: Node
var _platform: Node
var _ship: Node3D
var _fade := 0.0
var _was_holding := false
var _left_at := -1.0


static func approach_offset(progress: float) -> Vector3:
	var across := clampf(progress / ARRIVAL_DESCENT_START, 0.0, 1.0)
	var slowing := 1.0 - (1.0 - across) * (1.0 - across)
	var descent := smoothstep(ARRIVAL_DESCENT_START, 1.0, progress)
	var x := lerpf(-FLIGHT_DISTANCE, 0.0, slowing)
	return Vector3(x, lerpf(CRUISE_HEIGHT, HOLD_HEIGHT, descent), 0)


static func departure_offset(progress: float) -> Vector3:
	var climb := smoothstep(0.0, DEPARTURE_CLIMB_END, progress)
	var across := clampf(inverse_lerp(DEPARTURE_CLIMB_END, 1.0, progress), 0.0, 1.0)
	var x := FLIGHT_DISTANCE * across * across
	return Vector3(x, lerpf(HOLD_HEIGHT, CRUISE_HEIGHT, climb), 0)


func _ready() -> void:
	_game = get_parent()
	_platform = _game.get_node("PlatformView")
	_game.run_started.connect(_on_run_started)
	_ship = Node3D.new()
	_ship.set_script(load(SHIP_SCRIPT))
	_ship.rotation.y = -PI / 2.0
	_ship.visible = false
	add_child(_ship)


func _on_run_started() -> void:
	_was_holding = false
	_left_at = -1.0


func _process(_delta: float) -> void:
	var state: GameState = _game.state
	var freighter := state.freighter
	var now: float = state.hour + _game.sub_hour
	var holding := freighter.status == "waiting" or freighter.status == "docked"
	if _was_holding and not holding:
		_left_at = now
	_was_holding = holding

	var port := _port_model()
	if port == null:
		_ship.visible = false
	elif holding:
		_place(port, Vector3(0, HOLD_HEIGHT, 0), 0.0)
	elif _left_at >= 0.0 and now - _left_at < FLIGHT_HOURS:
		var progress := (now - _left_at) / FLIGHT_HOURS
		_place(port, departure_offset(progress), smoothstep(FADE_OUT_START, 1.0, progress))
	elif freighter.status == "coming" and freighter.hours_left <= FLIGHT_HOURS:
		var progress := FleetView.leg_progress(FLIGHT_HOURS, freighter.hours_left, _game.sub_hour)
		_place(port, approach_offset(progress), 1.0 - smoothstep(0.0, FADE_IN_END, progress))
	else:
		_ship.visible = false


func _port_model() -> Node3D:
	var state: GameState = _game.state
	var built := state.layout.built_nodes("trade_port")
	if built.is_empty():
		return null
	return _platform.model_of(built[0].id)


func _place(port: Node3D, offset: Vector3, fade: float) -> void:
	_ship.visible = fade < 1.0
	_ship.global_position = port.global_position + offset
	if is_equal_approx(_fade, fade):
		return
	_fade = fade
	_platform.set_transparency(_ship, fade)
