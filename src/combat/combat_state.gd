class_name CombatState
extends RefCounted
## Règles du combat, sans affichage ni hasard. Une copie sert à prévoir l'effet d'une action.

enum Outcome { ONGOING, VICTORY, DEFEAT }

const PLAYER: int = 0

var grid: HexGrid
var obstacles: Array[Vector2i] = []
## Le joueur est toujours en premier. Les morts restent dans la liste.
var entities: Array[CombatEntity] = []
var turn: int = 1


func copy() -> CombatState:
	var other: CombatState = CombatState.new()
	other.grid = grid
	other.obstacles = obstacles
	other.turn = turn
	for entity: CombatEntity in entities:
		other.entities.append(entity.copy())
	return other


func player() -> CombatEntity:
	return entities[PLAYER]


func outcome() -> Outcome:
	if not player().is_alive():
		return Outcome.DEFEAT
	for entity: CombatEntity in entities:
		if entity.is_alive() and not entity.is_player:
			return Outcome.ONGOING
	return Outcome.VICTORY


## Index de l'entité vivante sur la case, ou -1.
func entity_at(cell: Vector2i) -> int:
	for i: int in entities.size():
		if entities[i].is_alive() and entities[i].cell == cell:
			return i
	return -1


func is_ground(cell: Vector2i) -> bool:
	return grid.contains(cell) and cell not in obstacles


func is_free(cell: Vector2i) -> bool:
	return is_ground(cell) and entity_at(cell) == -1


## Chemins les plus courts vers chaque case accessible, case de départ exclue du chemin.
func reachable_paths(index: int) -> Dictionary[Vector2i, Array]:
	var start: Vector2i = entities[index].cell
	var paths: Dictionary[Vector2i, Array] = {start: []}
	var frontier: Array[Vector2i] = [start]
	for _step: int in entities[index].mp:
		var next: Array[Vector2i] = []
		for cell: Vector2i in frontier:
			for neighbor: Vector2i in grid.neighbors(cell):
				if paths.has(neighbor) or not is_free(neighbor):
					continue
				paths[neighbor] = paths[cell] + [neighbor]
				next.append(neighbor)
		frontier = next
	return paths


## Distance de marche depuis une case, en ignorant les entités.
func walking_distances(from: Vector2i) -> Dictionary[Vector2i, int]:
	var distances: Dictionary[Vector2i, int] = {from: 0}
	var queue: Array[Vector2i] = [from]
	while not queue.is_empty():
		var cell: Vector2i = queue.pop_front()
		for neighbor: Vector2i in grid.neighbors(cell):
			if is_ground(neighbor) and not distances.has(neighbor):
				distances[neighbor] = distances[cell] + 1
				queue.append(neighbor)
	return distances


func move(index: int, destination: Vector2i) -> Array[CombatEvent]:
	var paths: Dictionary[Vector2i, Array] = reachable_paths(index)
	if destination == entities[index].cell or not paths.has(destination):
		return []
	var event: CombatEvent = CombatEvent.new(CombatEvent.Kind.MOVE, index)
	event.cells.assign(paths[destination])
	entities[index].mp -= event.cells.size()
	entities[index].cell = destination
	return [event]


func can_pay(index: int, skill: SkillData) -> bool:
	var entity: CombatEntity = entities[index]
	return entity.ap >= entity.skill_stat(skill, StatModifier.AP_COST) \
		and entity.mp >= entity.skill_stat(skill, StatModifier.MP_COST)


## Directions dans lesquelles la compétence peut se viser.
func aim_directions(skill: SkillData) -> Array[Vector2i]:
	if skill.shape == SkillData.Shape.AROUND:
		return [Vector2i.ZERO]
	return grid.directions()


## Cases touchées si l'entité utilisait la compétence depuis `origin`.
func affected_cells(index: int, skill: SkillData, direction: Vector2i, origin: Vector2i) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	var reach: int = entities[index].skill_stat(skill, StatModifier.REACH)
	if skill.shape == SkillData.Shape.AROUND:
		for cell: Vector2i in grid.area(origin, reach):
			if cell != origin and is_ground(cell):
				result.append(cell)
		return result
	for step: int in range(1, reach + 1):
		var cell: Vector2i = origin + direction * step
		if not is_ground(cell):
			break
		result.append(cell)
		var occupant: int = entity_at(cell)
		if occupant != -1 and occupant != index and not skill.piercing:
			break
	return result


func use_skill(index: int, skill: SkillData, direction: Vector2i) -> Array[CombatEvent]:
	if not can_pay(index, skill):
		return []
	entities[index].ap -= entities[index].skill_stat(skill, StatModifier.AP_COST)
	entities[index].mp -= entities[index].skill_stat(skill, StatModifier.MP_COST)
	return _resolve_skill(index, skill, direction)


## Dégâts d'un seul coup, avant recul.
func hit_damage(attacker: CombatEntity, skill: SkillData, target: CombatEntity) -> int:
	var tags: Array[StringName] = attacker.attack_tags(skill)
	var amount: float = attacker.weapon.power * skill.power_ratio
	amount = StatModifier.resolve(amount, StatModifier.DAMAGE_DEALT, attacker.active_modifiers(), tags)
	amount = StatModifier.resolve(amount, StatModifier.DAMAGE_TAKEN, target.active_modifiers(), tags)
	return roundi(amount)


## Première moitié de la phase ennemie : les auras agissent, les états blessent, puis les actions annoncées se résolvent.
func resolve_intents() -> Array[CombatEvent]:
	var events: Array[CombatEvent] = []
	_resolve_auras(events)
	_resolve_statuses(events)
	for i: int in entities.size():
		var entity: CombatEntity = entities[i]
		var skill: SkillData = entity.intent
		entity.intent = null
		if skill != null and entity.is_alive():
			if skill.pursues:
				entity.refill()
				events.append_array(CombatAi.approach(self, i, skill))
				if not CombatAi.can_hit_player(self, i, skill, entity.intent_direction, entity.cell):
					continue
			events.append_array(_resolve_skill(i, skill, entity.intent_direction))
		if not player().is_alive():
			break
	return events


## Seconde moitié : les ennemis se placent et annoncent leur prochaine action.
func plan_enemies() -> Array[CombatEvent]:
	var events: Array[CombatEvent] = []
	for i: int in entities.size():
		if entities[i].is_alive() and not entities[i].is_player:
			entities[i].refill()
			events.append_array(CombatAi.plan(self, i))
	return events


func start_next_turn() -> void:
	turn += 1
	for entity: CombatEntity in entities:
		entity.decay_statuses()
	player().refill()


func _resolve_skill(index: int, skill: SkillData, direction: Vector2i) -> Array[CombatEvent]:
	var attacker: CombatEntity = entities[index]
	var cast: CombatEvent = CombatEvent.new(CombatEvent.Kind.SKILL, index)
	cast.cells = affected_cells(index, skill, direction, attacker.cell)
	var events: Array[CombatEvent] = [cast]
	var targets: Array[int] = []
	for cell: Vector2i in cast.cells:
		var target: int = entity_at(cell)
		if target != -1 and (skill.hits_own_side or entities[target].is_player != attacker.is_player):
			targets.append(target)
	# Les plus éloignés reculent d'abord, pour ne pas bloquer ceux de devant.
	targets.reverse()
	cast.skill = skill
	cast.amount = targets.size()
	var impacts: Array[Vector2i] = []
	for target: int in targets:
		impacts.append(entities[target].cell)
		var hits: int = 0
		var dealt: int = 0
		for _hit: int in attacker.skill_stat(skill, StatModifier.HITS):
			if entities[target].is_alive():
				dealt += _damage(target, index, hit_damage(attacker, skill, entities[target]), CombatEvent.Cause.HIT, events)
				hits += 1
		_apply_inflicted(target, index, skill, dealt, events)
		_apply_affinity_statuses(target, index, hits, events)
	for affinity: AffinityData in attacker.affinities:
		if affinity.blast_radius > 0:
			for impact: Vector2i in impacts:
				_blast(impact, index, affinity, events)
	for target: int in targets:
		if skill.push > 0 and entities[target].is_alive():
			_push(target, index, skill, direction, events)
	return events


func _apply_affinity_statuses(target: int, source: int, hits: int, events: Array[CombatEvent]) -> void:
	for affinity: AffinityData in entities[source].affinities:
		if affinity.status == null or not entities[target].is_alive():
			continue
		_add_status(target, source, affinity.status, hits * affinity.power(entities[source].modifiers), events)


## États posés par l'arbre ou l'arme, en proportion des dégâts infligés.
func _apply_inflicted(target: int, source: int, skill: SkillData, dealt: int, events: Array[CombatEvent]) -> void:
	for modifier: StatModifier in entities[source].active_modifiers():
		if modifier.stat == StatModifier.INFLICT and modifier.applies_to(entities[source].attack_tags(skill)):
			_add_status(target, source, modifier.status, roundi(dealt * modifier.value / 100.0), events)


func _add_status(target: int, source: int, status: StatusData, charges: int, events: Array[CombatEvent]) -> void:
	if charges <= 0 or not entities[target].is_alive():
		return
	var event: CombatEvent = CombatEvent.new(CombatEvent.Kind.STATUS, target)
	event.source = source
	event.status = status
	event.amount = charges
	entities[target].statuses[status] = entities[target].statuses.get(status, 0) + charges
	events.append(event)


## Compte les tours passés près d'un porteur d'aura, et touche ceux qui s'y attardent.
func _resolve_auras(events: Array[CombatEvent]) -> void:
	for source: int in entities.size():
		for affinity: AffinityData in entities[source].affinities:
			if affinity.aura_radius == 0 or not entities[source].is_alive():
				continue
			for i: int in entities.size():
				if not entities[i].is_alive() or entities[i].is_player == entities[source].is_player:
					continue
				if grid.distance(entities[source].cell, entities[i].cell) > affinity.aura_radius:
					entities[i].exposure = 0
					continue
				entities[i].exposure += 1
				var event: CombatEvent = CombatEvent.new(CombatEvent.Kind.EXPOSURE, i)
				event.source = source
				event.status = affinity.status
				event.amount = entities[i].exposure
				events.append(event)
				if entities[i].exposure >= affinity.aura_delay:
					_add_status(i, source, affinity.status, affinity.power(entities[source].modifiers), events)


## Touche tout le monde autour de l'impact, lanceur compris.
func _blast(center: Vector2i, source: int, affinity: AffinityData, events: Array[CombatEvent]) -> void:
	var event: CombatEvent = CombatEvent.new(CombatEvent.Kind.BLAST, source)
	event.cells = grid.area(center, affinity.blast_radius).filter(is_ground)
	events.append(event)
	var power: int = affinity.power(entities[source].modifiers)
	for i: int in entities.size():
		if entities[i].is_alive() and entities[i].cell in event.cells:
			_damage(i, source, entities[i].stat(StatModifier.DAMAGE_TAKEN, power), CombatEvent.Cause.BLAST, events)


func _resolve_statuses(events: Array[CombatEvent]) -> void:
	for i: int in entities.size():
		for status: StatusData in entities[i].statuses:
			var amount: int = status.damage_per_charge * entities[i].statuses[status]
			if amount > 0 and entities[i].is_alive():
				_damage(i, -1, amount, CombatEvent.Cause.STATUS, events, status)


## Renvoie les PV réellement perdus.
func _damage(target: int, source: int, amount: int, cause: CombatEvent.Cause, events: Array[CombatEvent],
		status: StatusData = null) -> int:
	var event: CombatEvent = CombatEvent.new(CombatEvent.Kind.DAMAGE, target)
	event.source = source
	event.cause = cause
	event.status = status
	event.amount = mini(amount, entities[target].hp)
	entities[target].hp -= event.amount
	events.append(event)
	if not entities[target].is_alive():
		events.append(CombatEvent.new(CombatEvent.Kind.DEATH, target))
	return event.amount


func _push(target: int, source: int, skill: SkillData, direction: Vector2i, events: Array[CombatEvent]) -> void:
	var event: CombatEvent = CombatEvent.new(CombatEvent.Kind.PUSH, target)
	event.source = source
	var blocker: int = -1
	var push: int = entities[source].skill_stat(skill, StatModifier.PUSH)
	for _step: int in push:
		var next: Vector2i = entities[target].cell + direction
		if not is_free(next):
			blocker = entity_at(next)
			break
		entities[target].cell = next
		event.cells.append(next)
	if not event.cells.is_empty():
		events.append(event)
	var impact: int = (push - event.cells.size()) * entities[source].skill_stat(skill, StatModifier.COLLISION_DAMAGE)
	if impact > 0:
		_damage(target, source, impact, CombatEvent.Cause.COLLISION, events)
		if blocker != -1:
			_damage(blocker, source, impact, CombatEvent.Cause.COLLISION, events)
