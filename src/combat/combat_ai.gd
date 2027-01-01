class_name CombatAi
extends RefCounted
## Tour d'un ennemi : il agit dès qu'il en a l'occasion, sans prévenir. Déterministe : à état égal, décision égale.

const HIT_SCORE: float = 100.0
## Parmi les cases d'où frapper, la plus loin du héros.
const DISTANCE_SCORE: float = 2.0
const STEP_COST: float = 0.1
## Par point de dégâts ou de brûlure subi pour frapper : assez pour choisir une autre case, pas pour renoncer.
const HAZARD_COST: float = 10.0
## Le même point, en pas de détour, pour qui s'approche seulement : il traverse si le détour est trop long.
const HAZARD_STEPS: int = 2
## Attrait d'une cachette, et de l'eau par brûlure éteinte.
const HIDING_SCORE: float = 0.5
const WATER_SCORE: float = 2.0


## Un cadavre à portée passe avant le joueur, et le joueur à portée passe avant un cadavre lointain.
static func take_turn(state: CombatState, index: int) -> Array[CombatEvent]:
	var entity: CombatEntity = state.entities[index]
	var events: Array[CombatEvent] = []
	# Sans compétence, c'est un mannequin.
	if entity.data.skills.is_empty():
		return events
	if entity.data.corpse_use != EntityData.CorpseUse.NONE and _use_nearby_corpse(state, index, events):
		return events
	# Un joueur invisible ne se vise pas.
	var strike: Strike = null if state.is_hidden(CombatState.PLAYER) else _best_strike(state, index)
	if entity.data.corpse_use != EntityData.CorpseUse.NONE and not state.corpses.is_empty() and (strike == null or strike.skill == null):
		events.append_array(state.move(index, _closest_to_corpse(state, index)))
		return events
	if strike == null:
		return events
	events.append_array(state.move(index, strike.cell))
	if strike.skill == null:
		return events
	for _repeat: int in state.attacks_per_turn(index, strike.skill):
		if not entity.is_alive() or not state.player().is_alive() \
				or not can_hit_player(state, index, strike.skill, strike.direction, entity.cell):
			break
		events.append_array(state.force_skill(index, strike.skill, strike.direction))
	return events


static func can_hit_player(state: CombatState, index: int, skill: SkillData, direction: Vector2i, from: Vector2i) -> bool:
	return state.player().cell in state.affected_cells(index, skill, direction, from)


## Ce qu'un ennemi peut atteindre à son prochain tour, d'où qu'il frappe. Le joueur n'arrête pas les tirs :
## la zone reste juste s'il se déplace.
static func threatened_cells(state: CombatState, index: int) -> Array[Vector2i]:
	var board: CombatState = state.copy()
	board.player().cell = CombatState.OFF_BOARD
	board.entities[index].refill()
	var found: Dictionary[Vector2i, bool] = {}
	if board.entities[index].skips_turn():
		return []
	for from: Vector2i in board.reachable_paths(index):
		for skill: SkillData in board.entities[index].data.skills:
			for direction: Vector2i in board.aims(index, skill, from):
				for cell: Vector2i in board.affected_cells(index, skill, direction, from):
					if board.is_ground(cell):
						found[cell] = true
	return found.keys()


## Va jusqu'au cadavre le plus proche et s'en sert. Faux si aucun n'est à sa portée.
static func _use_nearby_corpse(state: CombatState, index: int, events: Array[CombatEvent]) -> bool:
	var paths: Dictionary[Vector2i, Array] = state.reachable_paths(index)
	var best_cell: Vector2i = CombatState.OFF_BOARD
	var best_corpse: Vector2i = CombatState.OFF_BOARD
	var best_score: float = -INF
	for cell: Vector2i in paths:
		for corpse: Vector2i in state.corpses:
			if state.grid.distance(cell, corpse) > state.entities[index].data.corpse_reach:
				continue
			var score: float = -paths[cell].size() + _ground_score(state, state.entities[index], cell, paths[cell])
			if score > best_score:
				best_score = score
				best_cell = cell
				best_corpse = corpse
	if best_score == -INF:
		return false
	events.append_array(state.move(index, best_cell))
	if state.entities[index].is_alive():
		events.append_array(state.use_corpse(index, best_corpse))
	return true


static func _closest_to_corpse(state: CombatState, index: int) -> Vector2i:
	var paths: Dictionary[Vector2i, Array] = state.reachable_paths(index)
	var best_cell: Vector2i = state.entities[index].cell
	var best_score: float = -INF
	for corpse: Vector2i in state.corpses:
		var distances: Dictionary[Vector2i, int] = state.walking_distances(corpse, HAZARD_STEPS)
		for cell: Vector2i in paths:
			var score: float = -distances.get(cell, 999) - paths[cell].size() * STEP_COST \
				+ _ground_score(state, state.entities[index], cell, paths[cell], HAZARD_STEPS)
			if score > best_score:
				best_score = score
				best_cell = cell
	return best_cell


## La meilleure case accessible, et le coup qui touche le joueur depuis elle s'il y en a un.
static func _best_strike(state: CombatState, index: int) -> Strike:
	var entity: CombatEntity = state.entities[index]
	var distances: Dictionary[Vector2i, int] = state.walking_distances(state.player().cell, HAZARD_STEPS)
	var paths: Dictionary[Vector2i, Array] = state.reachable_paths(index)
	var best: Strike = Strike.new()
	best.cell = entity.cell
	var best_score: float = -INF
	for cell: Vector2i in paths:
		var score: float = -distances.get(cell, 999) - paths[cell].size() * STEP_COST \
			+ _ground_score(state, entity, cell, paths[cell], HAZARD_STEPS)
		var skill: SkillData = null
		var aim: Vector2i = Vector2i.ZERO
		for candidate: SkillData in entity.data.skills:
			if skill == null:
				aim = _aim_at_player(state, index, candidate, cell)
				skill = candidate if aim != CombatState.OFF_BOARD else null
		if skill != null:
			score = HIT_SCORE + DISTANCE_SCORE * state.grid.distance(cell, state.player().cell) - paths[cell].size() * STEP_COST \
				+ _ground_score(state, entity, cell, paths[cell])
		if score > best_score:
			best_score = score
			best.cell = cell
			best.skill = skill
			best.direction = aim
	return best


## Comment viser pour toucher le joueur depuis cette case, ou OFF_BOARD.
static func _aim_at_player(state: CombatState, index: int, skill: SkillData, from: Vector2i) -> Vector2i:
	for aim: Vector2i in state.aims(index, skill, from):
		# Viser droit sur lui suffit : inutile d'essayer les autres cases.
		if skill.shape == SkillData.Shape.TARGET and from + aim != state.player().cell:
			continue
		if can_hit_player(state, index, skill, aim, from):
			return aim
	return CombatState.OFF_BOARD


static func _ground_score(state: CombatState, entity: CombatEntity, cell: Vector2i, path: Array,
		hazard_cost: float = HAZARD_COST) -> float:
	var score: float = 0.0
	for step: Vector2i in path:
		score -= hazard_cost * state.hazard_level(step)
	if state.terrain.has(cell):
		var ground: TerrainData = state.terrain[cell]
		if ground.hides_small and entity.data.small:
			score += HIDING_SCORE
		if ground.steam_radius > 0:
			score += WATER_SCORE * entity.burns()
	return score


## Une case où se placer, et ce qu'on y fait.
class Strike:
	var cell: Vector2i
	var skill: SkillData = null
	var direction: Vector2i = Vector2i.ZERO
