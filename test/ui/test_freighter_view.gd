extends GutTest

const FreighterView = preload("res://game/view/freighter_view.gd")
const Helpers = preload("res://test/sim/helpers.gd")

const HOLD := Vector3(0, 32, 0)

var game: Node
var view: Node


func before_each() -> void:
	game = add_child_autofree(load("res://game/main.tscn").instantiate())
	game.state = Helpers.trading_state()
	game.stepped.emit()
	view = game.get_node("FreighterView")


func _show(status: String, hours_left := 0, sub_hour := 0.0) -> void:
	game.state.freighter.status = status
	game.state.freighter.hours_left = hours_left
	game.sub_hour = sub_hour
	view._process(0.0)


func _pass_hours(hours: int, sub_hour := 0.0) -> void:
	game.state.hour += hours
	game.sub_hour = sub_hour
	view._process(0.0)


func _port() -> Node3D:
	var id: int = game.state.layout.built_nodes("trade_port")[0].id
	return game.get_node("PlatformView").model_of(id)


func _offset() -> Vector3:
	return view._ship.global_position - _port().global_position


func _transparency() -> float:
	return view._ship.get_child(0).transparency


func _height_range(root: Node3D) -> Vector2:
	var heights := Vector2(INF, -INF)
	for mesh in root.find_children("*", "MeshInstance3D", true, false):
		var box: AABB = mesh.global_transform * mesh.get_aabb()
		heights.x = minf(heights.x, box.position.y)
		heights.y = maxf(heights.y, box.end.y)
	return heights


func test_the_approach_runs_from_far_west_to_the_hold_point() -> void:
	assert_almost_eq(FreighterView.approach_offset(0.0), Vector3(-900, 80, 0), Vector3.ONE * 0.01)
	assert_almost_eq(FreighterView.approach_offset(0.75), Vector3(0, 80, 0), Vector3.ONE * 0.01)
	assert_almost_eq(FreighterView.approach_offset(1.0), HOLD, Vector3.ONE * 0.01)


func test_the_departure_runs_from_the_hold_point_to_far_east() -> void:
	assert_almost_eq(FreighterView.departure_offset(0.0), HOLD, Vector3.ONE * 0.01)
	assert_almost_eq(FreighterView.departure_offset(0.25), Vector3(0, 80, 0), Vector3.ONE * 0.01)
	assert_almost_eq(FreighterView.departure_offset(1.0), Vector3(900, 80, 0), Vector3.ONE * 0.01)


func test_neither_path_jumps() -> void:
	for i in 100:
		var from := i / 100.0
		var to := (i + 1) / 100.0
		assert_lte(FreighterView.approach_offset(from).distance_to(FreighterView.approach_offset(to)), 40.0, "approach %d" % i)
		assert_lte(FreighterView.departure_offset(from).distance_to(FreighterView.departure_offset(to)), 40.0, "departure %d" % i)


func test_below_cruise_height_the_ship_is_straight_above_the_port() -> void:
	for i in 101:
		for offset in [FreighterView.approach_offset(i / 100.0), FreighterView.departure_offset(i / 100.0)]:
			if offset.y < 80.0:
				assert_eq(Vector2(offset.x, offset.z), Vector2.ZERO, "step %d" % i)


func test_the_held_ship_clears_the_port() -> void:
	_show("docked")
	var lowest_of_ship := _height_range(view._ship).x
	var highest_of_port := _height_range(_port()).y
	assert_gt(lowest_of_ship, highest_of_port)


func test_hidden_with_no_freighter() -> void:
	_show("")
	assert_false(view._ship.visible)


func test_hidden_until_the_last_twelve_hours() -> void:
	_show("coming", 13, 0.9)
	assert_false(view._ship.visible)
	_show("coming", 6)
	assert_true(view._ship.visible)
	assert_almost_eq(_offset(), FreighterView.approach_offset(0.5), Vector3.ONE * 0.01)


func test_it_moves_between_hours() -> void:
	_show("coming", 7, 0.5)
	assert_almost_eq(_offset(), FreighterView.approach_offset(5.5 / 12.0), Vector3.ONE * 0.01)


func test_it_does_not_jump_when_it_docks() -> void:
	_show("coming", 1, 0.99)
	var before := _offset()
	_show("docked", 0, 0.0)
	assert_lt(before.distance_to(_offset()), 0.1)


func test_it_holds_above_the_port_while_waiting_and_docked() -> void:
	for status in ["waiting", "docked"]:
		_show(status)
		assert_true(view._ship.visible, status)
		assert_almost_eq(_offset(), HOLD, Vector3.ONE * 0.01, status)
		assert_eq(_transparency(), 0.0, status)


func test_it_faces_east() -> void:
	_show("docked")
	assert_almost_eq(-view._ship.global_transform.basis.z, Vector3.RIGHT, Vector3.ONE * 0.001)


func test_it_fades_in_on_the_way() -> void:
	_show("coming", 11)
	assert_between(_transparency(), 0.01, 0.99)
	_show("coming", 6)
	assert_eq(_transparency(), 0.0)


func test_it_leaves_over_twelve_hours_and_fades_out() -> void:
	_show("docked", 0, 0.5)
	_show("", 0, 0.5)
	assert_almost_eq(_offset(), HOLD, Vector3.ONE * 0.01)
	_pass_hours(6, 0.5)
	assert_almost_eq(_offset(), FreighterView.departure_offset(0.5), Vector3.ONE * 0.01)
	assert_eq(_transparency(), 0.0)
	_pass_hours(5, 0.5)
	assert_between(_transparency(), 0.01, 0.99)
	_pass_hours(1, 0.5)
	assert_false(view._ship.visible)


func test_the_departure_stands_still_while_no_time_passes() -> void:
	_show("docked")
	_show("")
	_pass_hours(5)
	var before := _offset()
	view._process(10.0)
	assert_eq(_offset(), before)


func test_a_freighter_that_gives_up_waiting_leaves_the_same_way() -> void:
	_show("waiting", 1)
	_show("")
	_pass_hours(6)
	assert_almost_eq(_offset(), FreighterView.departure_offset(0.5), Vector3.ONE * 0.01)


func test_docking_after_waiting_is_not_a_departure() -> void:
	_show("waiting", 40)
	_show("docked")
	_pass_hours(6)
	assert_almost_eq(_offset(), HOLD, Vector3.ONE * 0.01)


func test_calling_the_next_one_at_once_lets_the_departure_finish() -> void:
	_show("docked")
	_show("coming", 45)
	_pass_hours(6)
	assert_almost_eq(_offset(), FreighterView.departure_offset(0.5), Vector3.ONE * 0.01)
	_pass_hours(6)
	assert_false(view._ship.visible)


func test_a_new_run_forgets_the_departure() -> void:
	_show("docked")
	_show("")
	_pass_hours(6)
	assert_true(view._ship.visible)
	game.new_run(1)
	game.state = Helpers.trading_state()
	game.stepped.emit()
	view._process(0.0)
	assert_false(view._ship.visible)


func test_a_new_run_from_a_docked_visit_is_not_a_departure() -> void:
	_show("docked")
	game.new_run(1)
	game.state = Helpers.trading_state()
	game.stepped.emit()
	view._process(0.0)
	assert_false(view._ship.visible)


func test_a_continued_run_shows_a_docked_freighter_at_once() -> void:
	Helpers.dock_freighter(game.state)
	game.continue_run({"seed": 1, "state": game.state.to_save()})
	view._process(0.0)
	assert_true(view._ship.visible)
	assert_almost_eq(_offset(), HOLD, Vector3.ONE * 0.01)


func test_it_follows_the_trade_port() -> void:
	_port().get_parent().position += Vector3(50, 0, 20)
	_show("docked")
	assert_almost_eq(_offset(), HOLD, Vector3.ONE * 0.01)


func test_hidden_without_a_trade_port() -> void:
	game.state = Helpers.new_state()
	game.run_started.emit()
	_show("waiting", 40)
	assert_false(view._ship.visible)
