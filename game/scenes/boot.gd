extends Control
## Placeholder entry scene. Replaced by the main menu in Phase 7.


func _ready() -> void:
	var label: Label = $Label
	label.text = (
		"guitar-real %s — chart format v%d"
		% [
			ProjectSettings.get_setting("application/config/version", "dev"),
			ChartFormat.VERSION,
		]
	)
