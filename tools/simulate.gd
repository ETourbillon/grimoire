extends SceneTree
## Joue des runs entières avec un joueur automatique, pour repérer un déséquilibre entre les façons de jouer.
## Il connaît les monstres et prévoit leur tour.
## godot --headless --path . --script res://tools/simulate.gd -- [runs] [première graine] [style ou dévotion] [force des monstres, en %] [taille] [ennemis, en %] [décor, en %]

const DATA: RunData = preload("res://data/run.tres")
const BEAM: int = 3
const MAX_TURNS: int = 40
## Quand consommer : à chaque combat, un combat sur deux, ou jamais.
const STYLES: Array[String] = ["toujours", "moitié", "jamais"]
## Nœuds visés dans l'ordre, par nom de fichier dans `data/tree/`.
const GOALS: Dictionary[String, Array] = {
	"feu": ["burning_bush", "ecstasy", "grip"],
	"froid": ["void", "lookout", "second_wind"],
	"foudre": ["vision", "rapture", "burning_mind"],
	"eau": ["state_of_grace", "thick_skin", "colossus"],
	"corps": ["colossus", "grip", "rapture"],
}

var _settings: FightSettings = FightSettings.new()


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var runs: int = int(args[0]) if args.size() > 0 else 10
	var first_seed: int = int(args[1]) if args.size() > 1 else 1
	var only: String = args[2] if args.size() > 2 else ""
	var names: Array[StringName] = [&"monster_power", &"map_size", &"enemy_density", &"terrain_density"]
	for i: int in mini(args.size() - 3, names.size()):
		_settings.set(names[i], int(args[3 + i]))
	for style: String in STYLES:
		for goal: String in GOALS:
			var label: String = "%s, %s" % [style, goal]
			if only.is_empty() or label.contains(only):
				_report(label, style, goal, runs, first_seed)
	quit()


func _report(label: String, style: String, goal: String, runs: int, first_seed: int) -> void:
	var wins: int = 0
	var fights: int = 0
	var turns: int = 0
	var levels: int = 0
	var stolen: int = 0
	var endless: int = 0
	var deaths: Array[int] = []
	for i: int in runs:
		var run: RunState = RunState.new(DATA, first_seed + i)
		while run.phase != RunState.Phase.OVER:
			_invest(run, goal)
			# Une élite vaut le risque pour qui consomme.
			var offer: int = maxi(0, run.offers.find_custom(func(group: Array) -> bool: return group[0].elite)) if style != "jamais" else 0
			run.begin(offer, _settings)
			var fight_turns: int = _fight(run, style == "toujours" or (style == "moitié" and run.stage % 2 == 0), goal)
			turns += fight_turns
			fights += 1
			if fight_turns > MAX_TURNS:
				endless += 1
				break
		wins += 1 if run.won else 0
		if not run.won:
			deaths.append(run.stage + 1)
		levels += run.build.level
		stolen += run.corpses_stolen
	print("%s : %d/%d runs gagnées, morts aux combats %s, %d sans fin, %.1f tours par combat, niveau %.1f, %.1f cadavres volés" % [
		label, wins, runs, deaths, endless, float(turns) / fights, float(levels) / runs, float(stolen) / runs])


func _invest(run: RunState, goal: String) -> void:
	for id: String in GOALS[goal]:
		for node: TreeNodeData in run.build.route_to(load("res://data/tree/%s.tres" % id)):
			if not run.invest(node):
				return


## Joue la rencontre en cours jusqu'au bout. Renvoie le nombre de tours.
func _fight(run: RunState, eats: bool, goal: String) -> int:
	var turns: int = 1
	while turns <= MAX_TURNS:
		if eats and _eat(run):
			_invest(run, goal)
		if run.combat.outcome() == CombatState.Outcome.VICTORY:
			break
		for step: Callable in _best_turn(run.combat):
			run.absorb(step.call(run.combat))
			if eats and _eat(run):
				_invest(run, goal)
				break
		if run.combat.outcome() == CombatState.Outcome.VICTORY:
			if eats:
				_eat(run)
			break
		run.absorb(run.combat.play_enemies())
		if run.combat.outcome() != CombatState.Outcome.ONGOING:
			break
		run.combat.start_next_turn()
		turns += 1
	if run.phase == RunState.Phase.FIGHT and turns <= MAX_TURNS:
		run.leave_fight()
	return turns


## Consomme un cadavre à portée, celui d'une élite de préférence. Attend l'élite s'il en reste une debout.
func _eat(run: RunState) -> bool:
	var state: CombatState = run.combat
	if not state.can_still_consume():
		return false
	var elite_alive: bool = state.entities.any(func(entity: CombatEntity) -> bool: return entity.elite and entity.is_alive())
	var paths: Dictionary[Vector2i, Array] = state.reachable_paths(CombatState.PLAYER)
	var best_from: Vector2i = CombatState.OFF_BOARD
	var best_cell: Vector2i = CombatState.OFF_BOARD
	var best: float = -INF
	for cell: Vector2i in state.corpses:
		var elite: bool = state.entities[state.corpses[cell].entity].elite
		if elite_alive and not elite:
			continue
		for from: Vector2i in paths:
			var score: float = (10.0 if elite else 0.0) - paths[from].size()
			if state.grid.distance(from, cell) <= CombatState.CONSUME_REACH and score > best:
				best = score
				best_from = from
				best_cell = cell
	if best == -INF:
		return false
	if best_from != state.player().cell:
		run.absorb(state.move(CombatState.PLAYER, best_from))
	run.absorb(state.consume(best_cell))
	if run.phase != RunState.Phase.MUTATION:
		return false
	var chosen: MutationData = run.options[0]
	for mutation: MutationData in run.options:
		if _arm_value(run, mutation) > _arm_value(run, chosen):
			chosen = mutation
	run.mutate(chosen)
	return true


func _arm_value(run: RunState, mutation: MutationData) -> float:
	var build: CharacterBuild = run.build.copy()
	build.mutate(mutation)
	var arm: Arm = Arm.of(DATA.encounter.player, build)
	return arm.hit * arm.hits * floorf(6.0 / arm.cost) * sqrt(arm.zone * 2.0) * (1.0 + 0.12 * mini(4, arm.reach)) \
		* (1.0 + 0.1 * arm.push) * (1.0 + 0.1 * arm.hits)


## Suite d'actions qui laisse la meilleure situation après le tour des ennemis.
func _best_turn(start: CombatState) -> Array:
	var best: Dictionary = {"state": start, "steps": [], "score": _score(start)}
	var beam: Array[Dictionary] = [best]
	while not beam.is_empty():
		var candidates: Array[Dictionary] = []
		for node: Dictionary in beam:
			for next: Dictionary in _expand(node):
				next["score"] = _score(next["state"])
				candidates.append(next)
		candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["score"] > b["score"])
		beam = candidates.slice(0, BEAM)
		if not beam.is_empty() and beam[0]["score"] > best["score"]:
			best = beam[0]
	return best["steps"]


func _expand(node: Dictionary) -> Array[Dictionary]:
	var state: CombatState = node["state"]
	var steps: Array[Callable] = []
	# Marcher pour frapper ne fait qu'un choix : un déplacement seul ne dit pas encore ce qu'il vaut.
	for cell: Vector2i in state.reachable_paths(CombatState.PLAYER):
		if cell != state.player().cell:
			steps.append(func(board: CombatState) -> Array[CombatEvent]: return board.move(CombatState.PLAYER, cell))
		for skill: SkillData in state.player().skills:
			if not state.can_pay(CombatState.PLAYER, skill):
				continue
			for direction: Vector2i in state.aims(CombatState.PLAYER, skill, cell):
				if state.affected_cells(CombatState.PLAYER, skill, direction, cell).any(func(hit: Vector2i) -> bool:
						return state.entity_at(hit) > CombatState.PLAYER):
					steps.append(func(board: CombatState) -> Array[CombatEvent]:
						var events: Array[CombatEvent] = board.move(CombatState.PLAYER, cell)
						events.append_array(board.use_skill(CombatState.PLAYER, skill, direction))
						return events)
	var result: Array[Dictionary] = []
	for step: Callable in steps:
		var next: CombatState = state.copy()
		step.call(next)
		result.append({"state": next, "steps": node["steps"] + [step]})
	return result


func _score(state: CombatState) -> float:
	var after: CombatState = state.copy()
	if after.outcome() == CombatState.Outcome.ONGOING:
		after.play_enemies()
	var score: float = after.player().hp * 1.2
	if not after.player().is_alive():
		score -= 1000.0
	var distances: Dictionary[Vector2i, int] = after.walking_distances(after.player().cell)
	for i: int in range(1, after.entities.size()):
		if after.entities[i].is_alive():
			score -= after.entities[i].hp + 20.0 + 1.0 * distances.get(after.entities[i].cell, 20)
	return score
