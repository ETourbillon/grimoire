class_name EncounterBuilder
extends RefCounted
## Tire un board jouable à partir d'une rencontre. La même graine redonne le même combat,
## quel que soit le build, pour pouvoir les comparer.


static func build(encounter: EncounterData, rng: RandomNumberGenerator, player_build: CharacterBuild = null,
		monster_power: int = 100) -> CombatState:
	while true:
		var state: CombatState = _try_build(encounter, rng, player_build, monster_power)
		if state != null:
			state.plan_enemies()
			return state
	return null


static func _try_build(encounter: EncounterData, rng: RandomNumberGenerator, player_build: CharacterBuild = null,
		monster_power: int = 100) -> CombatState:
	var state: CombatState = CombatState.new()
	state.grid = HexGrid.new(encounter.board_size)
	var bare: Array[Vector2i] = _shuffled(state.grid.cells(), rng)
	for patch: TerrainPatch in encounter.terrain:
		for _i: int in patch.patches:
			_grow(state, bare, patch, rng)
	var start: Vector2i = bare.pop_back()
	# Toutes les cases où l'on peut marcher doivent communiquer.
	if state.walking_distances(start).size() != state.grid.cells().filter(state.is_ground).size():
		return null
	state.entities.append(CombatEntity.new(encounter.player, start, true, player_build))
	# Les herbes hautes accueillent aussi les ennemis, qui peuvent s'y cacher dès le départ.
	for cell: Vector2i in state.terrain:
		if state.terrain[cell].hides_small:
			bare.append(cell)
	bare = _shuffled(bare, rng)
	for enemy: EntityData in encounter.enemies:
		var spot: int = bare.find_custom(func(cell: Vector2i) -> bool:
			return state.grid.distance(start, cell) >= encounter.min_enemy_distance)
		if spot == -1:
			return null
		var entity: CombatEntity = CombatEntity.new(enemy, bare.pop_at(spot), false, null, _power_modifiers(monster_power))
		if encounter.enemies.count(enemy) > 1:
			entity.number = 1 + state.entities.filter(func(other: CombatEntity) -> bool: return other.data == enemy).size()
		state.entities.append(entity)
	return state


## Pose un groupe de cases voisines, prises dans `bare`.
static func _grow(state: CombatState, bare: Array[Vector2i], patch: TerrainPatch, rng: RandomNumberGenerator) -> void:
	var edge: Array[Vector2i] = [bare.back()]
	for _i: int in patch.size:
		if edge.is_empty():
			return
		var cell: Vector2i = edge.pop_at(rng.randi_range(0, edge.size() - 1))
		bare.erase(cell)
		var spread: int = patch.terrain.gauge_spread
		state.set_terrain(cell, patch.terrain, patch.terrain.gauge + rng.randi_range(-spread, spread))
		for neighbor: Vector2i in state.grid.neighbors(cell):
			if neighbor in bare and neighbor not in edge:
				edge.append(neighbor)


## Force des monstres, en pourcentage : PV, dégâts, PA et PM d'un coup, dans le pipeline commun.
static func _power_modifiers(monster_power: int) -> Array[StatModifier]:
	var result: Array[StatModifier] = []
	if monster_power == 100:
		return result
	for stat: StringName in [StatModifier.MAX_HP, StatModifier.DAMAGE_DEALT, StatModifier.MAX_AP, StatModifier.MAX_MP]:
		var modifier: StatModifier = StatModifier.new()
		modifier.stat = stat
		modifier.kind = StatModifier.Kind.PERCENT
		modifier.value = monster_power - 100
		result.append(modifier)
	return result


## Array.shuffle utilise le hasard global, qui ne se rejoue pas.
static func _shuffled(cells: Array[Vector2i], rng: RandomNumberGenerator) -> Array[Vector2i]:
	for i: int in range(cells.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var swap: Vector2i = cells[i]
		cells[i] = cells[j]
		cells[j] = swap
	return cells
