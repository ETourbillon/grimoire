extends TestSuite

var grid: SquareGrid = SquareGrid.new(Vector2i(8, 6))


func test_every_cell_survives_a_screen_round_trip() -> void:
	for cell: Vector2i in grid.cells():
		check_eq(grid.local_to_cell(grid.cell_to_local(cell)), cell)


func test_point_near_a_cell_edge_belongs_to_that_cell() -> void:
	var cell: Vector2i = Vector2i(3, 2)
	for corner: Vector2 in grid.cell_polygon(cell):
		var inside: Vector2 = grid.cell_to_local(cell).lerp(corner, 0.95)
		check_eq(grid.local_to_cell(inside), cell)


func test_neighbors_stop_at_the_border() -> void:
	check_eq(grid.neighbors(Vector2i(0, 0)).size(), 2, "coin")
	check_eq(grid.neighbors(Vector2i(3, 0)).size(), 3, "bord")
	check_eq(grid.neighbors(Vector2i(3, 3)).size(), 4, "centre")


func test_distance_counts_orthogonal_steps() -> void:
	check_eq(grid.distance(Vector2i(1, 1), Vector2i(4, 3)), 5)


func test_area_is_clipped_to_the_grid() -> void:
	check_eq(grid.area(Vector2i(3, 3), 1).size(), 5, "centre")
	check_eq(grid.area(Vector2i(0, 0), 2).size(), 6, "coin")


func test_line_includes_both_ends() -> void:
	var expected: Array[Vector2i] = [Vector2i(1, 1), Vector2i(2, 1), Vector2i(3, 1)]
	check_eq(grid.line(Vector2i(1, 1), Vector2i(3, 1)), expected)
	var single: Array[Vector2i] = [Vector2i(2, 2)]
	check_eq(grid.line(Vector2i(2, 2), Vector2i(2, 2)), single, "case unique")
