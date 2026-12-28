class_name Money
extends RefCounted


static func text(millions: float) -> String:
	var size := absf(millions)
	var amount := _size_text(size)
	if millions < 0.0 and amount != "0 M":
		return "-" + amount
	return amount


static func _size_text(millions: float) -> String:
	var tenths := roundi(millions * 10.0)
	if tenths < 1000:
		if tenths % 10 == 0:
			return "%.0f M" % (tenths / 10.0)
		return "%.1f M" % (tenths / 10.0)
	if roundi(millions) < 1000:
		return "%d M" % roundi(millions)
	return _billions_text(millions / 1000.0)


static func _billions_text(billions: float) -> String:
	var hundredths := roundi(billions * 100.0)
	if hundredths < 1000:
		return "%.2f B" % (hundredths / 100.0)
	var tenths := roundi(billions * 10.0)
	if tenths < 1000:
		return "%.1f B" % (tenths / 10.0)
	return "%d B" % roundi(billions)
