extends SpinBox
## A whole-number box that gives the keyboard back on Enter, Escape or a click
## anywhere outside it, keeping what was typed. A click on its arrows keeps what was
## typed, steps from it and gives the keyboard back too.

const CLICK_BUTTONS := [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]
const WHEEL_BUTTONS := [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_LEFT, MOUSE_BUTTON_WHEEL_RIGHT]
const DONE_KEYS := [KEY_ENTER, KEY_KP_ENTER, KEY_ESCAPE]


func _init() -> void:
	step = 1.0
	rounded = true
	select_all_on_focus = true


func is_typing() -> bool:
	return get_line_edit().has_focus()


# Runs before the GUI sees the event, so the value is in place before a click acts.
func _input(event: InputEvent) -> void:
	if _is_arrow_click(event):
		_step_from_typed()
		return
	if not is_typing():
		return
	if event is InputEventKey and event.pressed and DONE_KEYS.has(event.keycode):
		_stop_typing()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed and _ends_typing(event):
		_stop_typing()


func _is_arrow_click(event: InputEvent) -> bool:
	if not event is InputEventMouseButton or not event.pressed or not is_visible_in_tree():
		return false
	if not CLICK_BUTTONS.has(event.button_index) or not _is_over_box(event.position):
		return false
	return not get_line_edit().get_global_rect().has_point(event.position)


# The arrows focus the text field as they step, so focus is dropped once they have.
# The text is stale until then, so it must not be applied again.
func _step_from_typed() -> void:
	if is_typing():
		_stop_typing()
	get_line_edit().release_focus.call_deferred()


# A box that is being typed in would take the wheel and change its amount.
func _ends_typing(event: InputEventMouseButton) -> bool:
	if WHEEL_BUTTONS.has(event.button_index):
		return _is_over_box(event.position)
	return CLICK_BUTTONS.has(event.button_index) and not _is_over_box(event.position)


# The part of the box scrolled out of sight doesn't count.
func _is_over_box(point: Vector2) -> bool:
	var control: Control = self
	if not control.get_global_rect().has_point(point):
		return false
	while control.get_parent() is Control:
		control = control.get_parent()
		if control.clip_contents and not control.get_global_rect().has_point(point):
			return false
	return true


func _stop_typing() -> void:
	apply()
	get_line_edit().release_focus()
