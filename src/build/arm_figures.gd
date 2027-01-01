class_name ArmFigures
extends HBoxContainer
## Les chiffres du bras côte à côte, avec ce qu'un changement leur ferait.

const COLOR_BETTER: Color = Color("9fdc7c")
const COLOR_WORSE: Color = Color("ff8f7d")
const COLOR_MUTED: Color = Color("8f84a3")


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 2)


## Montre `after` et l'écart avec `before`.
func show_change(before: Arm, after: Arm) -> void:
	for child: Node in get_children():
		child.free()
	var old: Array[Array] = before.figures()
	var new: Array[Array] = after.figures()
	for i: int in new.size():
		var column: VBoxContainer = VBoxContainer.new()
		column.mouse_filter = Control.MOUSE_FILTER_IGNORE
		column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		column.add_theme_constant_override("separation", -4)
		_add_label(column, str(new[i][1]), 26, Color.WHITE)
		_add_label(column, new[i][0], 14, COLOR_MUTED)
		var gain: int = new[i][1] - old[i][1]
		_add_label(column, "%+d" % gain if gain != 0 else "", 17, COLOR_BETTER if gain * int(new[i][2]) > 0 else COLOR_WORSE)
		add_child(column)


func _add_label(column: VBoxContainer, text: String, font_size: int, color: Color) -> void:
	var label: Label = Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	column.add_child(label)
