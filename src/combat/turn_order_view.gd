class_name TurnOrderView
extends Control
## L'ordre dans lequel les entités jouent leur tour, de gauche à droite.
## Il suit ce que montre le board : une entité cachée garde sa place, sans dire qui elle est.

signal entity_tapped(index: int)

const TITLE_SIZE: int = 14
const TITLE_HEIGHT: float = 20.0
const GAP: float = 5.0
const MAX_SIDE: float = 52.0
## Une seule ligne se lit mieux : on ne la coupe que si les vignettes deviennent plus petites que ça.
const MIN_SIDE: float = 38.0
const COLOR_TOKEN: Color = Color(0.14, 0.115, 0.18, 0.92)
const COLOR_BACK: Color = Color(0.086, 0.071, 0.106, 0.8)
const COLOR_TITLE: Color = Color("8f84a3")

## Entité dont c'est le tour.
var active: int = CombatState.PLAYER:
	set(index):
		active = index
		queue_redraw()
## Entité dont le détail est affiché, ou -1.
var inspected: int = -1:
	set(index):
		inspected = index
		queue_redraw()

var _board: BoardView
var _font: Font = ThemeDB.fallback_font


func follow(board: BoardView) -> void:
	_board = board
	board.draw.connect(queue_redraw)


## Emplacement de chaque entité encore debout, sur autant de lignes qu'il en faut pour rester lisible.
func slots() -> Dictionary[int, Rect2]:
	var result: Dictionary[int, Rect2] = {}
	if _board == null or _board.state == null:
		return result
	var standing: Array[int] = []
	for i: int in _board.state.entities.size():
		if _board.stands(i):
			standing.append(i)
	var room: Vector2 = Vector2(size.x, size.y - TITLE_HEIGHT)
	var rows: int = 1
	while _side(standing.size(), rows, room) < MIN_SIDE and _side(standing.size(), rows + 1, room) > _side(standing.size(), rows, room):
		rows += 1
	var side: float = _side(standing.size(), rows, room)
	var columns: int = ceili(float(standing.size()) / rows)
	# Au ras du bas, centré, pour laisser le board respirer.
	var corner: Vector2 = Vector2((size.x - columns * (side + GAP) + GAP) / 2.0, size.y - rows * (side + GAP) + GAP)
	for i: int in standing.size():
		var at: Vector2 = Vector2(i % columns, floori(float(i) / columns)) * (side + GAP)
		result[standing[i]] = Rect2(at + corner, Vector2.ONE * side)
	return result


## Côté d'une vignette si on les range sur ce nombre de lignes.
func _side(count: int, rows: int, room: Vector2) -> float:
	var columns: int = maxi(1, ceili(float(count) / rows))
	return minf(MAX_SIDE, minf((room.x + GAP) / columns, (room.y + GAP) / rows) - GAP)


func _slot_at(point: Vector2) -> int:
	var places: Dictionary[int, Rect2] = slots()
	for index: int in places:
		if places[index].grow(GAP / 2.0).has_point(point):
			return index
	return -1


## Entre les vignettes, le doigt touche le board.
func _has_point(point: Vector2) -> bool:
	return _slot_at(point) != -1


func _gui_input(event: InputEvent) -> void:
	var touch: InputEventScreenTouch = event as InputEventScreenTouch
	if touch != null and touch.pressed:
		var index: int = _slot_at(touch.position)
		if index != -1 and not _board.conceals(index):
			entity_tapped.emit(index)


func _draw() -> void:
	var places: Dictionary[int, Rect2] = slots()
	if places.is_empty():
		return
	var back: Rect2 = places.values()[0]
	for slot: Rect2 in places.values():
		back = back.merge(slot)
	draw_rect(back.grow_individual(8.0, TITLE_HEIGHT, 8.0, 8.0), COLOR_BACK)
	var title: Vector2 = Vector2(0, places.values()[0].position.y - 6.0)
	draw_string(_font, title, "Ordre du tour", HORIZONTAL_ALIGNMENT_CENTER, size.x, TITLE_SIZE, COLOR_TITLE)
	for index: int in places:
		_draw_slot(places[index], index)


func _draw_slot(slot: Rect2, index: int) -> void:
	var entity: CombatEntity = _board.state.entities[index]
	var concealed: bool = _board.conceals(index)
	draw_rect(slot, COLOR_TOKEN)
	if concealed:
		_draw_text(slot, "?", int(slot.size.y * 0.6), HORIZONTAL_ALIGNMENT_CENTER, slot.size.y * 0.7, COLOR_TITLE)
	else:
		var texture: Texture2D = entity.data.sprite
		var fitted: Vector2 = texture.get_size() * (slot.size.x - 6.0) / maxf(texture.get_width(), texture.get_height())
		draw_texture_rect(texture, Rect2(slot.get_center() - fitted / 2.0, fitted), false)
		if entity.number > 0:
			_draw_text(slot, str(entity.number), int(clampf(slot.size.y * 0.36, 12, 18)), HORIZONTAL_ALIGNMENT_RIGHT, slot.size.y - 3.0, Color.WHITE)
	var edge: Color = COLOR_TITLE if concealed else entity.data.color
	if index == active or index == inspected:
		draw_rect(slot.grow(1.0), BoardView.COLOR_SELECTED if index == active else Color.WHITE, false, 4.0)
	else:
		draw_rect(slot, edge, false, 2.0)


func _draw_text(slot: Rect2, text: String, font_size: int, side: HorizontalAlignment, baseline: float, color: Color) -> void:
	var at: Vector2 = slot.position + Vector2(0, baseline)
	draw_string_outline(_font, at, text, side, slot.size.x - 3.0, font_size, 5, Color.BLACK)
	draw_string(_font, at, text, side, slot.size.x - 3.0, font_size, color)
