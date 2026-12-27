extends TestSuite

const HERO: EntityData = preload("res://data/entities/hero.tres")
const PROWLER: EntityData = preload("res://data/entities/prowler.tres")
const GOLEM: EntityData = preload("res://data/entities/golem.tres")
const SPITTER: EntityData = preload("res://data/entities/spitter.tres")
const ENCOUNTER: EncounterData = preload("res://data/encounters/first_fight.tres")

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
	state.grid = SquareGrid.new(Vector2i(8, 8))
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
	state.obstacles = [Vector2i(4, 0)]
	var enemies: Array[CombatEntity] = []
	for x: int in [1, 3, 5]:
		enemies.append(_add(state, _fighter(50, skill), Vector2i(x, 0)))
	state.use_skill(0, skill, Vector2i.RIGHT)
	check_eq(enemies.map(func(enemy: CombatEntity) -> int: return enemy.hp), [40, 40, 50])


func test_pushed_enemy_carries_its_announced_attack() -> void:
	var state: CombatState = _arena(HERO, Vector2i(0, 0))
	var spitter: CombatEntity = _add(state, SPITTER, Vector2i(3, 0))
	var golem: CombatEntity = _add(state, GOLEM, Vector2i(0, 3))
	spitter.intent = SPITTER.skills[0]
	spitter.intent_direction = Vector2i.LEFT
	spitter.cell = Vector2i(3, 3)
	state.resolve_intents()
	check_eq(state.player().hp, HERO.max_hp, "joueur épargné")
	check_eq(golem.hp < GOLEM.max_hp, true, "golem touché")


func test_prowler_chases_the_player_unless_blocked() -> void:
	var state: CombatState = _arena(HERO, Vector2i(0, 0))
	var prowler: CombatEntity = _add(state, PROWLER, Vector2i(4, 0))
	state.plan_enemies()
	var blocked: CombatState = state.copy()
	blocked.obstacles = [Vector2i(1, 0), Vector2i(0, 1)]
	state.resolve_intents()
	check_eq(state.player().hp < HERO.max_hp, true, "mordu")
	check_eq(state.grid.distance(prowler.cell, Vector2i.ZERO), 1, "au contact")
	blocked.resolve_intents()
	check_eq(blocked.player().hp, HERO.max_hp, "bloqué")


func test_spitter_keeps_its_distance_and_aims_at_the_player() -> void:
	var state: CombatState = _arena(HERO, Vector2i(3, 0))
	var spitter: CombatEntity = _add(state, SPITTER, Vector2i(3, 2))
	state.plan_enemies()
	check_eq(state.grid.distance(spitter.cell, state.player().cell) >= 4, true, "distance")
	check_eq(spitter.intent != null, true, "annonce")
	state.resolve_intents()
	check_eq(state.player().hp < HERO.max_hp, true, "touché s'il ne bouge pas")


func test_preview_copy_leaves_the_fight_untouched() -> void:
	var state: CombatState = _arena(HERO, Vector2i(3, 3))
	var enemy: CombatEntity = _add(state, PROWLER, Vector2i(4, 3))
	state.copy().use_skill(0, HERO.skills[0], Vector2i.RIGHT)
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
		var first: CombatState = _build(HexGrid.new(ENCOUNTER.board_size), fight_seed)
		var second: CombatState = _build(HexGrid.new(ENCOUNTER.board_size), fight_seed)
		check_eq(_layout(first), _layout(second), "graine %d" % fight_seed)
		check_eq(_layout(first).size(), ENCOUNTER.obstacle_count + ENCOUNTER.enemies.size() + 1, "taille")


func test_both_grids_share_terrain_and_player_start() -> void:
	for fight_seed: int in range(1, 30):
		var square: CombatState = _build(SquareGrid.new(ENCOUNTER.board_size), fight_seed)
		var hex: CombatState = _build(HexGrid.new(ENCOUNTER.board_size), fight_seed)
		check_eq(square.obstacles, hex.obstacles, "obstacles %d" % fight_seed)
		check_eq(square.player().cell, hex.player().cell, "départ %d" % fight_seed)


func _build(grid: TacticalGrid, fight_seed: int) -> CombatState:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = fight_seed
	return EncounterBuilder.build(ENCOUNTER, grid, rng)


func _layout(state: CombatState) -> Array:
	return state.obstacles + state.entities.map(func(entity: CombatEntity) -> Vector2i: return entity.cell)
