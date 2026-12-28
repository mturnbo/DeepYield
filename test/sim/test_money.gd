extends GutTest


func _assert_texts(expected: Dictionary) -> void:
	for millions in expected:
		assert_eq(Money.text(millions), expected[millions], "for %s" % millions)


func test_billions_show_three_digits() -> void:
	_assert_texts({150000.0: "150 B", 12000.0: "12.0 B", 4200.0: "4.20 B"})


func test_millions_from_100_up_show_no_decimal() -> void:
	_assert_texts({392.0: "392 M", 100.0: "100 M", 999.4: "999 M"})


func test_millions_under_100_show_one_decimal_unless_it_is_zero() -> void:
	_assert_texts({33.0: "33 M", 33.04: "33 M", 14.3: "14.3 M", 6.21: "6.2 M", 0.0: "0 M"})


func test_rounds_before_picking_the_unit_or_the_digits() -> void:
	_assert_texts({999.6: "1.00 B", 99.96: "100 M", 9996.0: "10.0 B", 99960.0: "100 B"})


func test_negative_amounts() -> void:
	_assert_texts({-244.0: "-244 M", -4200.0: "-4.20 B", -6.21: "-6.2 M", -0.04: "0 M"})
