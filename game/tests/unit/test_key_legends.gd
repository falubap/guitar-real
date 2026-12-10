extends GutTest
## Headless runs have no OS layout, so these check the US fallback and the formatting rules.


func test_printable_keys_show_their_character() -> void:
	assert_eq(KeyLegends.legend_for_keycode(KEY_Q), "Q")
	assert_eq(KeyLegends.legend_for_keycode(KEY_QUOTELEFT), "`")
	assert_eq(KeyLegends.legend_for_keycode(KEY_BACKSLASH), "\\")
	assert_eq(KeyLegends.legend_for_keycode(KEY_SECTION), "§")
	assert_eq(KeyLegends.legend_for_keycode(0xC7 as Key), "Ç", "ABNT2 C10")


func test_special_keys_use_names() -> void:
	assert_eq(KeyLegends.legend_for_keycode(KEY_ESCAPE), "Escape")


func test_every_key_gets_a_legend() -> void:
	var legends := KeyLegends.for_keyboard(IsoKeyboard.load_default())
	assert_eq(legends.size(), 63)
	for id: String in legends:
		assert_false((legends[id] as String).is_empty(), "%s has no legend" % id)
	assert_eq(legends["TAB"], "Tab")
	assert_eq(legends["D01"], "Q")
