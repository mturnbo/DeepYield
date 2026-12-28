class_name SaveValues
extends RefCounted


static func read(from: Object, names: Array) -> Dictionary:
	var data := {}
	for value_name in names:
		data[value_name] = _copy(from.get(value_name))
	return data


static func write(to: Object, names: Array, data: Dictionary) -> void:
	for value_name in names:
		if data.has(value_name):
			to.set(value_name, _copy(data[value_name]))


static func _copy(value: Variant) -> Variant:
	if value is Array or value is Dictionary:
		return value.duplicate(true)
	return value
