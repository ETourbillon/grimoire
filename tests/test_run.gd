extends TestSuite
## La run : rencontres, expérience, consommation et sauvegarde.

const DATA: RunData = preload("res://data/run.tres")


func _run(run_seed: int = 1) -> RunState:
	return RunState.new(DATA, run_seed)


## Tue tous les ennemis, sans rien absorber.
func _slaughter(run: RunState) -> Array[CombatEvent]:
	var events: Array[CombatEvent] = []
	for i: int in range(1, run.combat.entities.size()):
		run.combat._damage(i, 0, 9999, CombatEvent.Cause.HIT, events)
	return events


func test_offers_follow_the_stage() -> void:
	for run_seed: int in range(1, 20):
		var run: RunState = _run(run_seed)
		for stage: int in DATA.fights:
			var label: String = "graine %d, combat %d" % [run_seed, stage + 1]
			check_eq(run.offers.map(func(group: Array) -> int: return group.size()), [0, 0].map(func(_i: int) -> int:
				return mini(5, 2 + (stage + 1) / 2)), "taille " + label)
			check_eq(run.offers[0][0].data == run.offers[1][0].data, false, "deux meneurs " + label)
			var elites: int = 0
			for group: Array in run.offers:
				elites += group.filter(func(foe: Foe) -> bool: return foe.elite).size()
			check_eq(elites, 0 if stage < 2 else 1 if stage < 7 else 4, "élites " + label)
			run.begin(0)
			run.absorb(_slaughter(run))
			run.leave_fight()
		check_eq([run.phase, run.won], [RunState.Phase.OVER, true], "gagnée")


func test_corpses_give_experience_unless_consumed() -> void:
	var run: RunState = _run()
	run.begin(0)
	var total: int = run.offers[0].reduce(func(sum: int, foe: Foe) -> int: return sum + foe.experience(), 0)
	run.absorb(_slaughter(run))
	check_eq(run.experience, 0, "pas encore")
	var cell: Vector2i = run.combat.corpses.keys()[0]
	var worth: int = run.combat.entities[run.combat.corpses[cell].entity].experience()
	run.combat.player().cell = cell
	run.absorb(run.combat.consume(cell))
	check_eq([run.phase, run.options.size(), run.experience_lost], [RunState.Phase.MUTATION, 3, worth], "à choisir")
	check_eq(run.options[0].rank, MutationData.Rank.ROOT, "la racine d'abord")
	check_eq(run.build.flesh, 2, "chair")
	run.mutate(run.options[0])
	check_eq(run.is_fight_over(), true, "fini")
	run.leave_fight()
	check_eq(run.experience + (5 if run.build.level > 0 else 0), total - worth, "le reste")
	check_eq([run.stage, run.phase], [1, RunState.Phase.MAP], "suite")


func test_leveling_strengthens_the_hero_mid_fight() -> void:
	var run: RunState = _run()
	run.begin(0)
	var hero: CombatEntity = run.combat.player()
	hero.hp -= 10
	run._gain(5 + 6 + 1)
	check_eq([run.build.level, run.experience, run.build.points_left()], [2, 1, 2], "niveaux")
	check_eq(CombatState.hit_damage(hero, hero.skills[0]), 14, "puissance")
	run.invest(load("res://data/tree/morning_prayer.tres"))
	check_eq([hero.hp, hero.max_hp()], [38, 48], "les PV suivent")


func test_monsters_grow_and_elites_more_so() -> void:
	var run: RunState = _run()
	run.stage = 7
	run._draw_offers()
	run.begin(0)
	for entity: CombatEntity in run.combat.entities.slice(1):
		check_eq(entity.max_hp(), roundi(entity.data.max_hp * (roundi(310 * 1.7) if entity.elite else 310) / 100.0), entity.label())


func test_saved_run_resumes_identically() -> void:
	var run: RunState = _run(7)
	run.begin(0)
	run.absorb(_slaughter(run))
	var cell: Vector2i = run.combat.corpses.keys()[0]
	run.combat.player().cell = cell
	run.absorb(run.combat.consume(cell))
	run.mutate(run.options[0])
	run.leave_fight()
	var saved: Dictionary = JSON.parse_string(JSON.stringify(run.to_dict()))
	var resumed: RunState = RunState.from_dict(DATA, saved)
	check_eq(JSON.stringify(resumed.to_dict()), JSON.stringify(run.to_dict()), "même état")
	run.begin(1)
	resumed.begin(1)
	check_eq(resumed.combat.entities.map(func(entity: CombatEntity) -> Array: return [entity.data, entity.cell, entity.hp]),
		run.combat.entities.map(func(entity: CombatEntity) -> Array: return [entity.data, entity.cell, entity.hp]), "même combat")
	saved["nodes"] = ["res://data/tree/gone.tres"]
	check_eq(RunState.from_dict(DATA, saved), null, "version incompatible")
	check_eq(RunState.from_dict(DATA, {}), null, "sauvegarde vide")


func test_restarting_a_fight_gives_back_what_it_cost() -> void:
	var run: RunState = _run(3)
	run.begin(0)
	var cells: Array = run.combat.entities.map(func(entity: CombatEntity) -> Vector2i: return entity.cell)
	run.combat.player().hp = 5
	run.absorb([])
	run.restart_fight(FightSettings.new(), false)
	check_eq(run.hp, run.max_hp(), "PV")
	check_eq(run.combat.entities.map(func(entity: CombatEntity) -> Vector2i: return entity.cell), cells, "même carte")
	run.restart_fight(FightSettings.new(), true)
	check_eq(run.combat.entities.map(func(entity: CombatEntity) -> Vector2i: return entity.cell) == cells, false, "autre carte")
