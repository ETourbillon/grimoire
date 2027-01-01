class_name ArmView
extends Control
## Aperçu du bras : le héros, son attaque tendue au plus loin, et les cases qu'elle touche.

const HERO: EntityData = preload("res://data/entities/hero.tres")
const COLOR_CELL: Color = Color("2f2740")
const COLOR_HIT: Color = Color("8f2f3c")
const COLOR_EDGE: Color = Color("5b4d78")
const COLOR_HIT_EDGE: Color = Color("f6ecda")
const MAX_SCALE: float = 1.5

var arm: Arm:
	set(value):
		arm = value
		queue_redraw()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	if arm == null:
		return
	var grid: HexGrid = arm.grid
	var hit: Array[Vector2i] = arm.cells()
	# Le chemin jusqu'aux cases touchées, et leurs voisines.
	var shown: Dictionary[Vector2i, bool] = {}
	for step: int in arm.reach + 1:
		for cell: Vector2i in grid.area(arm.origin + Vector2i(1, 0) * step, 1):
			shown[cell] = true
	for cell: Vector2i in hit:
		for near: Vector2i in grid.area(cell, 1):
			shown[near] = true
	var feet: Vector2 = grid.cell_to_local(arm.origin)
	var frame: Rect2 = Rect2(feet - Vector2(20, 74), Vector2(40, 74))
	for cell: Vector2i in shown:
		for corner: Vector2 in grid.cell_polygon(cell):
			frame = frame.expand(corner)
	var zoom: float = minf(MAX_SCALE, minf(size.x / frame.size.x, size.y / frame.size.y))
	draw_set_transform(size / 2.0 - frame.get_center() * zoom, 0.0, Vector2.ONE * zoom)
	for cell: Vector2i in shown:
		_draw_cell(grid.cell_polygon(cell), COLOR_CELL, COLOR_EDGE, 1.5)
	for cell: Vector2i in hit:
		_draw_cell(grid.cell_polygon(cell), COLOR_HIT, COLOR_HIT_EDGE, 2.5)
	var texture: Texture2D = HERO.sprite
	var height: float = HERO.sprite_height
	var width: float = texture.get_width() * height / texture.get_height()
	draw_texture_rect(texture, Rect2(feet + Vector2(-width / 2.0, 6.0 - height), Vector2(width, height)), false)
	var unit: float = ArmPainter.unit(height)
	var targets: Array[Vector2] = []
	for cell: Vector2i in hit if arm.form == SkillData.Form.ARC else ([arm.aimed_cell()] as Array[Vector2i]):
		targets.append((grid.cell_to_local(cell) - feet) / unit)
	ArmPainter.draw(self, arm, Transform2D(0.0, Vector2.ONE * unit, 0.0, feet), targets, 1.0)


func _draw_cell(outline: PackedVector2Array, color: Color, edge: Color, width: float) -> void:
	draw_colored_polygon(outline, color)
	outline.append(outline[0])
	draw_polyline(outline, edge, width, true)
