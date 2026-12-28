extends PanelContainer
## The freighter's visit: what to sell and buy, what it comes to, and Trade or Send away.

const ModulePanel = preload("res://game/ui/module_panel.gd")
const TradePortRows = preload("res://game/ui/trade_port_rows.gd")
const AmountBox = preload("res://game/ui/amount_box.gd")
const SELL_HEADINGS := ["SELL", "have", "keep", "sell", "price", "", "total"]
const BUY_HEADINGS := ["BUY", "aboard", "", "", "price", "buy", ""]
const COUNTED_ITEMS := ["module_part", "robot"]
const SIDE_GAP := 12.0
const BAR_GAP := 4.0
const BOTTOM_MARGIN := 12.0
const NAME_WIDTH := 120.0
const COUNT_WIDTH := 48.0
const MONEY_WIDTH := 64.0

var sell_boxes: Dictionary = {}
var buy_boxes: Dictionary = {}
var cash_after_label: Label
var _game: Node
var _fee_label: Label
var _crew_share_label: Label
var _sell_total_labels := {}
var _buy_total_labels := {}

@onready var reason_label: Label = $Margin/List/Reason
@onready var trade_button: Button = $Margin/List/Buttons/Trade
@onready var away_button: Button = $Margin/List/Buttons/Away
@onready var _cash_label: Label = $Margin/List/Header/Cash
@onready var _scroll: ScrollContainer = $Margin/List/Scroll
@onready var _grid: GridContainer = $Margin/List/Scroll/Rows
@onready var _totals: VBoxContainer = $Margin/List/Totals


func _ready() -> void:
	_game = get_parent().get_parent()
	_game.stepped.connect(refresh)
	_game.run_started.connect(_on_run_started)
	get_viewport().size_changed.connect(_fit_to_window)
	_game.get_node("UI/Hud/TopBar").resized.connect(_fit_to_window)
	_game.get_node("UI/BuildMenu").resized.connect(_fit_to_window)
	_style_parts()
	_build_totals()
	trade_button.pressed.connect(_on_trade)
	away_button.pressed.connect(_on_send_away)


# Opening builds the rows once, so later refreshes keep the chosen amounts.
func refresh() -> void:
	var state: GameState = _game.state
	if state.freighter.status != "docked" or state.outcome != "":
		visible = false
		return
	if visible:
		return
	_build_rows(state)
	_update()
	visible = true
	_scroll.scroll_vertical = 0
	_fit_to_window()


func _on_run_started() -> void:
	visible = false
	refresh()


func _style_parts() -> void:
	for label in [$Margin/List/Header/Title, _cash_label]:
		label.add_theme_color_override("font_color", ModulePanel.LIGHT)
	reason_label.add_theme_color_override("font_color", ModulePanel.RED)
	trade_button.add_theme_color_override("font_disabled_color", TradePortRows.DISABLED)


func _build_totals() -> void:
	var trade: Dictionary = Balance.load_default()["trade"]
	_fee_label = _add_total("Freighter fee (%.1f%%)" % (float(trade["fee"]) * 100.0))
	_crew_share_label = _add_total("Crew share (%.1f%%)" % (float(trade["crew_share"]) * 100.0))
	cash_after_label = _add_total("Cash after")


func _add_total(text: String) -> Label:
	var row := HBoxContainer.new()
	var name_label := _make_label(text, ModulePanel.LIGHT)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(name_label)
	var value_label := _make_label("", ModulePanel.LIGHT)
	row.add_child(value_label)
	_totals.add_child(row)
	return value_label


func _build_rows(state: GameState) -> void:
	for child in _grid.get_children():
		_grid.remove_child(child)
		child.queue_free()
	sell_boxes = {}
	buy_boxes = {}
	_sell_total_labels = {}
	_buy_total_labels = {}
	_add_headings(SELL_HEADINGS)
	for material in state.market.materials():
		if state.freighter.prices.has(material) and state.trading.have(state, material) >= 1:
			_add_sell_row(state, material)
	_add_headings(BUY_HEADINGS)
	for item in state.freighter.cargo:
		if state.freighter.cargo[item]["amount"] >= 1:
			_add_buy_row(state, item)


func _add_headings(headings: Array) -> void:
	_add_name(headings[0], ModulePanel.MUTED)
	for heading in headings.slice(1):
		_add_number(heading, ModulePanel.MUTED)


func _add_sell_row(state: GameState, material: String) -> void:
	var have := state.trading.have(state, material)
	_add_name(_item_name(material), ModulePanel.LIGHT)
	_add_number(str(have), ModulePanel.LIGHT)
	_add_number(str(state.trading.keep[material]), ModulePanel.MUTED)
	sell_boxes[material] = _add_box(have, state.trading.spare(state, material))
	_add_money(Money.text(state.freighter.prices[material]))
	_add_gap()
	_sell_total_labels[material] = _add_money("")


func _add_buy_row(state: GameState, item: String) -> void:
	var cargo: Dictionary = state.freighter.cargo[item]
	_add_name(_item_name(item), ModulePanel.LIGHT)
	_add_number(str(cargo["amount"]), ModulePanel.LIGHT)
	_add_gap()
	_add_gap()
	_add_money(Money.text(cargo["price"]))
	buy_boxes[item] = _add_box(cargo["amount"], 0)
	_buy_total_labels[item] = _add_money("")


func _item_name(item: String) -> String:
	if COUNTED_ITEMS.has(item):
		return ModulePanel.display_name(item) + "s"
	return ModulePanel.display_name(item)


func _make_label(text: String, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_color_override("font_color", color)
	return label


func _add_name(text: String, color: Color) -> void:
	var label := _make_label(text, color)
	label.custom_minimum_size.x = NAME_WIDTH
	_grid.add_child(label)


func _add_number(text: String, color: Color, width: float = COUNT_WIDTH) -> Label:
	var label := _make_label(text, color)
	label.custom_minimum_size.x = width
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_grid.add_child(label)
	return label


# A set width keeps the buttons still while the totals change.
func _add_money(text: String) -> Label:
	return _add_number(text, ModulePanel.LIGHT, MONEY_WIDTH)


func _add_gap() -> void:
	_grid.add_child(Control.new())


func _add_box(most: int, start: int) -> AmountBox:
	var box := AmountBox.new()
	box.max_value = most
	box.value = start
	box.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	box.value_changed.connect(func(_units: float) -> void: _update())
	_grid.add_child(box)
	return box


func _chosen(boxes: Dictionary) -> Dictionary:
	var amounts := {}
	for item in boxes:
		amounts[item] = int(boxes[item].value)
	return amounts


func _update() -> void:
	var state: GameState = _game.state
	if state.freighter.status != "docked":
		return
	var sells := _chosen(sell_boxes)
	var buys := _chosen(buy_boxes)
	for material in sells:
		_sell_total_labels[material].text = Money.text(sells[material] * state.freighter.prices[material])
	for item in buys:
		_buy_total_labels[item].text = Money.text(buys[item] * state.freighter.cargo[item]["price"])
	var totals := state.trading.totals(state, sells, buys)
	_cash_label.text = "Cash " + Money.text(state.trading.cash)
	_fee_label.text = "- " + Money.text(totals["fee"])
	_crew_share_label.text = "- " + Money.text(totals["crew_share"])
	cash_after_label.text = Money.text(totals["cash_after"])
	reason_label.text = state.trading.check_trade(state, sells, buys)
	trade_button.disabled = reason_label.text != ""


# Sits between the build menu and the alerts column, below the top bar.
func _fit_to_window() -> void:
	if not visible:
		return
	var hud: Node = _game.get_node("UI/Hud")
	var build_menu: Control = _game.get_node("UI/BuildMenu")
	var left: float = build_menu.get_global_rect().end.x + SIDE_GAP
	var window := get_viewport().get_visible_rect().size
	var right: float = window.x + hud.side_panel_left() - SIDE_GAP
	var top: float = hud.bar_bottom() + BAR_GAP
	_scroll.custom_minimum_size.y = 0.0
	var available := window.y - top - BOTTOM_MARGIN - get_combined_minimum_size().y
	_scroll.custom_minimum_size.y = minf(_grid.get_combined_minimum_size().y, available)
	reset_size()
	position = Vector2(floorf((left + right - size.x) / 2.0), top)


func _on_trade() -> void:
	var state: GameState = _game.state
	var refusal := state.trading.trade(state, _chosen(sell_boxes), _chosen(buy_boxes))
	if refusal != "":
		reason_label.text = refusal
		return
	_game.finish_visit()


func _on_send_away() -> void:
	_game.state.trading.send_away(_game.state)
	_game.finish_visit()
