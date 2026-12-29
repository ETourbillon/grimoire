class_name CombatAi
extends RefCounted
## Placement et annonce d'un ennemi. Déterministe : à état égal, décision égale.

const HIT_SCORE: float = 100.0
const STEP_COST: float = 0.1
## Par point de dégâts ou de brûlure subi en chemin : assez pour contourner des flammes, pas pour renoncer devant des ronces.
const HAZARD_COST: float = 10.0
## Attrait d'une cachette, et de l'eau par brûlure éteinte.
const HIDING_SCORE: float = 1.5
const WATER_SCORE: float = 2.0


## Se place puis annonce la prochaine action, s'il y en a une d'utile.
static func plan(state: CombatState, index: int) -> Array[CombatEvent]:
	var entity: CombatEntity = state.entities[index]
	entity.intent = null
	for skill: SkillData in entity.data.skills:
		if skill.pursues:
			entity.intent = skill
			entity.intent_direction = Vector2i.ZERO
			return []
	# Un joueur invisible ne se vise pas : l'ennemi attend.
	if state.is_hidden(CombatState.PLAYER):
		return []
	return _reposition(state, index, entity.data.skills)


## Course d'un poursuivant, juste avant de frapper.
static func approach(state: CombatState, index: int, skill: SkillData) -> Array[CombatEvent]:
	var events: Array[CombatEvent] = _reposition(state, index, [skill])
	state.entities[index].intent = null
	return events


static func can_hit_player(state: CombatState, index: int, skill: SkillData, direction: Vector2i, from: Vector2i) -> bool:
	return state.player().cell in state.affected_cells(index, skill, direction, from)


## Va sur la meilleure case accessible et note dans `intent` le coup qui touche le joueur depuis elle.
static func _reposition(state: CombatState, index: int, skills: Array[SkillData]) -> Array[CombatEvent]:
	var entity: CombatEntity = state.entities[index]
	var distances: Dictionary[Vector2i, int] = state.walking_distances(state.player().cell)
	var paths: Dictionary[Vector2i, Array] = state.reachable_paths(index)
	var best_cell: Vector2i = entity.cell
	var best_score: float = -INF
	for cell: Vector2i in paths:
		var gap: int = absi(distances.get(cell, 999) - entity.data.preferred_distance)
		var score: float = -gap - paths[cell].size() * STEP_COST + _ground_score(state, entity, cell, paths[cell])
		var skill: SkillData = null
		var aim: Vector2i = Vector2i.ZERO
		for candidate: SkillData in skills:
			for direction: Vector2i in state.aim_directions(candidate):
				if skill == null and can_hit_player(state, index, candidate, direction, cell):
					skill = candidate
					aim = direction
		if skill != null:
			score += HIT_SCORE
		if score > best_score:
			best_score = score
			best_cell = cell
			entity.intent = skill
			entity.intent_direction = aim
	return state.move(index, best_cell)


static func _ground_score(state: CombatState, entity: CombatEntity, cell: Vector2i, path: Array) -> float:
	var score: float = 0.0
	for step: Vector2i in path:
		if state.is_hazard(step):
			score -= HAZARD_COST * (state.terrain[step].entry_damage + state.terrain[step].entry_charges)
	if state.terrain.has(cell):
		var ground: TerrainData = state.terrain[cell]
		if ground.hides_small and entity.data.small:
			score += HIDING_SCORE
		if ground.steam_radius > 0:
			score += WATER_SCORE * entity.burns()
	return score
