class_name TreeView
extends Control
## Dessine l'arbre : une carte par nœud, un trait par passage. Toucher une carte prend ou rend le nœud.

signal node_tapped(node: TreeNodeData)

const ROWS: int = 3
const HEADER_HEIGHT: float = 34.0
const GAP: Vector2 = Vector2(14, 34)
const COLOR_TAKEN: Color = Color("c9a45c")
const COLOR_OPEN: Color = Color("4a3d66")
const COLOR_CLOSED: Color = Color("241d2f")
const COLOR_LINK: Color = Color("5b4d78")

var _build: CharacterBuild
var _cards: Dictionary[TreeNodeData, Button] = {}
var _headers: Array[Label] = []
var _font_size: int = 18


func _ready() -> void:
	resized.connect(_arrange)


func show_build(build: CharacterBuild) -> void:
	_build = build
	if _cards.is_empty():
		_create_cards()
	_arrange()


func _create_cards() -> void:
	for branch: String in _build.catalog.branches:
		var header: Label = Label.new()
		header.text = branch
		header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		header.add_theme_font_size_override("font_size", 20)
		add_child(header)
		_headers.append(header)
	for node: TreeNodeData in _build.catalog.nodes:
		var card: Button = Button.new()
		card.focus_mode = Control.FOCUS_NONE
		card.pressed.connect(func() -> void: node_tapped.emit(node))
		var text: RichTextLabel = RichTextLabel.new()
		text.name = "Text"
		text.bbcode_enabled = true
		text.scroll_active = false
		text.mouse_filter = Control.MOUSE_FILTER_IGNORE
		text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		text.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 8)
		card.add_child(text)
		add_child(card)
		_cards[node] = card


func _arrange() -> void:
	var columns: int = maxi(_headers.size(), 1)
	var step: Vector2 = Vector2((size.x + GAP.x) / columns, (size.y - HEADER_HEIGHT + GAP.y) / ROWS)
	for i: int in _headers.size():
		_headers[i].position = Vector2(step.x * i, 0)
		_headers[i].size = Vector2(step.x - GAP.x, HEADER_HEIGHT)
	for node: TreeNodeData in _cards:
		_cards[node].position = Vector2(node.place) * step + Vector2(0, HEADER_HEIGHT)
		_cards[node].size = step - GAP
	# Sur un téléphone, l'écran est plus large et plus petit : la place sert à grossir le texte.
	_font_size = 22 if step.x > 270.0 else 18
	for node: TreeNodeData in _cards:
		_refresh_card(node)
	queue_redraw()


func _refresh_card(node: TreeNodeData) -> void:
	var card: Button = _cards[node]
	var taken: bool = node in _build.nodes
	var open: bool = taken or _build.can_take(node)
	var useful: bool = _build.is_useful(node)
	card.disabled = not open
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = COLOR_TAKEN if taken else COLOR_OPEN if open else COLOR_CLOSED
	style.border_color = COLOR_TAKEN if open else COLOR_LINK
	style.set_border_width_all(2)
	style.set_corner_radius_all(6)
	for state: String in ["normal", "hover", "pressed", "disabled"]:
		card.add_theme_stylebox_override(state, style)
	var text: RichTextLabel = card.get_node("Text")
	text.add_theme_color_override("default_color", Color("16121b") if taken else Color.WHITE)
	text.modulate.a = 1.0 if open and useful else 0.6
	text.add_theme_font_size_override("normal_font_size", _font_size)
	text.text = "[font_size=%d]%s[/font_size]\n%s%s" % [
		_font_size + 3, node.display_name, node.description, "" if useful else "\n(sans effet ici)"]


func _draw() -> void:
	for node: TreeNodeData in _cards:
		for from: TreeNodeData in node.reached_from:
			var active: bool = node in _build.nodes and from in _build.nodes
			draw_line(_cards[from].position + _cards[from].size * Vector2(0.5, 1.0),
				_cards[node].position + _cards[node].size * Vector2(0.5, 0.0),
				COLOR_TAKEN if active else COLOR_LINK, 5.0 if active else 3.0, true)
