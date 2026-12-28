extends Node
## While a question shows, keeps clicks and keys away from the game behind it.

@onready var _confirm: ConfirmationDialog = get_node("../Confirm")


# Input arrives here only when the dialog doesn't have it, so give the dialog focus back.
# This is _input because the placement tool reads clicks there, ahead of any Control.
func _input(_event: InputEvent) -> void:
	if not _confirm.visible:
		return
	get_viewport().set_input_as_handled()
	_confirm.grab_focus()
