extends TestSuite
## Le terrain et les brûlures : herbes, flammes, cendre, rocher, eau, vapeur, ronces.

const BURNING: StatusData = preload("res://data/statuses/burning.tres")
const HERO: EntityData = preload("res://data/entities/hero.tres")
const PROWLER: EntityData = preload("res://data/entities/prowler.tres")
const SPITTER: EntityData = preload("res://data/entities/spitter.tres")
const ENCOUNTER: EncounterData = preload("res://data/encounters/reference.tres")
const HARVEST: SkillData = preload("res://data/skills/harvest.tres")


## Chiffres propres aux tests : régler l'équilibre des données ne doit pas les casser.
func _fighter(small: bool = false, tags: Array[StringName] = []) -> EntityData:
	var data: EntityData = EntityData.new()
	data.max_hp = 50
	data.max_ap = 6
	data.max_mp = 3
	data.small = small
	data.weapon = WeaponData.new()
	data.weapon.tags = tags
	return data


func _arena(player: EntityData = _fighter(), at: Vector2i = Vector2i(2, 2)) -> CombatState:
	var state: CombatState = CombatState.new()
	state.grid = HexGrid.new(Vector2i(8, 8))
	state.entities.append(CombatEntity.new(player, at, true))
	return state


func _add(state: CombatState, at: Vector2i, small: bool = false) -> CombatEntity:
	state.entities.append(CombatEntity.new(_fighter(small), at, false))
	return state.entities[-1]


func _skill(properties: Dictionary = {}) -> SkillData:
	var skill: SkillData = SkillData.new()
	for key: String in properties:
		skill.set(key, properties[key])
	return skill


func _flames() -> TerrainData:
	var flames: TerrainData = TerrainData.new()
	flames.gauge = 2
	flames.entry_status = BURNING
	flames.entry_charges = 10
	flames.fades_into = TerrainData.new()
	flames.fades_into.tracks = 2
	return flames


func _grass() -> TerrainData:
	var grass: TerrainData = TerrainData.new()
	grass.hides_small = true
	grass.burns_into = _flames()
	return grass


func _water(gauge: int) -> TerrainData:
	var water: TerrainData = TerrainData.new()
	water.gauge = gauge
	water.steam_radius = 1
	return water


func _rock() -> TerrainData:
	var rock: TerrainData = TerrainData.new()
	rock.blocks = true
	rock.gauge = 14
	rock.shard_damage = 9
	return rock


func _brambles() -> TerrainData:
	var brambles: TerrainData = TerrainData.new()
	brambles.entry_damage = 3
	brambles.push_damage = 7
	brambles.cut_by = &"slashing"
	return brambles


func _burn(state: CombatState, index: int, charges: int) -> Array[CombatEvent]:
	var events: Array[CombatEvent] = []
	state._add_status(index, -1, BURNING, charges, events)
	return events


func _fire(blast_radius: int = 0) -> AffinityData:
	var affinity: AffinityData = AffinityData.new()
	affinity.needs = {StatModifier.FAITH: 0}
	affinity.status = null if blast_radius > 0 else BURNING
	affinity.blast_radius = blast_radius
	affinity.detonates_above = 5
	affinity.gauge_max = 15
	return affinity


func test_burns_hurt_once_unless_on_fire() -> void:
	var state: CombatState = _arena()
	var singed: CombatEntity = _add(state, Vector2i(5, 5))
	var blazing: CombatEntity = _add(state, Vector2i(7, 7))
	_burn(state, 1, 5)
	_burn(state, 2, 10)
	var hp: Array = []
	for _turn: int in 5:
		state.play_enemies()
		state.start_next_turn()
		hp.append([singed.hp, blazing.hp])
	check_eq(hp, [[45, 40], [45, 35], [45, 33], [45, 32], [45, 32]])
	check_eq(blazing.on_fire, false, "éteint")


func test_enemy_burns_hurt_after_its_attack_and_player_burns_before() -> void:
	var state: CombatState = _arena()
	var enemy: CombatEntity = _add(state, Vector2i(3, 2))
	enemy.data.skills = [_skill({"ap_cost": 4})]
	_burn(state, 0, 2)
	_burn(state, 1, 50)
	var victims: Array = state.play_enemies().filter(func(event: CombatEvent) -> bool:
		return event.kind == CombatEvent.Kind.DAMAGE).map(func(event: CombatEvent) -> Array: return [event.entity, event.amount])
	check_eq(victims, [[0, 2], [0, 10], [1, 50]])


func test_grass_hides_only_the_small_and_moving_hides_again() -> void:
	var state: CombatState = _arena()
	for x: int in [4, 5, 6]:
		state.set_terrain(Vector2i(x, 2), _grass())
	_add(state, Vector2i(5, 2), true)
	_add(state, Vector2i(6, 2))
	check_eq([state.is_hidden(1), state.is_hidden(2)], [true, false], "petite et grande")
	check_eq(state.seen_by_player().entity_at(Vector2i(5, 2)), -1, "vue du joueur")
	var events: Array[CombatEvent] = state.use_skill(0, _skill({"reach": 5}), Vector2i.RIGHT)
	check_eq(events.any(func(event: CombatEvent) -> bool: return event.kind == CombatEvent.Kind.REVEAL), true, "touchée")
	check_eq(state.is_hidden(1), false, "découverte")
	state.move(1, Vector2i(4, 2))
	check_eq(state.is_hidden(1), true, "recachée")


func test_bumping_into_a_hidden_enemy_stops_the_move() -> void:
	var state: CombatState = _arena()
	state.set_terrain(Vector2i(4, 2), _grass())
	_add(state, Vector2i(4, 2), true)
	state.move(0, Vector2i(4, 2))
	check_eq([state.player().cell, state.player().mp, state.is_hidden(1)], [Vector2i(3, 2), 2, false])


func test_fire_burns_grass_spreads_and_leaves_ash() -> void:
	var state: CombatState = _arena()
	state.player().affinities = [_fire()]
	state.set_terrain(Vector2i(3, 2), _grass())
	state.set_terrain(Vector2i(4, 2), _grass())
	var enemy: CombatEntity = _add(state, Vector2i(3, 2), true)
	state.use_skill(0, _skill({"power_ratio": 0.0}), Vector2i.RIGHT)
	check_eq([enemy.burns(), enemy.on_fire], [10, true], "sur la case")
	check_eq(state.terrain[Vector2i(4, 2)].hides_small, true, "pas encore gagnée")
	state.play_enemies()
	check_eq(state.is_hazard(Vector2i(4, 2)), true, "propagation")
	state.play_enemies()
	check_eq([state.terrain[Vector2i(3, 2)].tracks, state.is_hazard(Vector2i(4, 2))], [2, true], "cendre, puis la voisine")


func test_burning_entity_sets_fire_to_the_grass_it_enters() -> void:
	var state: CombatState = _arena()
	state.set_terrain(Vector2i(3, 2), _grass())
	_burn(state, 0, 5)
	var warm: CombatState = state.copy()
	warm.move(0, Vector2i(3, 2))
	check_eq(warm.player().burns(), 5, "cinq brûlures ne suffisent pas")
	_burn(state, 0, 1)
	state.move(0, Vector2i(3, 2))
	check_eq(state.player().burns(), 16, "embrasée")


func test_ash_leaves_tracks_on_two_cells() -> void:
	var state: CombatState = _arena()
	state.set_terrain(Vector2i(4, 4), _flames().fades_into)
	var enemy: CombatEntity = _add(state, Vector2i(3, 4))
	enemy.data.max_mp = 4
	enemy.refill()
	state.move(1, Vector2i(7, 4))
	check_eq(state.tracks.keys(), [Vector2i(5, 4), Vector2i(6, 4)])
	state.start_next_turn()
	check_eq(state.tracks.size(), 2, "visibles pendant le tour du joueur")
	state.play_enemies()
	check_eq(state.tracks.size(), 0, "effacées")


func test_rock_wears_out_and_shatters_under_a_strong_blunt_hit() -> void:
	for tag: StringName in [&"bludgeoning", &"slashing"]:
		var state: CombatState = _arena(_fighter(false, [tag]))
		state.set_terrain(Vector2i(3, 2), _rock())
		var behind: CombatEntity = _add(state, Vector2i(5, 2))
		var beside: CombatEntity = _add(state, Vector2i(3, 3))
		state.use_skill(0, _skill({"reach": 4, "piercing": true}), Vector2i.RIGHT)
		check_eq([state.gauges[Vector2i(3, 2)], behind.hp], [4, 50], "%s : bloque" % tag)
		state.use_skill(0, _skill(), Vector2i.RIGHT)
		check_eq(state.is_free(Vector2i(3, 2)), true, "%s : cassé" % tag)
		check_eq([behind.hp, beside.hp], [41 if tag == &"bludgeoning" else 50, 50], "%s : éclats" % tag)


func test_cone_opens_away_from_its_apex() -> void:
	var grid: HexGrid = HexGrid.new(Vector2i(8, 8))
	for direction: Vector2i in grid.directions():
		var cone: Array[Vector2i] = grid.cone(Vector2i(4, 4), direction, 2)
		check_eq(cone.size(), 4, "taille")
		check_eq(cone.all(func(cell: Vector2i) -> bool:
			return grid.distance(Vector2i(4, 4) - direction, cell) == grid.distance(Vector2i(4, 4), cell) + 1), true, "s'éloigne")
		check_eq(grid.direction_towards(Vector2i(4, 4), Vector2i(4, 4) + direction * 2), direction, "direction")


func test_water_drains_until_it_turns_to_steam() -> void:
	var state: CombatState = _arena()
	state.set_terrain(Vector2i(3, 2), _water(8))
	var other: CombatState = state.copy()
	_burn(state, 0, 6)
	state.move(0, Vector2i(3, 2))
	check_eq([state.player().burns(), state.player().on_fire, state.gauges[Vector2i(3, 2)]], [0, false, 2], "absorbées")
	check_eq(state.steam.size(), 0, "pas de vapeur")
	_burn(other, 0, 10)
	other.move(0, Vector2i(3, 2))
	check_eq([other.player().burns(), other.player().on_fire, other.steam.size()], [2, false, 7], "évaporée")
	check_eq(other.terrain.has(Vector2i(3, 2)), false, "à sec")


func test_steam_blinds_the_enemies_for_one_turn() -> void:
	var state: CombatState = _arena(HERO)
	state.entities.append(CombatEntity.new(PROWLER, Vector2i(3, 2), false))
	state.entities.append(CombatEntity.new(SPITTER, Vector2i(6, 2), false))
	state.set_terrain(Vector2i(2, 2), _water(1))
	_burn(state, 0, 2)
	check_eq(state.is_hidden(0), true, "dans la vapeur")
	state.player().statuses.clear()
	state.play_enemies()
	check_eq(state.player().hp, HERO.max_hp, "ni mordu, ni visé")
	state.start_next_turn()
	check_eq(state.is_hidden(0), false, "dissipée")


func test_brambles_hurt_more_when_pushed_and_yield_to_a_blade() -> void:
	var state: CombatState = _arena(_fighter(false, [&"slashing"]))
	state.set_terrain(Vector2i(4, 2), _brambles())
	state.set_terrain(Vector2i(2, 3), _brambles())
	var enemy: CombatEntity = _add(state, Vector2i(3, 2))
	state.use_skill(0, _skill({"power_ratio": 0.0, "push": 2}), Vector2i.RIGHT)
	check_eq([enemy.hp, enemy.cell], [43, Vector2i(5, 2)], "poussé")
	state.use_skill(0, _skill(), Vector2i(0, 1))
	check_eq(state.terrain.has(Vector2i(2, 3)), false, "coupées")
	state.move(0, Vector2i(4, 2))
	check_eq(state.player().hp, 47, "entré")


func test_paths_avoid_hazards_when_they_can() -> void:
	var state: CombatState = _arena()
	state.set_terrain(Vector2i(3, 3), _brambles())
	var paths: Dictionary[Vector2i, Array] = state.reachable_paths(0)
	check_eq(Vector2i(3, 3) in paths[Vector2i(4, 3)], false, "détour")
	check_eq(paths.has(Vector2i(3, 3)), true, "accessible quand même")


func test_fervor_detonates_burns_and_steam() -> void:
	var state: CombatState = _arena()
	state.player().affinities = [_fire(1)]
	var target: CombatEntity = _add(state, Vector2i(4, 2))
	var near: CombatEntity = _add(state, Vector2i(5, 2))
	_burn(state, 1, 10)
	state.use_skill(0, _skill({"reach": 2, "power_ratio": 0.0}), Vector2i.RIGHT)
	check_eq([target.hp, near.hp, target.burns()], [40, 40, 0], "brûlures")
	state.steam = {Vector2i(5, 3): 1, Vector2i(6, 3): 1, Vector2i(0, 7): 1}
	state.use_skill(0, _skill({"reach": 2, "power_ratio": 0.0}), Vector2i.RIGHT)
	check_eq(state.steam.keys(), [Vector2i(0, 7)], "nuage touché, en entier")


func test_radiance_consumes_burns_to_fill_its_gauge() -> void:
	var state: CombatState = _arena()
	state.player().affinities = [_fire()]
	var enemy: CombatEntity = _add(state, Vector2i(4, 2))
	_burn(state, 1, 10)
	var ultimate: SkillData = _skill({"gauge_cost": 15})
	state.use_skill(0, HARVEST, Vector2i.ZERO)
	check_eq([enemy.hp, enemy.burns(), state.player().gauge], [40, 0, 10], "consumées")
	check_eq(state.can_pay(0, ultimate), false, "pas encore")
	_burn(state, 1, 10)
	state.use_skill(0, HARVEST, Vector2i.ZERO)
	check_eq([state.player().gauge, state.copy().can_pay(0, ultimate)], [15, true], "pleine")
	state.use_skill(0, ultimate, Vector2i.RIGHT)
	check_eq(state.player().gauge, 0, "dépensée")


func test_monster_power_scales_everything_at_once() -> void:
	var figures: Array = [50, 100, 200].map(func(power: int) -> Array:
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = 3
		var settings: FightSettings = FightSettings.new()
		settings.monster_power = power
		var state: CombatState = EncounterBuilder.build(ENCOUNTER, rng, null, settings)
		var index: int = state.entities.find_custom(func(entity: CombatEntity) -> bool: return entity.data == PROWLER)
		var prowler: CombatEntity = state.entities[index]
		return [prowler.max_hp(), state.hit_damage(prowler, prowler.skills[0]), prowler.max_mp(), state.attacks_per_turn(index, prowler.skills[0]), state.player().max_hp()])
	check_eq(figures, [[9, 2, 2, 1, HERO.max_hp], [17, 4, 3, 1, HERO.max_hp], [34, 8, 6, 2, HERO.max_hp]])


func test_preview_copy_shares_no_terrain() -> void:
	var state: CombatState = _arena()
	state.set_terrain(Vector2i(3, 2), _rock())
	state.copy().use_skill(0, _skill(), Vector2i.RIGHT)
	check_eq(state.gauges[Vector2i(3, 2)], 14)


func test_boxed_in_monster_crosses_thorns_rather_than_wait() -> void:
	var state: CombatState = _arena(HERO, Vector2i(0, 0))
	var golem: CombatEntity = CombatEntity.new(load("res://data/entities/golem.tres"), Vector2i(6, 6), false)
	state.entities.append(golem)
	for cell: Vector2i in state.grid.neighbors(golem.cell):
		state.set_terrain(cell, load("res://data/terrain/brambles.tres"))
	for _turn: int in 2:
		state.play_enemies()
	check_eq(state.grid.distance(golem.cell, state.player().cell) < 5, true, "il avance")
