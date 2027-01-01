extends TestSuite
## Les cartes tirées au hasard, à tous les réglages.

const ENCOUNTER: EncounterData = preload("res://data/encounters/reference.tres")


func _settings(size: int, enemies: int, terrain: int) -> FightSettings:
	var settings: FightSettings = FightSettings.new()
	settings.map_size = size
	settings.enemy_density = enemies
	settings.terrain_density = terrain
	return settings


func _build(settings: FightSettings, fight_seed: int) -> CombatState:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = fight_seed
	return EncounterBuilder.build(ENCOUNTER, rng, null, settings)


## Les réglages extrêmes donnent toujours une carte, et on peut y marcher partout.
func test_every_setting_gives_a_playable_map() -> void:
	for size: int in [FightSettings.SIZE_MIN, FightSettings.SIZE_MAX]:
		for enemies: int in [FightSettings.ENEMIES_MIN, FightSettings.ENEMIES_MAX]:
			for terrain: int in [FightSettings.TERRAIN_MIN, FightSettings.TERRAIN_MAX]:
				var settings: FightSettings = _settings(size, enemies, terrain)
				for fight_seed: int in range(1, 6):
					var state: CombatState = _build(settings, fight_seed)
					var label: String = "%d, %d %%, %d %%, graine %d" % [size, enemies, terrain, fight_seed]
					check_eq(state.entities.size(), settings.enemy_count(ENCOUNTER, ENCOUNTER.enemies.size()) + 1, "ennemis " + label)
					check_eq(state.grid.cells().size(), size * size, "cases " + label)
					var ground: int = state.grid.cells().filter(state.is_ground).size()
					check_eq(state.walking_distances(state.player().cell).size(), ground, "accès " + label)


func test_densities_follow_the_size_of_the_map() -> void:
	check_eq(_settings(8, 100, 100).enemy_count(ENCOUNTER, ENCOUNTER.enemies.size()), ENCOUNTER.enemies.size(), "référence")
	check_eq(_settings(16, 100, 100).enemy_count(ENCOUNTER, ENCOUNTER.enemies.size()), ENCOUNTER.enemies.size() * 4, "deux fois plus large")
	check_eq(_settings(8, 25, 100).enemy_count(ENCOUNTER, 1) >= 1, true, "au moins un ennemi")
	check_eq(_build(_settings(12, 50, 0), 1).terrain.size(), 0, "sans décor")
	var covered: Array = [50, 100, 200].map(func(density: int) -> int: return _build(_settings(16, 50, density), 1).terrain.size())
	check_eq(covered[0] < covered[1] and covered[1] < covered[2], true, "décor de plus en plus dense %s" % [covered])


func test_every_kind_of_enemy_is_drawn_before_any_repeats_too_much() -> void:
	var state: CombatState = _build(_settings(16, 100, 100), 1)
	for enemy: EntityData in ENCOUNTER.enemies:
		check_eq(state.entities.filter(func(entity: CombatEntity) -> bool: return entity.data == enemy).size(),
			ENCOUNTER.enemies.count(enemy) * 4, enemy.display_name)
