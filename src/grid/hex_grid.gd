class_name HexGrid
extends RefCounted
## Grille du board : toute la géométrie passe par elle. Cases hexagonales à bord supérieur plat,
## en coordonnées axiales, sur un losange vu de biais.

const DIRECTIONS: Array[Vector2i] = [
	Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(-1, -1), Vector2i(0, -1),
]

var size: Vector2i
var tile_size: Vector2


func _init(grid_size: Vector2i, hex_tile_size: Vector2 = Vector2(88, 64)) -> void:
	size = grid_size
	tile_size = hex_tile_size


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
	var result: Array[Vector2i] = []
	for y: int in range(maxi(0, center.y - radius), mini(size.y, center.y + radius + 1)):
		for x: int in range(maxi(0, center.x - radius), mini(size.x, center.x + radius + 1)):
			if distance(center, Vector2i(x, y)) <= radius:
				result.append(Vector2i(x, y))
	return result


## Décalages vers les cases voisines. Les répéter trace une ligne droite.
func directions() -> Array[Vector2i]:
	return DIRECTIONS


func neighbors(cell: Vector2i) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for direction: Vector2i in DIRECTIONS:
		if contains(cell + direction):
			result.append(cell + direction)
	return result


## Nombre de pas entre deux cases, sans tenir compte des obstacles.
func distance(from: Vector2i, to: Vector2i) -> int:
	var d: Vector2i = to - from
	return maxi(maxi(absi(d.x), absi(d.y)), absi(d.x - d.y))


## Direction qui rapproche le plus de `to`. À égalité, la première dans le sens horaire.
func direction_towards(from: Vector2i, to: Vector2i) -> Vector2i:
	var best: Vector2i = DIRECTIONS[0]
	for direction: Vector2i in DIRECTIONS:
		var reach: int = distance(from, to)
		if distance(from + direction * reach, to) < distance(from + best * reach, to):
			best = direction
	return best


func is_straight(from: Vector2i, to: Vector2i) -> bool:
	return from + direction_towards(from, to) * distance(from, to) == to


## Cases touchées par une attaque lancée de `origin` sur `target`. La case du lanceur n'en fait jamais partie.
## Chaque point d'étendue ajoute une case à la ligne, deux à l'arc, et deux points un rayon au cercle.
func zone(origin: Vector2i, target: Vector2i, form: SkillData.Form, extent: int) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	match form:
		SkillData.Form.ARC:
			result = _ring(origin, distance(origin, target))
			var aim: float = _flat(target - origin).angle()
			var turns: Dictionary[Vector2i, float] = {}
			for cell: Vector2i in result:
				turns[cell] = snappedf(absf(angle_difference(aim, _flat(cell - origin).angle())), 0.001)
			# À angle égal, l'ordre du board : le tri doit toujours donner le même arc.
			result.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return turns[a] < turns[b] if turns[a] != turns[b] else a < b)
			result = result.slice(0, 2 * extent - 1)
		SkillData.Form.DISC:
			result = area(target, floori(extent / 2.0))
		_:
			for step: int in extent:
				result.append(_beyond(origin, target, step))
	return result.filter(func(cell: Vector2i) -> bool: return contains(cell) and cell != origin)


## Case à `steps` pas derrière `target`, vue de `origin`.
func _beyond(origin: Vector2i, target: Vector2i, steps: int) -> Vector2i:
	var gap: int = distance(origin, target)
	# Le léger décalage départage deux cases à égale distance de la ligne.
	return origin + _round_to_cell(Vector2(target - origin) * (gap + steps) / gap + Vector2(0.0001, -0.0002))


func _ring(center: Vector2i, radius: int) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for y: int in range(-radius, radius + 1):
		for x: int in range(-radius, radius + 1):
			if distance(Vector2i.ZERO, Vector2i(x, y)) == radius:
				result.append(center + Vector2i(x, y))
	return result


## Position d'un écart sur des hexagones réguliers, pour mesurer de vrais angles.
func _flat(offset: Vector2i) -> Vector2:
	return Vector2((offset.x - offset.y) * 1.5, (offset.x + offset.y) * sqrt(3.0) / 2.0)


## Cône qui s'ouvre depuis `apex`, exclu : une case, puis trois, puis cinq…
func cone(apex: Vector2i, direction: Vector2i, reach: int) -> Array[Vector2i]:
	var turn: int = DIRECTIONS.find(direction)
	var sides: Array[Vector2i] = [DIRECTIONS[(turn + 1) % 6], DIRECTIONS[(turn + 5) % 6]]
	var result: Array[Vector2i] = []
	for step: int in range(1, reach + 1):
		result.append(apex + direction * step)
		for side: Vector2i in sides:
			for shift: int in range(1, step):
				result.append(apex + direction * (step - shift) + side * shift)
	return result.filter(contains)


## Centre de la case, dans le repère local du board.
func cell_to_local(cell: Vector2i) -> Vector2:
	return Vector2((cell.x - cell.y) * tile_size.x * 0.75, (cell.x + cell.y) * tile_size.y / 2.0)


## Case sous un point du board. Peut être hors de la grille : vérifier avec `contains`.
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


## Rectangle qui contient toutes les cases, dans le repère local du board.
func bounds() -> Rect2:
	var left: float = cell_to_local(Vector2i(0, size.y - 1)).x
	var right: float = cell_to_local(Vector2i(size.x - 1, 0)).x
	var bottom: float = cell_to_local(size - Vector2i.ONE).y
	return Rect2(Vector2(left, 0) - tile_size / 2.0, Vector2(right - left, bottom) + tile_size)


## Teinte de la case, entre 0 et 2. Deux voisines n'ont jamais la même.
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
