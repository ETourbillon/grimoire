extends SceneTree
## Joue des combats avec deux joueurs automatiques, pour repérer un déséquilibre.
## Le prudent tient compte des attaques annoncées, le fonceur les ignore.
## godot --headless --path . --script res://tools/simulate.gd -- [combats] [première graine] [hex]

const ENCOUNTER: String = "res://data/encounters/first_fight.tres"
const BEAM: int = 5
const MAX_TURNS: int = 30

var _hexagonal: bool = false


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var fights: int = int(args[0]) if args.size() > 0 else 20
	var first_seed: int = int(args[1]) if args.size() > 1 else 1
	_hexagonal = "hex" in args
	_run("prudent", 1.0, fights, first_seed)
	_run("fonceur", 0.0, fights, first_seed)
	quit()


func _run(label: String, caution: float, fights: int, first_seed: int) -> void:
	var wins: int = 0
	var turns: int = 0
	var hp_left: int = 0
	var uses: Dictionary[String, int] = {}
	for fight: int in fights:
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = first_seed + fight
		var encounter: EncounterData = load(ENCOUNTER)
		var grid: TacticalGrid = HexGrid.new(encounter.board_size) if _hexagonal else SquareGrid.new(encounter.board_size)
		var state: CombatState = EncounterBuilder.build(encounter, grid, rng)
		while state.outcome() == CombatState.Outcome.ONGOING and state.turn <= MAX_TURNS:
			var plan: Dictionary = _best_turn(state, caution)
			state = plan["state"]
			for skill: String in plan["skills"]:
				uses[skill] = uses.get(skill, 0) + 1
			if state.outcome() != CombatState.Outcome.ONGOING:
				break
			state.resolve_intents()
			if state.outcome() != CombatState.Outcome.ONGOING:
				break
			state.plan_enemies()
			state.start_next_turn()
		turns += state.turn
		if state.outcome() == CombatState.Outcome.VICTORY:
			wins += 1
			hp_left += state.player().hp
	print("%s : %d/%d victoires, %.1f tours, %.0f PV restants en cas de victoire, %s" % [
		label, wins, fights, float(turns) / fights, float(hp_left) / maxi(wins, 1), uses])


func _best_turn(start: CombatState, caution: float) -> Dictionary:
	var best: Dictionary = {"state": start, "skills": [], "score": _score(start, caution)}
	var beam: Array[Dictionary] = [best]
	while not beam.is_empty():
		var candidates: Array[Dictionary] = []
		for node: Dictionary in beam:
			for next: Dictionary in _expand(node):
				next["score"] = _score(next["state"], caution)
				candidates.append(next)
		candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["score"] > b["score"])
		beam = candidates.slice(0, BEAM)
		if not beam.is_empty() and beam[0]["score"] > best["score"]:
			best = beam[0]
	return best


func _expand(node: Dictionary) -> Array[Dictionary]:
	var state: CombatState = node["state"]
	var result: Array[Dictionary] = []
	for cell: Vector2i in state.reachable_paths(CombatState.PLAYER):
		if cell != state.player().cell:
			var moved: CombatState = state.copy()
			moved.move(CombatState.PLAYER, cell)
			result.append({"state": moved, "skills": node["skills"]})
	for skill: SkillData in state.player().data.skills:
		if not state.can_pay(CombatState.PLAYER, skill):
			continue
		for direction: Vector2i in state.aim_directions(skill):
			var struck: CombatState = state.copy()
			var events: Array[CombatEvent] = struck.use_skill(CombatState.PLAYER, skill, direction)
			if events.size() > 1:
				result.append({"state": struck, "skills": node["skills"] + [skill.display_name]})
	return result


func _score(state: CombatState, caution: float) -> float:
	var after: CombatState = state.copy()
	after.resolve_intents()
	var score: float = after.player().hp * caution
	if not after.player().is_alive():
		score -= 1000.0 * caution
	var distances: Dictionary[Vector2i, int] = after.walking_distances(after.player().cell)
	for i: int in range(1, after.entities.size()):
		if after.entities[i].is_alive():
			score -= after.entities[i].hp + 10.0 + 0.2 * distances.get(after.entities[i].cell, 20)
	return score
