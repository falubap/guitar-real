extends Control
## Entry scene: debug menu until the real main menu lands (Phase 7).

const SCREENS: Array = [
	["Keyboard test", "res://scenes/debug/keyboard_debug.tscn"],
	["Rollover test", "res://scenes/debug/rollover_test.tscn"],
]


func _ready() -> void:
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	center.add_child(box)

	var title := Label.new()
	title.text = "guitar-real · chart format v%d" % ChartFormat.VERSION
	title.add_theme_font_size_override("font_size", 32)
	box.add_child(title)

	var rollover := Profile.rollover_limit()
	var status := Label.new()
	status.text = ("Key rollover: %s" % ("not tested" if rollover < 0 else "%d keys" % rollover))
	box.add_child(status)

	for screen: Array in SCREENS:
		var button := Button.new()
		button.text = screen[0]
		button.custom_minimum_size = Vector2(320, 48)
		var target: String = screen[1]
		button.pressed.connect(func() -> void: get_tree().change_scene_to_file(target))
		box.add_child(button)

	var quit := Button.new()
	quit.text = "Quit"
	quit.custom_minimum_size = Vector2(320, 48)
	quit.pressed.connect(get_tree().quit)
	box.add_child(quit)
	(box.get_child(2) as Button).grab_focus()
