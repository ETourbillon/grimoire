class_name SquareGrid
extends TacticalGrid
## Cases carrées en projection isométrique 2:1, déplacement orthogonal comme dans Dofus.

const DIRECTIONS: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]

var tile_size: Vector2


func _init(grid_size: Vector2i, iso_tile_size: Vector2 = Vector2(128, 64)) -> void:
	super(grid_size)
	tile_size = iso_tile_size


func neighbors(cell: Vector2i) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for direction: Vector2i in DIRECTIONS:
		if contains(cell + direction):
			result.append(cell + direction)
	return result


func distance(from: Vector2i, to: Vector2i) -> int:
	return absi(to.x - from.x) + absi(to.y - from.y)


func line(from: Vector2i, to: Vector2i) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	var steps: int = maxi(absi(to.x - from.x), absi(to.y - from.y))
	for i: int in steps + 1:
		var t: float = float(i) / maxi(steps, 1)
		result.append(Vector2i(Vector2(from).lerp(Vector2(to), t).round()))
	return result


func cell_to_local(cell: Vector2i) -> Vector2:
	return Vector2(cell.x - cell.y, cell.x + cell.y) * tile_size / 2.0


func local_to_cell(point: Vector2) -> Vector2i:
	var p: Vector2 = point / tile_size
	return Vector2i(Vector2(p.x + p.y, p.y - p.x).round())


func cell_polygon(cell: Vector2i) -> PackedVector2Array:
	var center: Vector2 = cell_to_local(cell)
	var half: Vector2 = tile_size / 2.0
	return PackedVector2Array([
		center + Vector2(0, -half.y),
		center + Vector2(half.x, 0),
		center + Vector2(0, half.y),
		center + Vector2(-half.x, 0),
	])
