class_name HexGrid
extends TacticalGrid
## Cases hexagonales, à bord supérieur plat. Mêmes coordonnées et même losange que SquareGrid,
## avec deux voisins de plus : la case juste au-dessus et celle juste au-dessous à l'écran.

const DIRECTIONS: Array[Vector2i] = [
	Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(-1, -1), Vector2i(0, -1),
]

var tile_size: Vector2


func _init(grid_size: Vector2i, hex_tile_size: Vector2 = Vector2(88, 64)) -> void:
	super(grid_size)
	tile_size = hex_tile_size


func directions() -> Array[Vector2i]:
	return DIRECTIONS


func distance(from: Vector2i, to: Vector2i) -> int:
	var d: Vector2i = to - from
	return maxi(maxi(absi(d.x), absi(d.y)), absi(d.x - d.y))


func line(from: Vector2i, to: Vector2i) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	var steps: int = distance(from, to)
	for i: int in steps + 1:
		result.append(_round_to_cell(Vector2(from).lerp(Vector2(to), float(i) / maxi(steps, 1))))
	return result


func cell_to_local(cell: Vector2i) -> Vector2:
	return Vector2((cell.x - cell.y) * tile_size.x * 0.75, (cell.x + cell.y) * tile_size.y / 2.0)


func local_to_cell(point: Vector2) -> Vector2i:
	var difference: float = point.x / (tile_size.x * 0.75)
	var sum: float = point.y * 2.0 / tile_size.y
	return _round_to_cell(Vector2(sum + difference, sum - difference) / 2.0)


func cell_polygon(cell: Vector2i) -> PackedVector2Array:
	var center: Vector2 = cell_to_local(cell)
	var half: Vector2 = tile_size / 2.0
	return PackedVector2Array([
		center + Vector2(-half.x / 2.0, -half.y),
		center + Vector2(half.x / 2.0, -half.y),
		center + Vector2(half.x, 0),
		center + Vector2(half.x / 2.0, half.y),
		center + Vector2(-half.x / 2.0, half.y),
		center + Vector2(-half.x, 0),
	])


func shade(cell: Vector2i) -> int:
	return posmod(cell.x + cell.y, 3)


## Arrondi en coordonnées cubiques (x, -y, y - x) : l'axe le plus loin d'un entier se déduit des deux autres.
func _round_to_cell(point: Vector2) -> Vector2i:
	var x: float = roundf(point.x)
	var y: float = roundf(point.y)
	var z: float = roundf(point.y - point.x)
	var error_x: float = absf(x - point.x)
	var error_y: float = absf(y - point.y)
	var error_z: float = absf(z - (point.y - point.x))
	if error_x > error_y and error_x > error_z:
		x = y - z
	elif error_y > error_z:
		y = x + z
	return Vector2i(int(x), int(y))
