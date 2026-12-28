extends Control
## Top bar with the clock, speed buttons and key numbers; side panel with alerts and the checklist.

const ShipPopup = preload("res://game/ui/ship_popup.gd")
const LIGHT := Color(0.9, 0.92, 0.96)
const MUTED := Color(0.6, 0.65, 0.75)
const MINT := Color("7fe8cb")
const GOLD := Color("f2c96b")
const BAR_GAP := 4.0
const MENU_END_RUN := 0
const MENU_NEW_RUN := 1
const MENU_SAVE_AND_QUIT := 2

signal ship_chosen(id: int)

var menu_button: MenuButton
var _game: Node
var _fleet_buttons: Array[Button] = []
var _clock_label: Label
var _cash_label: Label
var _speed_buttons := {}
var _power_label: Label
var _fuel_label: Label
var _platform_label: Label
var _reserve_label: Label
var _ice_label: Label
var _crew_label: Label
var _robots_label: Label
var _frame_label: Label

@onready var _top_bar: PanelContainer = $TopBar
@onready var _side_panel: PanelContainer = $SidePanel
@onready var _row: HBoxContainer = $TopBar/Margin/Rows/Row
@onready var _numbers: HFlowContainer = $TopBar/Margin/Rows/Numbers
@onready var _alerts: VBoxContainer = $SidePanel/Margin/Scroll/List/Alerts
@onready var _checklist: VBoxContainer = $SidePanel/Margin/Scroll/List/Checklist
@onready var _fleet: VBoxContainer = $SidePanel/Margin/Scroll/List/Fleet


static func day_hour_text(hour: int) -> String:
	return "Day %d, %02d:00" % [hour / 24 + 1, hour % 24]


func bar_bottom() -> float:
	return _top_bar.offset_top + maxf(_top_bar.size.y, _top_bar.get_combined_minimum_size().y)


func side_panel_left() -> float:
	var width := maxf(_side_panel.offset_right - _side_panel.offset_left, _side_panel.get_combined_minimum_size().x)
	return _side_panel.offset_right - width


func _ready() -> void:
	_game = get_parent().get_parent()
	_build_top_bar()
	_game.stepped.connect(refresh)
	_game.speed_changed.connect(refresh)
	_game.run_started.connect(_on_run_started)
	refresh.call_deferred()


func _on_run_started() -> void:
	_rebuild_fleet(0)
	refresh()


func refresh() -> void:
	var state: GameState = _game.state
	_clock_label.text = day_hour_text(state.hour)
	_refresh_speed_buttons()
	_refresh_numbers(state)
	_refresh_alerts(state)
	_refresh_checklist(state)
	_refresh_fleet(state)
	_side_panel.offset_top = bar_bottom() + BAR_GAP


func _build_top_bar() -> void:
	_clock_label = _add_label(_row)
	_add_speed_button("paused", "Pause")
	_add_speed_button("normal", "▶")
	_add_speed_button("fast", "▶▶")
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_row.add_child(spacer)
	_add_menu_button()
	_cash_label = _add_label(_numbers)
	_power_label = _add_label(_numbers)
	_fuel_label = _add_label(_numbers)
	_platform_label = _add_label(_numbers)
	_reserve_label = _add_label(_numbers)
	_ice_label = _add_label(_numbers)
	_crew_label = _add_label(_numbers)
	_robots_label = _add_label(_numbers)
	_frame_label = _add_label(_numbers)


func _add_menu_button() -> void:
	menu_button = MenuButton.new()
	menu_button.text = "Menu"
	var popup := menu_button.get_popup()
	popup.add_item("End run", MENU_END_RUN)
	popup.add_item("New run", MENU_NEW_RUN)
	popup.add_item("Save and quit", MENU_SAVE_AND_QUIT)
	popup.id_pressed.connect(_on_menu_item)
	_row.add_child(menu_button)


func _on_menu_item(id: int) -> void:
	if id == MENU_END_RUN:
		_ask_to_end_run()
	elif id == MENU_NEW_RUN:
		_ask_to_replace_run()
	elif id == MENU_SAVE_AND_QUIT:
		_game.save_and_quit()


func _ask_to_end_run() -> void:
	var text := "This ends your run at %s. You can't continue it afterward." % day_hour_text(_game.state.hour)
	_game.get_node("UI/Confirm").ask(text, "End run", _game.end_run)


func _ask_to_replace_run() -> void:
	var text := "This replaces your run at %s." % day_hour_text(_game.state.hour)
	_game.get_node("UI/Confirm").ask(text, "New run", _game.start_new_run)


func _add_label(parent: Container) -> Label:
	var label := Label.new()
	label.add_theme_color_override("font_color", LIGHT)
	parent.add_child(label)
	return label


func _add_speed_button(speed: String, text: String) -> void:
	var button := Button.new()
	button.text = text
	button.pressed.connect(func() -> void: _game.set_speed(speed))
	_row.add_child(button)
	_speed_buttons[speed] = button


func _refresh_speed_buttons() -> void:
	for speed in _speed_buttons:
		var color := MINT if speed == _game.clock.speed else LIGHT
		_speed_buttons[speed].add_theme_color_override("font_color", color)


func _refresh_numbers(state: GameState) -> void:
	_refresh_cash(state)
	_power_label.text = "Power %d of %d MW" % [state.power.demand_mw, state.power.supply_mw]
	_set_warning(_power_label, state.power.short)
	_refresh_fuel(state)
	_platform_label.text = "On platform %d / %d" % [state.life.on_platform, state.crew]
	var reserve := state.life.reserve_hours(state.crew)
	_reserve_label.text = "Reserve %d h" % int(floor(reserve))
	var reserve_low: bool = reserve < float(state.balance["alerts"]["reserve_low_hours"])
	_set_warning(_reserve_label, reserve_low and state.life.dependent > 0)
	_ice_label.text = "Ice %d u" % int(state.cradle_ice)
	_crew_label.text = "Crew %d" % state.crew
	var free_robots := state.robots - state.construction.robots_busy()
	_robots_label.text = "Robots %d / %d" % [free_robots, state.robots]
	_frame_label.text = "Frame %d" % int(state.stock.amount("frame_piece"))


func _refresh_fuel(state: GameState) -> void:
	if state.layout.built_nodes("fusion_generator").is_empty():
		_fuel_label.text = "Fuel —"
		_set_warning(_fuel_label, false)
		return
	var fuel_hours := state.power.fuel_hours_left(state.storage)
	if is_inf(fuel_hours):
		_fuel_label.text = "Fuel —"
		_set_warning(_fuel_label, false)
		return
	_fuel_label.text = "Fuel %d h" % int(floor(fuel_hours))
	_set_warning(_fuel_label, fuel_hours < float(state.balance["alerts"]["fuel_low_hours"]))


func _refresh_cash(state: GameState) -> void:
	_cash_label.text = "Cash %s" % Money.text(state.trading.cash)
	var cash_hours := state.trading.hours_of_cash(state)
	_set_warning(_cash_label, cash_hours < float(state.balance["alerts"]["cash_low_hours"]))


func _set_warning(label: Label, warning: bool) -> void:
	label.add_theme_color_override("font_color", GOLD if warning else LIGHT)


func _refresh_alerts(state: GameState) -> void:
	_clear(_alerts)
	for alert in Advisor.alerts(state):
		var row := _add_row(_alerts, "●", GOLD, alert["text"], LIGHT)
		row.name = alert["id"]
	if _game.save_failed:
		var row := _add_row(_alerts, "●", GOLD, "This run isn't being saved", LIGHT)
		row.name = "save_failed"


func _refresh_checklist(state: GameState) -> void:
	_clear(_checklist)
	for item in Advisor.checklist(state):
		var row: HBoxContainer
		if item["done"]:
			row = _add_row(_checklist, "✓", MINT, item["text"], MUTED)
		else:
			row = _add_row(_checklist, "○", MUTED, item["text"], LIGHT)
		row.name = item["id"]


func _refresh_fleet(state: GameState) -> void:
	if _fleet_buttons.size() != state.fleet.ships.size():
		_rebuild_fleet(state.fleet.ships.size())
	for ship in state.fleet.ships:
		_fleet_buttons[ship.id].text = "%s · %s · %d%%" % [ShipPopup.ship_name(ship), ShipPopup.where_text(ship), ShipPopup.condition_percent(ship)]


func _rebuild_fleet(count: int) -> void:
	_clear(_fleet)
	_fleet_buttons = []
	for id in count:
		var button := Button.new()
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.pressed.connect(func() -> void: ship_chosen.emit(id))
		_fleet.add_child(button)
		_fleet_buttons.append(button)


func _add_row(parent: VBoxContainer, mark: String, mark_color: Color, text: String, text_color: Color) -> HBoxContainer:
	var row := HBoxContainer.new()
	var mark_label := Label.new()
	mark_label.text = mark
	mark_label.add_theme_color_override("font_color", mark_color)
	row.add_child(mark_label)
	var text_label := Label.new()
	text_label.text = text
	text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text_label.custom_minimum_size.x = 190
	text_label.add_theme_color_override("font_color", text_color)
	row.add_child(text_label)
	parent.add_child(row)
	return row


func _clear(container: VBoxContainer) -> void:
	for child in container.get_children():
		container.remove_child(child)
		child.queue_free()
