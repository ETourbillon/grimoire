class_name TacticalGrid
extends RefCounted
## Interface unique de la grille : toute la logique de jeu passe par elle.
## SquareGrid et HexGrid sont interchangeables.

var size: Vector2i


func _init(grid_size: Vector2i) -> void:
	size = grid_size


func contains(cell: Vector2i) -> bool:
	return Rect2i(Vector2i.ZERO, size).has_point(cell)


func cells() -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for y: int in size.y:
		for x: int in size.x:
			result.append(Vector2i(x, y))
	return result


## Cases à une distance de `radius` au plus, centre compris.
func area(center: Vector2i, radius: int) -> Array[Vector2i]:
	return cells().filter(func(cell: Vector2i) -> bool: return distance(center, cell) <= radius)


## Décalages vers les cases voisines. Les répéter trace une ligne droite.
func directions() -> Array[Vector2i]:
	assert(false, "À définir par la grille concrète")
	return []


func neighbors(cell: Vector2i) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for direction: Vector2i in directions():
		if contains(cell + direction):
			result.append(cell + direction)
	return result


## Nombre de pas entre deux cases, sans tenir compte des obstacles.
func distance(_from: Vector2i, _to: Vector2i) -> int:
	assert(false, "À définir par la grille concrète")
	return 0


## Cases traversées de `from` à `to`, extrémités comprises.
func line(_from: Vector2i, _to: Vector2i) -> Array[Vector2i]:
	assert(false, "À définir par la grille concrète")
	return []


## Centre de la case, dans le repère local du board.
func cell_to_local(_cell: Vector2i) -> Vector2:
	assert(false, "À définir par la grille concrète")
	return Vector2.ZERO


## Case sous un point du board. Peut être hors de la grille : vérifier avec `contains`.
func local_to_cell(_point: Vector2) -> Vector2i:
	assert(false, "À définir par la grille concrète")
	return Vector2i.ZERO


## Contour de la case, dans le repère local du board.
func cell_polygon(_cell: Vector2i) -> PackedVector2Array:
	assert(false, "À définir par la grille concrète")
	return PackedVector2Array()


## Teinte de la case, entre 0 et 2. Deux voisines n'ont jamais la même.
func shade(_cell: Vector2i) -> int:
	assert(false, "À définir par la grille concrète")
	return 0
