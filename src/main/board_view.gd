class_name BoardView
extends Node2D
## Affiche une grille et signale la case touchée. Ne contient aucune règle de jeu.

signal cell_tapped(cell: Vector2i)

const NO_CELL: Vector2i = Vector2i(-1, -1)
const COLOR_EVEN: Color = Color("2f2740")
const COLOR_ODD: Color = Color("372e4b")
const COLOR_EDGE: Color = Color("5b4d78")
const COLOR_SELECTED: Color = Color("c9a45c")
const COLOR_NEIGHBOR: Color = Color("6d5a3c")

var grid: TacticalGrid = SquareGrid.new(Vector2i(8, 8))
var selected: Vector2i = NO_CELL


func _ready() -> void:
	get_viewport().size_changed.connect(_center)
	_center()


func _unhandled_input(event: InputEvent) -> void:
	var touch: InputEventScreenTouch = event as InputEventScreenTouch
	if touch == null or not touch.pressed:
		return
	var cell: Vector2i = grid.local_to_cell(to_local(touch.position))
	if grid.contains(cell):
		selected = cell
		queue_redraw()
		cell_tapped.emit(cell)


func _draw() -> void:
	var highlighted: Array[Vector2i] = []
	if selected != NO_CELL:
		highlighted = grid.neighbors(selected)
	for cell: Vector2i in grid.cells():
		var color: Color = COLOR_EVEN if (cell.x + cell.y) % 2 == 0 else COLOR_ODD
		if cell == selected:
			color = COLOR_SELECTED
		elif cell in highlighted:
			color = COLOR_NEIGHBOR
		var outline: PackedVector2Array = grid.cell_polygon(cell)
		draw_colored_polygon(outline, color)
		outline.append(outline[0])
		draw_polyline(outline, COLOR_EDGE, 2.0, true)


func _center() -> void:
	var board_center: Vector2 = (grid.cell_to_local(Vector2i.ZERO) + grid.cell_to_local(grid.size - Vector2i.ONE)) / 2.0
	position = get_viewport_rect().size / 2.0 - board_center
