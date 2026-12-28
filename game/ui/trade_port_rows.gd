extends VBoxContainer
## The trade port's part of the module panel: spare stock, the freighter call,
## and each material's price and keep amount.

const ModulePanel = preload("res://game/ui/module_panel.gd")
const AmountBox = preload("res://game/ui/amount_box.gd")
const LIGHT := Color(0.9, 0.92, 0.96)
const MUTED := Color(0.6, 0.65, 0.75)
const RED := Color("e5534b")
const DISABLED := Color(1, 1, 1, 0.3)
const TEXT_WIDTH := 200.0

var keep_boxes: Dictionary = {}
var spare_label: Label
var call_button: Button
var reason_label: Label
var _game: Node
var _price_labels := {}
var _have_labels := {}


static func price_text(state: GameState, material: String) -> String:
	var price := Money.text(state.market.price(material, state.hour))
	var percent := roundi(state.market.above_normal(material, state.hour) * 100.0)
	var compared := "normal"
	if percent > 0:
		compared = "%d%% above normal" % percent
	elif percent < 0:
		compared = "%d%% below normal" % -percent
	return "%s  %s, %s" % [ModulePanel.display_name(material), price, compared]


func setup(game: Node) -> void:
	_game = game
	spare_label = _add_label(LIGHT)
	_add_call_button()
	reason_label = _add_label(RED)
	for material in _game.state.market.materials():
		_add_material(material)
	refresh()


func refresh() -> void:
	var state: GameState = _game.state
	spare_label.text = "Spare stock is worth " + Money.text(state.trading.spare_value(state))
	var reason := state.trading.check_call(state)
	call_button.disabled = reason != ""
	reason_label.text = reason
	reason_label.visible = reason != ""
	for material in keep_boxes:
		_price_labels[material].text = price_text(state, material)
		_have_labels[material].text = "Have %d, keep" % state.trading.have(state, material)
		_refresh_box(state, material)


# Changing a box rewrites its text, so one being typed in is left alone.
func _refresh_box(state: GameState, material: String) -> void:
	var box: AmountBox = keep_boxes[material]
	if box.is_typing():
		return
	var keep: int = state.trading.keep[material]
	# Lowering the maximum under the shown value would write the clamped value to keep.
	box.max_value = maxf(box.max_value, keep)
	box.set_value_no_signal(keep)
	box.max_value = maxi(_most_held(state, material), keep)


func _most_held(state: GameState, material: String) -> int:
	if Production.METALS.has(material):
		return int(state.balance["refinery"]["limit"])
	return int(state.storage.capacity(material))


func _add_label(color: Color) -> Label:
	var label := Label.new()
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = TEXT_WIDTH
	label.add_theme_color_override("font_color", color)
	add_child(label)
	return label


func _add_call_button() -> void:
	call_button = Button.new()
	call_button.text = "Call freighter"
	call_button.add_theme_color_override("font_disabled_color", DISABLED)
	call_button.pressed.connect(_on_call)
	add_child(call_button)


func _on_call() -> void:
	_game.state.trading.call_freighter(_game.state)
	_game.get_node("UI/Hud").refresh()
	_game.get_node("UI/ModulePanel").refresh()


func _add_material(material: String) -> void:
	_price_labels[material] = _add_label(LIGHT)
	var row := HBoxContainer.new()
	var have_label := Label.new()
	have_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	have_label.add_theme_color_override("font_color", MUTED)
	row.add_child(have_label)
	_have_labels[material] = have_label
	var box := AmountBox.new()
	box.value_changed.connect(func(units: float) -> void: _on_keep(material, int(units)))
	row.add_child(box)
	keep_boxes[material] = box
	add_child(row)


func _on_keep(material: String, units: int) -> void:
	_game.state.trading.set_keep(material, units)
	refresh()
