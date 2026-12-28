extends GutTest

var game: Node
var menu: Node


func before_each() -> void:
	game = add_child_autofree(load("res://game/main.tscn").instantiate())
	menu = game.get_node("UI/BuildMenu")
	menu.refresh()


func test_kit_button_enabled_with_kit() -> void:
	assert_false(menu._buttons["kit:command"].disabled)
	assert_eq(menu._buttons["kit:command"].text, "Command (kit)")


func test_kit_button_disabled_after_placing() -> void:
	assert_eq(game.state.place_first("command", Vector2.ZERO), "")
	menu.refresh()
	assert_true(menu._buttons["kit:command"].disabled)
	assert_false(menu._buttons["kit:ship_dock"].disabled)


func test_assembled_entry_appears_with_count() -> void:
	assert_false(menu._buttons.has("assembled:habitat"))
	game.state.assembled["habitat"] = 2
	menu.refresh()
	assert_eq(menu._buttons["assembled:habitat"].text, "Habitat ×2")
	assert_false(menu._buttons["assembled:habitat"].disabled)


func test_pressing_button_emits_item_chosen() -> void:
	watch_signals(menu)
	menu._buttons["kit:refinery"].pressed.emit()
	assert_signal_emitted_with_parameters(menu, "item_chosen", ["refinery"])


func _click_while_placing(kind: String, ground: Vector2) -> void:
	var placement: Node = game.get_node("PlacementTool")
	placement.set_process(false)
	placement.start(kind)
	placement._update_preview(ground)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	placement._unhandled_input(click)


func test_click_in_empty_space_places_nothing() -> void:
	assert_eq(game.state.place_first("command", Vector2.ZERO), "")
	_click_while_placing("refinery", Vector2(400, 400))
	assert_eq(game.state.layout.nodes.size(), 1)
	assert_eq(game.state.kits["refinery"], 1)
	assert_eq(game.state.stock.items["frame_piece"], 32.0)
	assert_true(game.get_node("PlacementTool").placing)


func test_click_beside_a_module_places_a_joined_one() -> void:
	assert_eq(game.state.place_first("command", Vector2.ZERO), "")
	_click_while_placing("refinery", Vector2(40, 0))
	assert_eq(game.state.layout.nodes.size(), 2)
	assert_eq(game.state.layout.node(1).links[2], 0)
	assert_false(game.get_node("PlacementTool").placing)


func test_first_click_starts_the_platform() -> void:
	_click_while_placing("command", Vector2.ZERO)
	assert_eq(game.state.layout.nodes.size(), 1)
