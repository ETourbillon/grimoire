class_name EncounterBuilder
extends RefCounted
## Tire un board jouable à partir d'une rencontre. La même graine redonne le même combat,
## avec le même terrain et les mêmes départs en cases carrées et hexagonales, pour les comparer.


static func build(encounter: EncounterData, grid: TacticalGrid, rng: RandomNumberGenerator) -> CombatState:
	while true:
		var state: CombatState = _try_build(encounter, grid, rng)
		if state != null:
			state.plan_enemies()
			return state
	return null


static func _try_build(encounter: EncounterData, grid: TacticalGrid, rng: RandomNumberGenerator) -> CombatState:
	var state: CombatState = CombatState.new()
	# Le tirage doit convenir aux deux grilles : on garde la contrainte la plus stricte de chacune,
	# la circulation en carrés et la distance en hexagones.
	state.grid = SquareGrid.new(encounter.board_size)
	var spacing: HexGrid = HexGrid.new(encounter.board_size)
	var cells: Array[Vector2i] = _shuffled(state.grid.cells(), rng)
	for _i: int in encounter.obstacle_count:
		state.obstacles.append(cells.pop_back())
	var start: Vector2i = cells.pop_back()
	# Toutes les cases libres doivent communiquer.
	if state.walking_distances(start).size() != cells.size() + 1:
		return null
	state.entities.append(CombatEntity.new(encounter.player, start, true))
	for enemy: EntityData in encounter.enemies:
		var spot: int = cells.find_custom(func(cell: Vector2i) -> bool:
			return spacing.distance(start, cell) >= encounter.min_enemy_distance)
		if spot == -1:
			return null
		var entity: CombatEntity = CombatEntity.new(enemy, cells.pop_at(spot), false)
		if encounter.enemies.count(enemy) > 1:
			entity.number = 1 + state.entities.filter(func(other: CombatEntity) -> bool: return other.data == enemy).size()
		state.entities.append(entity)
	state.grid = grid
	return state


## Array.shuffle utilise le hasard global, qui ne se rejoue pas.
static func _shuffled(cells: Array[Vector2i], rng: RandomNumberGenerator) -> Array[Vector2i]:
	for i: int in range(cells.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var swap: Vector2i = cells[i]
		cells[i] = cells[j]
		cells[j] = swap
	return cells
