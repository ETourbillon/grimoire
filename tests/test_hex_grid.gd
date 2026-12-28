extends TestSuite

var grid: HexGrid = HexGrid.new(Vector2i(8, 6))


func test_every_point_well_inside_a_cell_belongs_to_it() -> void:
	for cell: Vector2i in grid.cells():
		check_eq(grid.local_to_cell(grid.cell_to_local(cell)), cell, "centre")
		for corner: Vector2 in grid.cell_polygon(cell):
			check_eq(grid.local_to_cell(grid.cell_to_local(cell).lerp(corner, 0.95)), cell, "coin")


func test_neighbors_share_an_edge() -> void:
	var cell: Vector2i = Vector2i(3, 3)
	check_eq(grid.neighbors(cell).size(), 6)
	for neighbor: Vector2i in grid.neighbors(cell):
		var shared: int = 0
		for corner: Vector2 in grid.cell_polygon(cell):
			for other: Vector2 in grid.cell_polygon(neighbor):
				shared += int(corner.is_equal_approx(other))
		check_eq(shared, 2, "coins communs avec %s" % neighbor)


func test_distance_is_the_number_of_steps() -> void:
	var state: CombatState = CombatState.new()
	state.grid = grid
	for from: Vector2i in [Vector2i(0, 0), Vector2i(3, 2), Vector2i(0, 5)]:
		var walked: Dictionary[Vector2i, int] = state.walking_distances(from)
		for cell: Vector2i in grid.cells():
			check_eq(grid.distance(from, cell), walked[cell], "%s vers %s" % [from, cell])


func test_neighbors_never_share_a_shade() -> void:
	for cell: Vector2i in grid.cells():
		for neighbor: Vector2i in grid.neighbors(cell):
			check_eq(grid.shade(cell) != grid.shade(neighbor), true, "%s et %s" % [cell, neighbor])


func test_area_is_clipped_to_the_grid() -> void:
	check_eq(grid.area(Vector2i(3, 3), 1).size(), 7, "centre")
	check_eq(grid.area(Vector2i(0, 0), 1).size(), 4, "coin")
