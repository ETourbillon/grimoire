extends TestSuite
## L'attaque unique du héros : ses mutations, ses formes et la puissance qu'elle partage.

const CATALOG: BuildCatalog = preload("res://data/build_catalog.tres")
const HERO: EntityData = preload("res://data/entities/hero.tres")


func _arm(names: Array[String], level: int = 0) -> Arm:
	return Arm.of(HERO, _build(names, level))


func _build(names: Array[String], level: int = 0) -> CharacterBuild:
	var build: CharacterBuild = CharacterBuild.new(CATALOG)
	build.level = level
	for id: String in names:
		build.mutate(load("res://data/mutations/%s.tres" % id))
	return build


## [dégâts, coups, portée, zone, recul, PA]
func _figures(arm: Arm) -> Array:
	return [arm.hit, arm.hits, arm.reach, arm.zone, arm.push, arm.cost]


## Valeurs calculées par la page « Consommer ou grandir », dont ces règles viennent.
func test_figures_match_the_prototype_page() -> void:
	check_eq(_figures(_arm([])), [10, 1, 1, 1, 0, 2], "départ")
	check_eq(_figures(_arm(["slash"])), [5, 2, 1, 2, 0, 2], "tranche")
	check_eq(_figures(_arm(["slash", "claws", "frenzy"], 3)), [3, 6, 1, 1, 0, 2], "griffes")
	check_eq(_figures(_arm(["impact", "mountain_fist"], 2)), [32, 1, 1, 1, 2, 3], "poing")
	check_eq(_figures(_arm(["raw_nerve", "raw_nerve"])), [6, 1, 1, 1, 0, 1], "coût plancher")


func test_penalties_below_the_floor_cost_power() -> void:
	check_eq(_figures(_arm(["tentacle"])), [9, 1, 3, 1, 0, 2], "un coup de dette : 8,5")
	check_eq(_arm(["tentacle", "eye_at_arms_end"]).hit, 7, "deux dettes")


func test_last_form_wins_but_every_form_stays_available() -> void:
	var build: CharacterBuild = _build(["drill", "slash"])
	check_eq(build.forms(), [SkillData.Form.LINE, SkillData.Form.ARC] as Array[SkillData.Form], "formes")
	check_eq(build.form, SkillData.Form.ARC, "la dernière")


func test_zones_grow_with_their_form() -> void:
	var grid: HexGrid = HexGrid.new(Vector2i(20, 20))
	var from: Vector2i = Vector2i(10, 10)
	for direction: Vector2i in grid.directions():
		check_eq(grid.zone(from, from + direction, SkillData.Form.LINE, 3),
			[from + direction, from + direction * 2, from + direction * 3] as Array[Vector2i], "ligne")
		var arc: Array[Vector2i] = grid.zone(from, from + direction * 2, SkillData.Form.ARC, 2)
		check_eq([arc.size(), arc[0]], [3, from + direction * 2], "arc")
		check_eq(arc.all(func(cell: Vector2i) -> bool: return grid.distance(from, cell) == 2 and grid.distance(arc[0], cell) <= 1), true, "arc contigu")
		check_eq(grid.zone(from, from + direction, SkillData.Form.DISC, 3).size(), 6, "cercle, sans le lanceur")
	check_eq(grid.zone(from, from + Vector2i(1, 0), SkillData.Form.ARC, 9).size(), 6, "tour complet")
	for cell: Vector2i in grid.area(from, 4):
		if cell != from:
			var line: Array[Vector2i] = grid.zone(from, cell, SkillData.Form.LINE, 3)
			check_eq(line.map(func(step: Vector2i) -> int: return grid.distance(from, step)),
				range(grid.distance(from, cell), grid.distance(from, cell) + 3), "ligne oblique %s" % cell)


func test_strike_ignores_obstacles_in_its_way() -> void:
	var state: CombatState = CombatState.new()
	state.grid = HexGrid.new(Vector2i(8, 8))
	state.entities.append(CombatEntity.new(HERO, Vector2i(2, 2), true, _build(["reach"])))
	state.entities.append(CombatEntity.new(load("res://data/entities/golem.tres"), Vector2i(5, 2), false))
	state.set_terrain(Vector2i(3, 2), load("res://data/terrain/rock.tres"))
	state.use_skill(0, HERO.skills[0], Vector2i(3, 0))
	check_eq(state.entities[1].hp, 17)
