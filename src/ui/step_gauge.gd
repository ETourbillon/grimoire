class_name StepGauge
extends HBoxContainer
## Une valeur qu'on règle par crans, au doigt, avec un bouton de chaque côté.

signal changed(value: int)

var value: int:
	set(new_value):
		value = clampi(new_value, _min, _max)
		_bar.value = value
		_less.disabled = value == _min
		_more.disabled = value == _max

var text: String:
	set(new_text):
		text = new_text
		_label.text = text

var _min: int
var _max: int
var _less: Button = Button.new()
var _more: Button = Button.new()
var _bar: ProgressBar = ProgressBar.new()
var _label: Label = Label.new()


func _init(minimum: int, maximum: int, step: int) -> void:
	_min = minimum
	_max = maximum
	add_theme_constant_override("separation", 8)
	_bar.min_value = minimum - step
	_bar.max_value = maximum
	_bar.step = step
	_bar.show_percentage = false
	_bar.custom_minimum_size = Vector2(0, 60)
	_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.add_theme_font_size_override("font_size", 18)
	_bar.add_child(_label)
	_setup_button(_less, "−", -step)
	add_child(_bar)
	_setup_button(_more, "+", step)


func _setup_button(button: Button, symbol: String, step: int) -> void:
	button.text = symbol
	button.custom_minimum_size = Vector2(68, 60)
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 28)
	button.pressed.connect(func() -> void:
		value += step
		changed.emit(value))
	add_child(button)
