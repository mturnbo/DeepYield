extends Node3D

signal stepped
signal speed_changed
signal run_started

const SAVE_PATH := "user://run.save"

var state: GameState
var run_seed := 0
var clock: SimClock
var sub_hour := 0.0
var keys_locked := false
var save_path := ""
var run_active := false
var save_failed := false
var _speed_before_pause := "normal"
var _speed_before_visit := "paused"


func _enter_tree() -> void:
	get_tree().node_added.connect(_on_node_added)


func _on_node_added(node: Node) -> void:
	if node is BaseButton and has_node("UI") and $UI.is_ancestor_of(node):
		node.focus_mode = Control.FOCUS_NONE


func _ready() -> void:
	var balance := Balance.load_default()
	run_seed = int(balance["seed"])
	state = GameState.new(balance, run_seed)
	clock = SimClock.new(balance["seconds_per_hour"])
	clock.speed = "paused"
	if save_path == "" and get_tree().current_scene == self:
		save_path = SAVE_PATH
	run_active = save_path == ""
	if save_path != "":
		$UI/OpeningScreen.open()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		save_run()


func _process(delta: float) -> void:
	var steps := clock.advance(delta)
	for i in steps:
		if state.outcome != "":
			break
		state.step()
		if state.hour % 24 == 0:
			save_run()
		if state.freighter.status == "docked":
			_pause_for_visit()
			break
	if state.outcome != "":
		_delete_finished_save()
	sub_hour = clock.pending_fraction()
	if steps > 0:
		stepped.emit()


func set_speed(speed: String) -> void:
	if speed != "paused" and state.freighter.status == "docked":
		return
	if speed != "paused":
		_speed_before_pause = speed
	clock.speed = speed
	speed_changed.emit()


func finish_visit() -> void:
	set_speed(_speed_before_visit)
	_speed_before_visit = "paused"
	stepped.emit()


func _pause_for_visit() -> void:
	if clock.speed == "paused":
		return
	_speed_before_visit = clock.speed
	set_speed("paused")


func saved_run() -> Dictionary:
	if save_path == "":
		return {"status": "none", "data": {}}
	return SaveFile.new(save_path).read()


func save_run() -> void:
	if save_path == "" or not run_active or state.outcome != "":
		return
	var data := {"seed": run_seed, "hour": state.hour, "state": state.to_save()}
	save_failed = not SaveFile.new(save_path).write(data)


func save_and_quit() -> void:
	save_run()
	if save_failed:
		$UI/Confirm.ask("This run couldn't be saved. Quit anyway?", "Quit", get_tree().quit)
		return
	get_tree().quit()


func new_run(seed: int) -> void:
	_delete_save()
	run_seed = seed
	_start_run(GameState.new(Balance.load_default(), run_seed))


func continue_run(data: Dictionary) -> void:
	var balance := Balance.load_default()
	run_seed = data.get("seed", int(balance["seed"]))
	_start_run(GameState.from_save(balance, run_seed, data.get("state", {})))


func start_new_run() -> void:
	new_run(randi())


func end_run() -> void:
	state.end_run()
	_delete_finished_save()
	$UI/EndScreen.refresh()
	$UI/TradeScreen.refresh()


func _start_run(new_state: GameState) -> void:
	state = new_state
	clock = SimClock.new(state.balance["seconds_per_hour"])
	clock.speed = "paused"
	sub_hour = 0.0
	keys_locked = false
	_speed_before_pause = "normal"
	_speed_before_visit = "paused"
	run_active = true
	save_failed = false
	run_started.emit()
	speed_changed.emit()


# Only an active run owns the save: before a choice it belongs to an earlier run.
func _delete_finished_save() -> void:
	if not run_active:
		return
	_delete_save()
	run_active = false


func _delete_save() -> void:
	if save_path != "":
		SaveFile.new(save_path).delete()


func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if not run_active or state.outcome != "":
		return
	var focus := get_viewport().gui_get_focus_owner()
	if focus is LineEdit or focus is TextEdit:
		return
	match event.keycode:
		KEY_SPACE, KEY_P:
			set_speed(_speed_before_pause if clock.speed == "paused" else "paused")
		KEY_1:
			if not keys_locked:
				set_speed("normal")
		KEY_2:
			if not keys_locked:
				set_speed("fast")
