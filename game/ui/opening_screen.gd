extends Control
## Shown when the game starts: continue the saved run or start a new one.

const Hud = preload("res://game/ui/hud.gd")
const LIGHT := Color(0.9, 0.92, 0.96)

var _game: Node
var _save: Dictionary
var _message_label: Label
var _day_label: Label
var _continue_button: Button
var _new_run_button: Button

@onready var _list: VBoxContainer = $Center/Panel/Margin/List


func _ready() -> void:
	_game = get_parent().get_parent()
	_game.run_started.connect(_on_run_started)
	_build()
	visible = false


func open() -> void:
	_save = _game.saved_run()
	_continue_button.visible = _save["status"] == "ok"
	_day_label.visible = _save["status"] == "ok"
	if _save["status"] == "ok":
		_day_label.text = _saved_day_hour()
	_message_label.text = _message_text(_save["status"])
	_message_label.visible = _message_label.text != ""
	visible = true


static func _message_text(status: String) -> String:
	match status:
		"damaged":
			return "Your saved run couldn't be read."
		"newer":
			return "Your saved run is from a newer version of the game."
	return ""


func _build() -> void:
	_add_title()
	_message_label = _add_label()
	_day_label = _add_label()
	_continue_button = _add_button("Continue", _on_continue)
	_new_run_button = _add_button("New run", _on_new_run)


func _add_title() -> void:
	var title := _add_label()
	title.text = "DEEP YIELD"
	title.add_theme_font_size_override("font_size", 28)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func _add_label() -> Label:
	var label := Label.new()
	label.add_theme_color_override("font_color", LIGHT)
	_list.add_child(label)
	return label


func _add_button(text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.pressed.connect(action)
	_list.add_child(button)
	return button


func _saved_day_hour() -> String:
	return Hud.day_hour_text(_save["data"].get("hour", 0))


func _on_continue() -> void:
	_game.continue_run(_save["data"])


func _on_new_run() -> void:
	match _save["status"]:
		"ok":
			_ask_to_replace("This replaces your run at %s." % _saved_day_hour())
		"newer":
			_ask_to_replace("This replaces the run from a newer version.")
		_:
			_game.start_new_run()


func _ask_to_replace(text: String) -> void:
	_game.get_node("UI/Confirm").ask(text, "New run", _game.start_new_run)


func _on_run_started() -> void:
	visible = false
