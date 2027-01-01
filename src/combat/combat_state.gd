class_name CombatState
extends RefCounted
## Règles du combat, sans affichage ni hasard. Une copie sert à prévoir l'effet d'une action.

enum Outcome { ONGOING, VICTORY, DEFEAT }

const PLAYER: int = 0
const OFF_BOARD: Vector2i = Vector2i(-99, -99)
## Fins de tour pendant lesquelles un cadavre reste sur le board.
const CORPSE_TURNS: int = 3
## Consommer un cadavre : une fois par combat.
const CONSUME_AP: int = 2
const CONSUME_REACH: int = 3
## Attaque qui partage sa puissance, en pourcentage : gain par coup en plus, perte par point de zone en plus,
## perte par malus impossible à payer.
const EXTRA_HIT: int = 10
const EXTRA_ZONE: int = 10
const UNPAID: int = 15
## Un éclair saute à cette distance.
const CHAIN_REACH: int = 2

var grid: HexGrid
## Au plus un terrain par case, et sa réserve (voir `TerrainData.gauge`).
var terrain: Dictionary[Vector2i, TerrainData] = {}
var gauges: Dictionary[Vector2i, int] = {}
## Cases dans la vapeur, avec les tours qu'il lui reste.
var steam: Dictionary[Vector2i, int] = {}
## Traces de cendre. Vrai si ce sont celles du joueur.
var tracks: Dictionary[Vector2i, bool] = {}
## Au plus un cadavre par case.
var corpses: Dictionary[Vector2i, Corpse] = {}
## Le joueur est toujours en premier. Les morts restent dans la liste, et un sbire relevé s'ajoute à la fin.
var entities: Array[CombatEntity] = []
var turn: int = 1
## Le héros a déjà consommé un cadavre.
var has_consumed: bool = false
## Entre la fin du tour du joueur et le début du suivant.
var _enemy_phase: bool = false


func copy() -> CombatState:
	var other: CombatState = CombatState.new()
	other.grid = grid
	other.terrain = terrain.duplicate()
	other.gauges = gauges.duplicate()
	other.steam = steam.duplicate()
	other.tracks = tracks.duplicate()
	for cell: Vector2i in corpses:
		other.corpses[cell] = corpses[cell].copy()
	other._enemy_phase = _enemy_phase
	other.has_consumed = has_consumed
	other.turn = turn
	for entity: CombatEntity in entities:
		other.entities.append(entity.copy())
	return other


## Le combat tel que le joueur le voit : les ennemis cachés sont sortis du board. Pour prévoir sans rien trahir.
func seen_by_player() -> CombatState:
	var other: CombatState = copy()
	for i: int in entities.size():
		if not entities[i].is_player and is_hidden(i):
			other.entities[i].cell = OFF_BOARD
	return other


## Invisible pour ses adversaires.
func is_hidden(index: int) -> bool:
	var entity: CombatEntity = entities[index]
	if not entity.is_alive() or entity.revealed:
		return false
	return steam.has(entity.cell) or (entity.data.small and terrain.has(entity.cell) and terrain[entity.cell].hides_small)


func hidden_enemies() -> int:
	return range(entities.size()).filter(func(i: int) -> bool: return not entities[i].is_player and is_hidden(i)).size()


func set_terrain(cell: Vector2i, data: TerrainData, gauge: int = -1) -> void:
	gauges.erase(cell)
	if data == null:
		terrain.erase(cell)
		return
	terrain[cell] = data
	if data.gauge > 0:
		gauges[cell] = data.gauge if gauge < 0 else gauge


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
	return grid.contains(cell) and not is_obstacle(cell)


func is_obstacle(cell: Vector2i) -> bool:
	return terrain.has(cell) and terrain[cell].blocks


func is_hazard(cell: Vector2i) -> bool:
	return terrain.has(cell) and terrain[cell].is_hazard()


## Dégâts et brûlures que subit qui entre sur cette case.
func hazard_level(cell: Vector2i) -> int:
	return terrain[cell].entry_damage + terrain[cell].entry_charges if is_hazard(cell) else 0


func is_free(cell: Vector2i) -> bool:
	return is_ground(cell) and entity_at(cell) == -1


## Chemin vers chaque case accessible, case de départ exclue. Il contourne flammes et ronces quand c'est possible,
## et ignore les adversaires cachés : on ne les découvre qu'en les heurtant.
func reachable_paths(index: int) -> Dictionary[Vector2i, Array]:
	var paths: Dictionary[Vector2i, Array] = _spread_paths(index, true)
	var risky: Dictionary[Vector2i, Array] = _spread_paths(index, false)
	for cell: Vector2i in risky:
		if not paths.has(cell):
			paths[cell] = risky[cell]
	return paths


func _spread_paths(index: int, careful: bool) -> Dictionary[Vector2i, Array]:
	var start: Vector2i = entities[index].cell
	var paths: Dictionary[Vector2i, Array] = {start: []}
	var frontier: Array[Vector2i] = [start]
	for _step: int in entities[index].mp:
		var next: Array[Vector2i] = []
		for cell: Vector2i in frontier:
			if careful and cell != start and is_hazard(cell):
				continue
			for neighbor: Vector2i in grid.neighbors(cell):
				if paths.has(neighbor) or not is_ground(neighbor) or _is_seen_at(neighbor, index):
					continue
				paths[neighbor] = paths[cell] + [neighbor]
				next.append(neighbor)
		frontier = next
	return paths


## Vrai si une entité occupe la case et que `viewer` la voit.
func _is_seen_at(cell: Vector2i, viewer: int) -> bool:
	var occupant: int = entity_at(cell)
	return occupant != -1 and (entities[occupant].is_player == entities[viewer].is_player or not is_hidden(occupant))


## Distance de marche jusqu'à une case, en ignorant les entités.
## Chaque point de dégâts ou de brûlure subi en chemin compte pour `hazard_steps` pas de plus.
func walking_distances(from: Vector2i, hazard_steps: int = 0) -> Dictionary[Vector2i, int]:
	var distances: Dictionary[Vector2i, int] = {from: 0}
	var queue: Array[Vector2i] = [from]
	while not queue.is_empty():
		var cell: Vector2i = queue.pop_front()
		# On y entre en venant de la case voisine.
		var distance: int = distances[cell] + 1 + hazard_steps * hazard_level(cell)
		for neighbor: Vector2i in grid.neighbors(cell):
			if is_ground(neighbor) and distance < distances.get(neighbor, distance + 1):
				distances[neighbor] = distance
				queue.append(neighbor)
	return distances


func move(index: int, destination: Vector2i) -> Array[CombatEvent]:
	var paths: Dictionary[Vector2i, Array] = reachable_paths(index)
	if destination == entities[index].cell or not paths.has(destination):
		return []
	var events: Array[CombatEvent] = []
	var path: Array[Vector2i] = []
	path.assign(paths[destination])
	for i: int in path.size():
		var blocker: int = entity_at(path[i])
		if blocker != -1:
			_reveal(blocker, events)
			path = path.slice(0, i)
			break
	entities[index].mp -= _travel(index, path, CombatEvent.Kind.MOVE, -1, events)
	return events


func can_pay(index: int, skill: SkillData) -> bool:
	var entity: CombatEntity = entities[index]
	return entity.ap >= entity.skill_stat(skill, StatModifier.AP_COST) \
		and entity.mp >= entity.skill_stat(skill, StatModifier.MP_COST) \
		and entity.gauge >= skill.gauge_cost


## Façons de viser depuis `origin` : des directions, ou pour TARGET l'écart vers chaque case à portée.
func aims(index: int, skill: SkillData, origin: Vector2i) -> Array[Vector2i]:
	match skill.shape:
		SkillData.Shape.AROUND:
			return [Vector2i.ZERO]
		SkillData.Shape.LINE:
			return grid.directions()
	var result: Array[Vector2i] = []
	for cell: Vector2i in grid.area(origin, entities[index].skill_stat(skill, StatModifier.REACH)):
		if cell != origin and (not skill.straight or grid.is_straight(origin, cell)):
			result.append(cell - origin)
	return result


## Cases touchées si l'entité utilisait la compétence depuis `origin`. Un obstacle est touché, mais arrête une ligne.
func affected_cells(index: int, skill: SkillData, direction: Vector2i, origin: Vector2i) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	var reach: int = entities[index].skill_stat(skill, StatModifier.REACH)
	if skill.shape == SkillData.Shape.AROUND:
		for cell: Vector2i in grid.area(origin, reach):
			if cell != origin:
				result.append(cell)
		return result
	if skill.shape == SkillData.Shape.TARGET:
		return grid.zone(origin, origin + direction, entities[index].form, entities[index].skill_stat(skill, StatModifier.ZONE))
	for step: int in range(1, reach + 1):
		var cell: Vector2i = origin + direction * step
		if not grid.contains(cell):
			break
		result.append(cell)
		if is_obstacle(cell):
			break
		var occupant: int = entity_at(cell)
		if occupant != -1 and occupant != index and not skill.piercing:
			break
	return result


func use_skill(index: int, skill: SkillData, direction: Vector2i) -> Array[CombatEvent]:
	if not can_pay(index, skill):
		return []
	entities[index].ap -= entities[index].skill_stat(skill, StatModifier.AP_COST)
	entities[index].mp -= entities[index].skill_stat(skill, StatModifier.MP_COST)
	entities[index].gauge -= skill.gauge_cost
	return _resolve_skill(index, skill, direction)


## Dégâts d'un seul coup, avant recul. Sans cible, contre un obstacle.
static func hit_damage(attacker: CombatEntity, skill: SkillData, target: CombatEntity = null) -> int:
	var amount: float = attack_power(attacker, skill)
	if skill.shares_power:
		var hits: int = attacker.skill_stat(skill, StatModifier.HITS)
		var extra_zone: int = attacker.skill_stat(skill, StatModifier.ZONE) - 1
		amount *= (1.0 + EXTRA_HIT / 100.0 * (hits - 1)) * maxf(0.3, 1.0 - EXTRA_ZONE / 100.0 * extra_zone) / hits
		amount = maxf(1.0, roundf(amount))
	if target != null:
		amount = StatModifier.resolve(amount, StatModifier.DAMAGE_TAKEN, target.active_modifiers(), attacker.attack_tags(skill))
		for affinity: AffinityData in attacker.affinities:
			if affinity.shatters != null and target.statuses.has(affinity.shatters):
				amount *= 1.0 + affinity.shatter_percent / 100.0
	return roundi(amount)


## Puissance totale d'une attaque, avant partage entre ses coups.
static func attack_power(attacker: CombatEntity, skill: SkillData) -> float:
	var modifiers: Array[StatModifier] = attacker.active_modifiers()
	if skill.shares_power and attacker.unpaid_penalties(skill) > 0:
		var penalty: StatModifier = StatModifier.new()
		penalty.kind = StatModifier.Kind.PERCENT
		penalty.value = -UNPAID * attacker.unpaid_penalties(skill)
		modifiers = modifiers.duplicate()
		modifiers.append(penalty)
	var amount: float = StatModifier.resolve(attacker.weapon.power * skill.power_ratio, StatModifier.DAMAGE_DEALT,
		modifiers, attacker.attack_tags(skill))
	# Aussi affaibli soit-il, un monstre fait toujours mal.
	return maxf(1.0, amount) if skill.power_ratio > 0.0 and skill.shape == SkillData.Shape.TARGET else amount


## Combien de fois un ennemi répète son attaque, selon ses PA. Toujours au moins une.
func attacks_per_turn(index: int, skill: SkillData) -> int:
	var entity: CombatEntity = entities[index]
	var cost: int = entity.skill_stat(skill, StatModifier.AP_COST)
	return 1 if cost == 0 else maxi(1, floori(float(entity.max_ap()) / cost))


## Le tour du joueur s'achève : son feu gagne le terrain autour de lui et ses états le blessent.
## C'est tout ce qu'il peut prévoir à coup sûr : la suite dépend des ennemis.
func end_player_turn() -> Array[CombatEvent]:
	var events: Array[CombatEvent] = []
	_enemy_phase = true
	_forget(false)
	_ignite_around_auras(events)
	_resolve_statuses(PLAYER, events)
	return events


## Chaque ennemi joue à son tour puis subit ses propres états. Ensuite le terrain évolue et les cadavres vieillissent.
func play_enemies() -> Array[CombatEvent]:
	var events: Array[CombatEvent] = end_player_turn()
	# Un sbire relevé pendant la phase ne joue qu'à la suivante.
	for i: int in range(1, entities.size()):
		if not player().is_alive():
			return events
		if not entities[i].is_alive():
			continue
		entities[i].refill()
		if not entities[i].skips_turn():
			events.append_array(CombatAi.take_turn(self, i))
		_resolve_auras(i, events)
		_resolve_statuses(i, events)
	_resolve_terrain(events)
	_age_corpses(events)
	return events


## Le héros peut-il consommer ce cadavre d'ici ?
func can_consume(cell: Vector2i) -> bool:
	return corpses.has(cell) and not has_consumed and player().ap >= CONSUME_AP and grid.distance(player().cell, cell) <= CONSUME_REACH


## Reste-t-il un cadavre que le héros pourrait consommer ce tour-ci, quitte à s'en approcher ?
func can_still_consume() -> bool:
	if corpses.is_empty() or has_consumed or not player().is_alive() or player().ap < CONSUME_AP:
		return false
	return reachable_paths(PLAYER).keys().any(func(from: Vector2i) -> bool:
		return corpses.keys().any(func(cell: Vector2i) -> bool: return grid.distance(from, cell) <= CONSUME_REACH))


func consume(cell: Vector2i) -> Array[CombatEvent]:
	if not can_consume(cell):
		return []
	var event: CombatEvent = CombatEvent.new(CombatEvent.Kind.CONSUME, corpses[cell].entity)
	event.source = PLAYER
	event.cells = [cell]
	player().ap -= CONSUME_AP
	has_consumed = true
	corpses.erase(cell)
	return [event]


## Attaque d'un ennemi, déjà comptée par `attacks_per_turn`.
func force_skill(index: int, skill: SkillData, direction: Vector2i) -> Array[CombatEvent]:
	return _resolve_skill(index, skill, direction)


## Le charognard dévore le cadavre pour se soigner, le fossoyeur le relève en sbire.
func use_corpse(index: int, cell: Vector2i) -> Array[CombatEvent]:
	var events: Array[CombatEvent] = []
	var entity: CombatEntity = entities[index]
	if not corpses.has(cell) or grid.distance(entity.cell, cell) > entity.data.corpse_reach:
		return events
	_reveal(index, events)
	corpses.erase(cell)
	match entity.data.corpse_use:
		EntityData.CorpseUse.DEVOUR:
			var event: CombatEvent = CombatEvent.new(CombatEvent.Kind.DEVOUR, index)
			event.cells = [cell]
			event.amount = mini(entity.max_hp() - entity.hp, roundi(entity.max_hp() * entity.data.devour_heal / 100.0))
			entity.hp += event.amount
			events.append(event)
		EntityData.CorpseUse.RAISE:
			var risen: CombatEntity = CombatEntity.new(entity.data.raises, _nearest(cell, is_free), false, null, entity.extra_modifiers)
			risen.grow(entity.growth.x, entity.growth.y)
			risen.number = 1 + entities.filter(func(other: CombatEntity) -> bool: return other.data == risen.data).size()
			entities.append(risen)
			var event: CombatEvent = CombatEvent.new(CombatEvent.Kind.RAISE, entities.size() - 1)
			event.source = index
			event.cells = [cell, risen.cell]
			events.append(event)
	return events


## Case la plus proche qui convient. À distance égale, la première du board.
func _nearest(from: Vector2i, suits: Callable) -> Vector2i:
	var best: Vector2i = OFF_BOARD
	for cell: Vector2i in grid.cells():
		if suits.call(cell) and (best == OFF_BOARD or grid.distance(from, cell) < grid.distance(from, best)):
			best = cell
	return best


func _leave_corpse(index: int, events: Array[CombatEvent]) -> void:
	if entities[index].is_player or not entities[index].data.leaves_corpse:
		return
	var cell: Vector2i = _nearest(entities[index].cell, func(spot: Vector2i) -> bool: return is_ground(spot) and not corpses.has(spot))
	if cell == OFF_BOARD:
		return
	corpses[cell] = Corpse.new(index, CORPSE_TURNS)
	var event: CombatEvent = CombatEvent.new(CombatEvent.Kind.CORPSE, index)
	event.cells = [cell]
	events.append(event)


func _remove_corpse(cell: Vector2i, source: int, events: Array[CombatEvent]) -> void:
	var event: CombatEvent = CombatEvent.new(CombatEvent.Kind.CORPSE_GONE, corpses[cell].entity)
	event.amount = entities[event.entity].experience()
	event.source = source
	event.cells = [cell]
	corpses.erase(cell)
	events.append(event)


func _age_corpses(events: Array[CombatEvent]) -> void:
	for cell: Vector2i in corpses.keys():
		corpses[cell].turns -= 1
		if corpses[cell].turns <= 0:
			_remove_corpse(cell, -1, events)


func start_next_turn() -> void:
	turn += 1
	_enemy_phase = false
	_forget(true)
	for cell: Vector2i in steam.keys():
		steam[cell] -= 1
		if steam[cell] <= 0:
			steam.erase(cell)
	for entity: CombatEntity in entities:
		entity.decay_statuses()
	player().refill()


## Les traces et les entités découvertes d'un camp s'oublient quand son tour recommence.
func _forget(player_side: bool) -> void:
	for entity: CombatEntity in entities:
		if entity.is_player == player_side:
			entity.revealed = false
	for cell: Vector2i in tracks.keys():
		if tracks[cell] == player_side:
			tracks.erase(cell)


func _resolve_skill(index: int, skill: SkillData, direction: Vector2i) -> Array[CombatEvent]:
	var attacker: CombatEntity = entities[index]
	var events: Array[CombatEvent] = []
	_reveal(index, events)
	var cast: CombatEvent = CombatEvent.new(CombatEvent.Kind.SKILL, index)
	cast.cells = affected_cells(index, skill, direction, attacker.cell)
	events.append(cast)
	var targets: Array[int] = []
	var obstacles: Array[Vector2i] = cast.cells.filter(is_obstacle)
	for cell: Vector2i in cast.cells:
		var target: int = entity_at(cell)
		if target != -1 and (skill.hits_own_side or entities[target].is_player != attacker.is_player):
			targets.append(target)
	# Le joueur détruit un cadavre en frappant sa case, sauf si quelqu'un s'y tient.
	var struck_corpses: Array[Vector2i] = []
	if attacker.is_player:
		struck_corpses = cast.cells.filter(func(cell: Vector2i) -> bool: return corpses.has(cell) and entity_at(cell) == -1)
	# Les plus éloignés reculent d'abord, pour ne pas bloquer ceux de devant.
	targets.reverse()
	cast.skill = skill
	cast.amount = targets.size() + obstacles.size() + struck_corpses.size()
	var impacts: Dictionary[int, Vector2i] = {}
	for target: int in targets:
		impacts[target] = entities[target].cell
		_reveal(target, events)
		if skill.consumes_burns:
			_consume_burns(target, index, events)
		var hits: int = 0
		var damage: int = hit_damage(attacker, skill, entities[target])
		var dealt: int = 0
		for _hit: int in attacker.skill_stat(skill, StatModifier.HITS):
			if entities[target].is_alive():
				dealt += _damage(target, index, damage, CombatEvent.Cause.HIT, events)
				hits += 1
		_apply_inflicted(target, index, skill, dealt, events)
		_apply_affinity_statuses(target, index, hits, events)
	for affinity: AffinityData in attacker.affinities:
		if affinity.blast_radius > 0:
			for target: int in targets:
				_blast(impacts[target], index, affinity, _detonate(target, affinity), events)
			_explode_steam(cast.cells, index, affinity, events)
	_chain_lightning(index, skill, targets, impacts, events)
	for target: int in targets:
		if skill.push > 0 and entities[target].is_alive():
			var away: Vector2i = _push_direction(skill, direction, attacker.cell, entities[target].cell)
			_push(target, index, skill, away, events)
	_heal_attacker(index, targets.size(), events)
	_strike_terrain(index, skill, direction, cast.cells, obstacles, events)
	for cell: Vector2i in struck_corpses:
		_remove_corpse(cell, index, events)
	return events


func _push_direction(skill: SkillData, aim: Vector2i, from: Vector2i, to: Vector2i) -> Vector2i:
	return aim if skill.shape == SkillData.Shape.LINE else grid.direction_towards(from, to)


## La foudre part de la dernière cible touchée et saute vers l'ennemi le plus proche qu'elle n'a pas encore frappé.
func _chain_lightning(source: int, skill: SkillData, targets: Array[int], impacts: Dictionary[int, Vector2i],
		events: Array[CombatEvent]) -> void:
	var jumps: int = 0
	var power: int = 0
	for affinity: AffinityData in entities[source].affinities:
		jumps += affinity.chain_jumps
		power += affinity.power(entities[source].modifiers) if affinity.chain_jumps > 0 else 0
	if jumps == 0 or targets.is_empty():
		return
	var from: Vector2i = impacts[targets[0]]
	var struck: Array[int] = targets.duplicate()
	for _jump: int in jumps:
		var next: int = -1
		for i: int in entities.size():
			if i in struck or not entities[i].is_alive() or entities[i].is_player == entities[source].is_player:
				continue
			var gap: int = grid.distance(from, entities[i].cell)
			if gap <= CHAIN_REACH and (next == -1 or gap < grid.distance(from, entities[next].cell)):
				next = i
		if next == -1:
			return
		var bolt: CombatEvent = CombatEvent.new(CombatEvent.Kind.BOLT, next)
		bolt.source = source
		bolt.cells = [from, entities[next].cell]
		events.append(bolt)
		from = entities[next].cell
		struck.append(next)
		_damage(next, source, power * mini(3, entities[source].skill_stat(skill, StatModifier.HITS)), CombatEvent.Cause.LIGHTNING, events)


func _heal_attacker(index: int, targets: int, events: Array[CombatEvent]) -> void:
	var entity: CombatEntity = entities[index]
	if targets == 0 or not entity.is_alive():
		return
	var amount: int = entity.stat(StatModifier.HEAL_ON_HIT, 0)
	for affinity: AffinityData in entity.affinities:
		amount += mini(affinity.heal_max, affinity.heal_base + affinity.heal_per_target * targets)
	amount = mini(amount, entity.max_hp() - entity.hp)
	if amount <= 0:
		return
	entity.hp += amount
	var event: CombatEvent = CombatEvent.new(CombatEvent.Kind.HEAL, index)
	event.amount = amount
	events.append(event)


## Ce que l'attaque fait aux cases : le feu enflamme, une lame dégage, un coup entame les rochers.
func _strike_terrain(index: int, skill: SkillData, direction: Vector2i, cells: Array[Vector2i], obstacles: Array[Vector2i],
		events: Array[CombatEvent]) -> void:
	var attacker: CombatEntity = entities[index]
	var tags: Array[StringName] = attacker.attack_tags(skill)
	var burns: bool = attacker.affinities.any(func(affinity: AffinityData) -> bool: return affinity.is_fire())
	for cell: Vector2i in cells:
		if burns:
			_ignite(cell, events)
		if terrain.has(cell) and terrain[cell].cut_by != &"" and terrain[cell].cut_by in tags:
			_change_terrain(cell, null, events)
	for cell: Vector2i in obstacles:
		var away: Vector2i = _push_direction(skill, direction, attacker.cell, cell)
		for _hit: int in attacker.skill_stat(skill, StatModifier.HITS):
			_strike_obstacle(cell, hit_damage(attacker, skill), index, events, away if &"bludgeoning" in tags else Vector2i.ZERO)


## `shards` : direction où partent les éclats si le coup est assez fort. ZERO : jamais d'éclats.
func _strike_obstacle(cell: Vector2i, amount: int, source: int, events: Array[CombatEvent], shards: Vector2i = Vector2i.ZERO) -> void:
	if not is_obstacle(cell) or amount <= 0:
		return
	var rock: TerrainData = terrain[cell]
	var left: int = gauges[cell]
	var event: CombatEvent = CombatEvent.new(CombatEvent.Kind.TERRAIN_HIT, -1)
	event.source = source
	event.cells = [cell]
	event.terrain = rock
	event.amount = mini(amount, left)
	events.append(event)
	gauges[cell] = left - event.amount
	if gauges[cell] > 0:
		return
	_change_terrain(cell, null, events)
	if shards == Vector2i.ZERO or rock.shard_damage == 0 or amount <= left * 2:
		return
	var burst: CombatEvent = CombatEvent.new(CombatEvent.Kind.SHARDS, -1)
	burst.source = source
	burst.cells = grid.cone(cell, shards, rock.shard_reach).filter(is_ground)
	events.append(burst)
	for i: int in entities.size():
		if entities[i].is_alive() and entities[i].cell in burst.cells:
			_damage(i, source, entities[i].stat(StatModifier.DAMAGE_TAKEN, rock.shard_damage), CombatEvent.Cause.SHARDS, events)


func _change_terrain(cell: Vector2i, data: TerrainData, events: Array[CombatEvent]) -> void:
	set_terrain(cell, data)
	var event: CombatEvent = CombatEvent.new(CombatEvent.Kind.TERRAIN, -1)
	event.cells = [cell]
	event.terrain = data
	events.append(event)


func _ignite(cell: Vector2i, events: Array[CombatEvent]) -> void:
	if not terrain.has(cell) or terrain[cell].burns_into == null:
		return
	_change_terrain(cell, terrain[cell].burns_into, events)
	var occupant: int = entity_at(cell)
	if occupant != -1:
		_add_status(occupant, -1, terrain[cell].entry_status, terrain[cell].entry_charges, events)


## Le feu gagne les cases voisines, puis s'use et laisse de la cendre.
func _resolve_terrain(events: Array[CombatEvent]) -> void:
	var fading: Array[Vector2i] = terrain.keys().filter(func(cell: Vector2i) -> bool: return terrain[cell].fades_into != null)
	for cell: Vector2i in fading:
		for neighbor: Vector2i in grid.neighbors(cell):
			_ignite(neighbor, events)
	for cell: Vector2i in fading:
		gauges[cell] -= 1
		if gauges[cell] <= 0:
			_change_terrain(cell, terrain[cell].fades_into, events)


## Avance case par case, pour que chaque terrain traversé agisse. Renvoie le nombre de cases parcourues.
func _travel(index: int, path: Array[Vector2i], kind: CombatEvent.Kind, source: int, events: Array[CombatEvent]) -> int:
	var entity: CombatEntity = entities[index]
	var steps: int = 0
	var leg: CombatEvent = CombatEvent.new(kind, index)
	leg.source = source
	leg.hidden = is_hidden(index)
	for cell: Vector2i in path:
		entity.cell = cell
		# Bouger de soi-même permet de se cacher de nouveau.
		if kind == CombatEvent.Kind.MOVE:
			entity.revealed = false
		leg.cells.append(cell)
		leg.hidden = leg.hidden and is_hidden(index)
		steps += 1
		var effects: Array[CombatEvent] = []
		_enter(index, kind == CombatEvent.Kind.PUSH, effects)
		if effects.is_empty():
			continue
		events.append(leg)
		events.append_array(effects)
		if not entity.is_alive():
			return steps
		leg = CombatEvent.new(kind, index)
		leg.source = source
		leg.hidden = is_hidden(index)
	if not leg.cells.is_empty():
		events.append(leg)
	return steps


func _enter(index: int, pushed: bool, events: Array[CombatEvent]) -> void:
	var entity: CombatEntity = entities[index]
	if entity.ash_steps > 0:
		entity.ash_steps -= 1
		tracks[entity.cell] = entity.is_player
	if not terrain.has(entity.cell):
		return
	var ground: TerrainData = terrain[entity.cell]
	if ground.tracks > 0:
		entity.ash_steps = ground.tracks
	var thorns: int = entity.stat(StatModifier.DAMAGE_TAKEN, ground.push_damage if pushed else ground.entry_damage)
	if ground.entry_damage > 0 and thorns > 0:
		_damage(index, -1, thorns, CombatEvent.Cause.THORNS, events)
	if ground.entry_charges > 0:
		_add_status(index, -1, ground.entry_status, ground.entry_charges, events)
	_heat_ground(index, events)


## Une entité en feu enflamme sa case, et l'eau éteint celle qui porte des brûlures.
func _heat_ground(index: int, events: Array[CombatEvent]) -> void:
	var entity: CombatEntity = entities[index]
	if not entity.is_alive() or not terrain.has(entity.cell):
		return
	if entity.on_fire:
		_ignite(entity.cell, events)
	if terrain[entity.cell].steam_radius == 0 or entity.burns() == 0:
		return
	var cell: Vector2i = entity.cell
	var left: int = gauges[cell]
	var evaporates: bool = entity.burns() > left
	gauges[cell] = maxi(0, left - entity.burns())
	entity.remove_burns(left)
	entity.on_fire = false
	if not evaporates and gauges[cell] > 0:
		return
	var event: CombatEvent = CombatEvent.new(CombatEvent.Kind.STEAM, -1)
	event.cells = grid.area(cell, terrain[cell].steam_radius).filter(is_ground)
	_change_terrain(cell, null, events)
	events.append(event)
	for steamy: Vector2i in event.cells:
		# Née pendant la phase ennemie, la vapeur dure aussi tout le tour du joueur.
		steam[steamy] = 2 if _enemy_phase else 1


func _reveal(index: int, events: Array[CombatEvent]) -> void:
	if is_hidden(index):
		events.append(CombatEvent.new(CombatEvent.Kind.REVEAL, index))
	entities[index].revealed = true


## Inflige tout de suite les brûlures de la cible, et en remplit la jauge du lanceur.
func _consume_burns(target: int, source: int, events: Array[CombatEvent]) -> void:
	for status: StatusData in entities[target].statuses.keys():
		if status.is_burn() and entities[target].is_alive():
			var charges: int = entities[target].statuses[status]
			entities[target].set_charges(status, 0)
			entities[source].gauge = mini(entities[source].gauge + charges, entities[source].gauge_max())
			_damage(target, source, charges * status.damage_per_charge, CombatEvent.Cause.STATUS, events, status)


## Retire les brûlures de la cible si elle en a assez pour exploser, et renvoie ce qu'elles ajoutent à l'explosion.
func _detonate(target: int, affinity: AffinityData) -> int:
	var charges: int = entities[target].burns()
	if affinity.detonates_above == 0 or charges <= affinity.detonates_above:
		return 0
	entities[target].remove_burns(charges)
	return charges


func _apply_affinity_statuses(target: int, source: int, hits: int, events: Array[CombatEvent]) -> void:
	for affinity: AffinityData in entities[source].affinities:
		if affinity.status == null or not affinity.status_on_hit or not entities[target].is_alive():
			continue
		_add_status(target, source, affinity.status, hits * affinity.power(entities[source].modifiers), events)


## États posés par l'arbre ou l'arme, en proportion des dégâts infligés.
func _apply_inflicted(target: int, source: int, skill: SkillData, dealt: int, events: Array[CombatEvent]) -> void:
	for modifier: StatModifier in entities[source].active_modifiers():
		if modifier.stat == StatModifier.INFLICT and modifier.applies_to(entities[source].attack_tags(skill)):
			_add_status(target, source, modifier.status, roundi(dealt * modifier.value / 100.0), events)


func _add_status(target: int, source: int, status: StatusData, charges: int, events: Array[CombatEvent]) -> void:
	if charges <= 0 or not entities[target].is_alive() or (status.becomes != null and entities[target].statuses.has(status.becomes)):
		return
	var event: CombatEvent = CombatEvent.new(CombatEvent.Kind.STATUS, target)
	event.source = source
	event.status = status
	event.amount = charges
	var total: int = entities[target].statuses.get(status, 0) + charges
	entities[target].statuses[status] = mini(total, status.max_charges) if status.max_charges > 0 else total
	events.append(event)
	if status.becomes_at > 0 and total >= status.becomes_at:
		entities[target].set_charges(status, 0)
		_add_status(target, source, status.becomes, 1, events)
	if status.is_burn():
		if not entities[target].on_fire and entities[target].burns() > status.ignites_above:
			entities[target].on_fire = true
			events.append(CombatEvent.new(CombatEvent.Kind.IGNITE, target))
		_heat_ground(target, events)


func _ignite_around_auras(events: Array[CombatEvent]) -> void:
	for affinity: AffinityData in player().affinities:
		if affinity.aura_radius > 0 and affinity.is_fire():
			for cell: Vector2i in grid.neighbors(player().cell):
				_ignite(cell, events)


## Un ennemi qui finit son tour près du héros subit ses auras.
func _resolve_auras(index: int, events: Array[CombatEvent]) -> void:
	for affinity: AffinityData in player().affinities:
		if affinity.aura_radius > 0 and grid.distance(player().cell, entities[index].cell) <= affinity.aura_radius:
			_add_status(index, PLAYER, affinity.status, affinity.power(player().modifiers), events)


## Touche tout le monde autour de l'impact, lanceur compris sauf si l'affinité l'épargne.
func _blast(center: Vector2i, source: int, affinity: AffinityData, bonus: int, events: Array[CombatEvent]) -> void:
	var cells: Array[Vector2i] = grid.area(center, affinity.blast_radius)
	_burst(cells, source, affinity.power(entities[source].modifiers) + bonus, affinity, events)
	_explode_steam(cells, source, affinity, events)


## Si les cases touchent un nuage de vapeur, il explose en entier.
func _explode_steam(cells: Array[Vector2i], source: int, affinity: AffinityData, events: Array[CombatEvent]) -> void:
	var cloud: Array[Vector2i] = cells.filter(func(cell: Vector2i) -> bool: return steam.has(cell))
	for cell: Vector2i in cloud:
		steam.erase(cell)
	var next: int = 0
	while next < cloud.size():
		for neighbor: Vector2i in grid.neighbors(cloud[next]):
			if steam.has(neighbor):
				steam.erase(neighbor)
				cloud.append(neighbor)
		next += 1
	if not cloud.is_empty():
		_burst(cloud, source, affinity.power(entities[source].modifiers), affinity, events)


func _burst(cells: Array[Vector2i], source: int, power: int, affinity: AffinityData, events: Array[CombatEvent]) -> void:
	var event: CombatEvent = CombatEvent.new(CombatEvent.Kind.BLAST, source)
	event.cells = cells.filter(is_ground)
	events.append(event)
	for i: int in entities.size():
		if entities[i].is_alive() and entities[i].cell in event.cells and not (i == source and affinity.blast_spares_caster):
			_damage(i, source, entities[i].stat(StatModifier.DAMAGE_TAKEN, power), CombatEvent.Cause.BLAST, events)
	for cell: Vector2i in cells:
		_strike_obstacle(cell, power, source, events)
		_ignite(cell, events)


func _resolve_statuses(index: int, events: Array[CombatEvent]) -> void:
	var entity: CombatEntity = entities[index]
	for status: StatusData in entity.statuses.keys():
		var amount: int = status.damage_per_charge * entity.statuses[status]
		if amount > 0 and entity.is_alive():
			_damage(index, -1, amount, CombatEvent.Cause.STATUS, events, status)
			entity.set_charges(status, entity.charges_after_damage(status))


## Renvoie les PV réellement perdus.
func _damage(target: int, source: int, amount: int, cause: CombatEvent.Cause, events: Array[CombatEvent],
		status: StatusData = null) -> int:
	_reveal(target, events)
	var event: CombatEvent = CombatEvent.new(CombatEvent.Kind.DAMAGE, target)
	event.source = source
	event.cause = cause
	event.status = status
	event.amount = mini(amount, entities[target].hp)
	entities[target].hp -= event.amount
	events.append(event)
	if not entities[target].is_alive():
		events.append(CombatEvent.new(CombatEvent.Kind.DEATH, target))
		_leave_corpse(target, events)
	return event.amount


func _push(target: int, source: int, skill: SkillData, direction: Vector2i, events: Array[CombatEvent]) -> void:
	var push: int = entities[source].skill_stat(skill, StatModifier.PUSH)
	var path: Array[Vector2i] = []
	for step: int in range(1, push + 1):
		if not is_free(entities[target].cell + direction * step):
			break
		path.append(entities[target].cell + direction * step)
	_travel(target, path, CombatEvent.Kind.PUSH, source, events)
	var impact: int = (push - path.size()) * entities[source].skill_stat(skill, StatModifier.COLLISION_DAMAGE)
	if impact > 0 and entities[target].is_alive():
		var wall: Vector2i = entities[target].cell + direction
		var blocker: int = entity_at(wall)
		_damage(target, source, impact, CombatEvent.Cause.COLLISION, events)
		_strike_obstacle(wall, impact, source, events)
		if blocker != -1:
			_damage(blocker, source, impact, CombatEvent.Cause.COLLISION, events)
