extends TestSuite
## Les cadavres, et les monstres qui s'en servent.

const HERO: EntityData = preload("res://data/entities/hero.tres")
const PROWLER: EntityData = preload("res://data/entities/prowler.tres")
const SCAVENGER: EntityData = preload("res://data/entities/scavenger.tres")
const GRAVEDIGGER: EntityData = preload("res://data/entities/gravedigger.tres")
const MINION: EntityData = preload("res://data/entities/minion.tres")


func _arena(at: Vector2i) -> CombatState:
	var state: CombatState = CombatState.new()
	state.grid = HexGrid.new(Vector2i(8, 8))
	state.entities.append(CombatEntity.new(HERO, at, true))
	return state


func _add(state: CombatState, data: EntityData, at: Vector2i) -> CombatEntity:
	state.entities.append(CombatEntity.new(data, at, false))
	return state.entities[-1]


## Un rôdeur mort sur la case.
func _kill_at(state: CombatState, cell: Vector2i) -> void:
	_add(state, PROWLER, cell)
	state._damage(state.entities.size() - 1, 0, 999, CombatEvent.Cause.HIT, [] as Array[CombatEvent])


func _kinds(events: Array[CombatEvent]) -> Array:
	return events.map(func(event: CombatEvent) -> CombatEvent.Kind: return event.kind)


func test_a_corpse_lasts_three_turns_and_blocks_nothing() -> void:
	var state: CombatState = _arena(Vector2i(2, 2))
	_kill_at(state, Vector2i(3, 2))
	_add(state, PROWLER, Vector2i(7, 7)).data = EntityData.new()
	check_eq(state.reachable_paths(0).has(Vector2i(3, 2)), true, "on marche dessus")
	var left: Array = []
	for _turn: int in 3:
		state.play_enemies()
		state.start_next_turn()
		left.append(state.corpses[Vector2i(3, 2)].turns if state.corpses.has(Vector2i(3, 2)) else 0)
	check_eq(left, [2, 1, 0])


func test_two_deaths_on_one_cell_leave_two_corpses() -> void:
	var state: CombatState = _arena(Vector2i(0, 0))
	_kill_at(state, Vector2i(4, 4))
	_kill_at(state, Vector2i(4, 4))
	check_eq(state.corpses.size(), 2)
	check_eq(state.corpses.keys().all(func(cell: Vector2i) -> bool: return state.grid.distance(cell, Vector2i(4, 4)) <= 1), true, "voisins")


func test_striking_a_corpse_destroys_it_unless_someone_stands_there() -> void:
	var state: CombatState = _arena(Vector2i(2, 2))
	_kill_at(state, Vector2i(3, 2))
	var guarded: CombatState = state.copy()
	_add(guarded, SCAVENGER, Vector2i(3, 2))
	var skill: SkillData = SkillData.new()
	check_eq(CombatEvent.Kind.CORPSE_GONE in _kinds(state.use_skill(0, skill, Vector2i.RIGHT)), true, "détruit")
	check_eq(state.corpses.size(), 0, "plus rien")
	guarded.use_skill(0, skill, Vector2i.RIGHT)
	check_eq(guarded.corpses.size(), 1, "protégé")


func test_scavenger_prefers_a_corpse_to_the_player() -> void:
	var state: CombatState = _arena(Vector2i(2, 2))
	var scavenger: CombatEntity = _add(state, SCAVENGER, Vector2i(3, 2))
	scavenger.hp = 1
	_kill_at(state, Vector2i(6, 2))
	state.play_enemies()
	check_eq([state.player().hp, scavenger.hp, state.corpses.size()], [HERO.max_hp, 1 + SCAVENGER.max_hp / 2, 0], "dévoré")
	state.play_enemies()
	check_eq(state.player().hp < HERO.max_hp, true, "puis il mord")


func test_gravedigger_raises_a_minion_that_waits_one_turn() -> void:
	var state: CombatState = _arena(Vector2i(2, 2))
	_add(state, GRAVEDIGGER, Vector2i(6, 2))
	_kill_at(state, Vector2i(3, 2))
	state.play_enemies()
	check_eq([state.entities.size(), state.entities[-1].data, state.entities[-1].cell], [4, MINION, Vector2i(3, 2)], "relevé")
	check_eq(state.player().hp, HERO.max_hp, "pas encore")
	state._damage(3, 0, 999, CombatEvent.Cause.HIT, [] as Array[CombatEvent])
	check_eq(state.corpses.size(), 0, "un sbire ne laisse rien")


func test_preview_copy_shares_no_corpse() -> void:
	var state: CombatState = _arena(Vector2i(2, 2))
	_kill_at(state, Vector2i(3, 2))
	state.copy().play_enemies()
	check_eq(state.corpses[Vector2i(3, 2)].turns, CombatState.CORPSE_TURNS)
