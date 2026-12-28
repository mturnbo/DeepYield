extends ConfirmationDialog
## Asks before a run is lost.

var _game: Node
var _action: Callable


func _ready() -> void:
	_game = get_parent().get_parent()
	confirmed.connect(func() -> void: _action.call())
	# The dialog needs focus, unlike the other buttons. It goes to Cancel so Space can't lose a run.
	get_ok_button().focus_mode = Control.FOCUS_ALL
	get_cancel_button().focus_mode = Control.FOCUS_ALL
	# Godot drops close requests, Cmd+Q included, while a child window is exclusive.
	exclusive = false


func ask(text: String, ok_text: String, action: Callable) -> void:
	_game.set_speed("paused")
	_action = action
	dialog_text = text
	ok_button_text = ok_text
	popup_centered()
	get_cancel_button().grab_focus()
