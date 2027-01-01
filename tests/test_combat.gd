extends TestSuite

const HERO: EntityData = preload("res://data/entities/hero.tres")
const PROWLER: EntityData = preload("res://data/entities/prowler.tres")
const GOLEM: EntityData = preload("res://data/entities/golem.tres")
const SPITTER: EntityData = preload("res://data/entities/spitter.tres")
const IMPALER: EntityData = preload("res://data/entities/impaler.tres")
const ROCK: TerrainData = preload("res://data/terrain/rock.tres")
const ENCOUNTER: EncounterData = preload("res://data/encounters/reference.tres")

var _arena_mods: Array[StatModifier] = []


## Chiffres propres aux tests : régler l'équilibre des données ne doit pas les casser.
func _fighter(hp: int, skill: SkillData, power: int = 10) -> EntityData:
	var data: EntityData = EntityData.new()
	data.max_hp = hp
	data.max_ap = 6
	data.max_mp = 3
	data.weapon = WeaponData.new()
	data.weapon.power = power
	data.skills = [skill]
	data.modifiers = _arena_mods
	return data


func _skill(properties: Dictionary = {}) -> SkillData:
	var skill: SkillData = SkillData.new()
	for key: String in properties:
		skill.set(key, properties[key])
	return skill


func _arena(player: EntityData, at: Vector2i) -> CombatState:
	var state: CombatState = CombatState.new()
	state.grid = HexGrid.new(Vector2i(8, 8))
	state.entities.append(CombatEntity.new(player, at, true))
	return state


func _add(state: CombatState, data: EntityData, at: Vector2i) -> CombatEntity:
	var entity: CombatEntity = CombatEntity.new(data, at, false)
	state.entities.append(entity)
	return entity


func test_skill_spends_points_and_is_refused_when_too_expensive() -> void:
	var skill: SkillData = _skill({"ap_cost": 4, "mp_cost": 1})
	var state: CombatState = _arena(_fighter(20, skill), Vector2i(0, 0))
	var enemy: CombatEntity = _add(state, _fighter(50, skill), Vector2i(1, 0))
	state.use_skill(0, skill, Vector2i.RIGHT)
	check_eq(enemy.hp, 40, "dégâts")
	check_eq([state.player().ap, state.player().mp], [2, 2], "points")
	check_eq(state.use_skill(0, skill, Vector2i.RIGHT).size(), 0, "refus")
	check_eq(enemy.hp, 40, "sans effet")


func test_armor_reduces_every_hit_of_a_flurry() -> void:
	var armor: StatModifier = StatModifier.new()
	armor.stat = StatModifier.DAMAGE_TAKEN
	armor.value = -4
	var skill: SkillData = _skill({"power_ratio": 0.6, "hits": 3})
	var state: CombatState = _arena(_fighter(20, skill), Vector2i(0, 0))
	_arena_mods = [armor]
	var enemy: CombatEntity = _add(state, _fighter(50, skill), Vector2i(1, 0))
	_arena_mods = []
	state.use_skill(0, skill, Vector2i.RIGHT)
	check_eq(enemy.hp, 44)


func test_modifiers_need_their_tags_and_stack() -> void:
	var flat: StatModifier = StatModifier.new()
	flat.value = 5
	var percent: StatModifier = StatModifier.new()
	percent.kind = StatModifier.Kind.PERCENT
	percent.value = 100
	percent.required_tags = [&"sword"]
	check_eq(StatModifier.resolve(10, StatModifier.DAMAGE_DEALT, [flat, percent], [&"sword"]), 30.0, "avec tag")
	check_eq(StatModifier.resolve(10, StatModifier.DAMAGE_DEALT, [flat, percent], []), 15.0, "sans tag")


func test_push_moves_the_target_until_it_hits_something() -> void:
	var skill: SkillData = _skill({"push": 2, "collision_damage": 5, "power_ratio": 0.0})
	var state: CombatState = _arena(_fighter(20, skill), Vector2i(3, 3))
	var pushed: CombatEntity = _add(state, _fighter(50, skill), Vector2i(4, 3))
	var bystander: CombatEntity = _add(state, _fighter(50, skill), Vector2i(6, 3))
	state.use_skill(0, skill, Vector2i.RIGHT)
	check_eq(pushed.cell, Vector2i(5, 3), "case")
	check_eq([pushed.hp, bystander.hp], [45, 45], "choc")


func test_piercing_line_stops_only_at_obstacles() -> void:
	var skill: SkillData = _skill({"reach": 5, "piercing": true})
	var state: CombatState = _arena(_fighter(20, skill), Vector2i(0, 0))
	state.set_terrain(Vector2i(4, 0), ROCK)
	var enemies: Array[CombatEntity] = []
	for x: int in [1, 3, 5]:
		enemies.append(_add(state, _fighter(50, skill), Vector2i(x, 0)))
	state.use_skill(0, skill, Vector2i.RIGHT)
	check_eq(enemies.map(func(enemy: CombatEntity) -> int: return enemy.hp), [40, 40, 50])


func test_prowler_chases_the_player_and_bites_in_one_turn() -> void:
	var state: CombatState = _arena(HERO, Vector2i(0, 0))
	var prowler: CombatEntity = _add(state, PROWLER, Vector2i(4, 0))
	var blocked: CombatState = state.copy()
	for cell: Vector2i in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
		blocked.set_terrain(cell, ROCK)
	state.play_enemies()
	check_eq(state.player().hp < HERO.max_hp, true, "mordu")
	check_eq(state.grid.distance(prowler.cell, Vector2i.ZERO), 1, "au contact")
	blocked.play_enemies()
	check_eq(blocked.player().hp, HERO.max_hp, "bloqué")


func test_spitter_strikes_from_as_far_as_it_can() -> void:
	var state: CombatState = _arena(HERO, Vector2i(3, 0))
	var spitter: CombatEntity = _add(state, SPITTER, Vector2i(3, 2))
	state.play_enemies()
	check_eq(state.grid.distance(spitter.cell, state.player().cell), 4, "distance")
	check_eq(state.player().hp < HERO.max_hp, true, "touché")


## Le joueur apprend la portée d'un monstre en l'étudiant : elle doit dire vrai.
func test_threatened_cells_are_exactly_where_the_player_gets_hit() -> void:
	for data: EntityData in [PROWLER, GOLEM, SPITTER, IMPALER]:
		var state: CombatState = _arena(HERO, Vector2i(0, 7))
		_add(state, data, Vector2i(4, 2))
		state.set_terrain(Vector2i(4, 4), ROCK)
		var threatened: Array[Vector2i] = CombatAi.threatened_cells(state, 1)
		for cell: Vector2i in state.grid.cells():
			if not state.is_free(cell):
				continue
			var trial: CombatState = state.copy()
			trial.player().cell = cell
			trial.play_enemies()
			check_eq(trial.player().hp < HERO.max_hp, cell in threatened, "%s, case %s" % [data.display_name, cell])


func test_preview_copy_leaves_the_fight_untouched() -> void:
	var state: CombatState = _arena(HERO, Vector2i(3, 3))
	var enemy: CombatEntity = _add(state, PROWLER, Vector2i(4, 3))
	state.copy().use_skill(0, _skill(), Vector2i.RIGHT)
	check_eq([enemy.hp, state.player().ap], [PROWLER.max_hp, HERO.max_ap])


func test_outcome() -> void:
	var state: CombatState = _arena(HERO, Vector2i(0, 0))
	var enemy: CombatEntity = _add(state, PROWLER, Vector2i(5, 5))
	check_eq(state.outcome(), CombatState.Outcome.ONGOING)
	enemy.hp = 0
	check_eq(state.outcome(), CombatState.Outcome.VICTORY)
	state.player().hp = 0
	check_eq(state.outcome(), CombatState.Outcome.DEFEAT)


func test_same_seed_gives_the_same_fight() -> void:
	for fight_seed: int in range(1, 30):
		var first: CombatState = _build(fight_seed)
		var second: CombatState = _build(fight_seed)
		check_eq(_layout(first), _layout(second), "graine %d" % fight_seed)
		check_eq(first.entities.size(), ENCOUNTER.enemies.size() + 1, "taille")


func _build(fight_seed: int) -> CombatState:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = fight_seed
	return EncounterBuilder.build(ENCOUNTER, rng)


func _layout(state: CombatState) -> Array:
	return [state.terrain, state.gauges] + state.entities.map(func(entity: CombatEntity) -> Vector2i: return entity.cell)
