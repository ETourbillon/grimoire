extends SceneTree
## Joue des combats avec deux joueurs automatiques, pour repérer un déséquilibre entre les builds.
## Le prudent tient compte des attaques annoncées, le fonceur les ignore.
## godot --headless --path . --script res://tools/simulate.gd -- [combats] [première graine] [build] [force des monstres, en %] [taille] [ennemis, en %] [décor, en %]

const ENCOUNTER: EncounterData = preload("res://data/encounters/build_trial.tres")
const CATALOG: BuildCatalog = preload("res://data/build_catalog.tres")
const BEAM: int = 5
const MAX_TURNS: int = 30

var _settings: FightSettings = FightSettings.new()

## Arme, puis nœuds visés dans l'ordre, par nom de fichier dans `data/tree/`. Le chemin vers chacun est pris avec lui.
const BUILDS: Dictionary[String, Array] = {
	"épée nue": ["sword"],
	"gourdin nu": ["club"],
	"épée maîtrise": ["sword", "unholy_blade", "sure_hand", "supple_wrist", "light_step"],
	"gourdin maîtrise": ["club", "colossus", "grip", "brawler", "cadence"],
	"épée radiance": ["sword", "burning_mind", "ash_letters", "zealous_blade", "sure_hand"],
	"gourdin radiance": ["club", "burning_mind", "ash_letters", "broad_back", "heavy_arm"],
	"épée eau": ["sword", "quietude", "light_step", "sure_hand", "supple_wrist"],
	"gourdin eau": ["club", "tide", "good_star", "serene_smile", "heavy_arm"],
	"fronde nue": ["sling"],
	"fronde radiance": ["sling", "burning_mind", "ash_letters", "sure_hand", "grip"],
	"fronde eau": ["sling", "quietude", "light_step", "sure_hand", "grip"],
	"épée ferveur": ["sword", "ecstasy", "serene_smile", "sure_hand", "supple_wrist", "long_thrust", "light_step"],
	"gourdin ferveur": ["club", "ecstasy", "serene_smile", "broad_back", "heavy_arm", "shatter"],
}


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var fights: int = int(args[0]) if args.size() > 0 else 20
	var first_seed: int = int(args[1]) if args.size() > 1 else 1
	var only: String = args[2] if args.size() > 2 else ""
	var names: Array[StringName] = [&"monster_power", &"map_size", &"enemy_density", &"terrain_density"]
	for i: int in mini(args.size() - 3, names.size()):
		_settings.set(names[i], int(args[3 + i]))
	for label: String in BUILDS:
		if only.is_empty() or label.contains(only):
			_run(label + ", prudent", 1.0, fights, first_seed, _build(BUILDS[label]))
			_run(label + ", fonceur", 0.0, fights, first_seed, _build(BUILDS[label]))
	quit()


func _build(names: Array) -> CharacterBuild:
	var build: CharacterBuild = CharacterBuild.new(CATALOG)
	build.weapon = load("res://data/weapons/%s.tres" % names[0])
	for node: String in names.slice(1):
		if not build.take_route(load("res://data/tree/%s.tres" % node)):
			printerr("Nœud hors d'atteinte : %s" % node)
	return build


func _run(label: String, caution: float, fights: int, first_seed: int, build: CharacterBuild) -> void:
	var wins: int = 0
	var unfinished: int = 0
	var turns: int = 0
	var hp_left: int = 0
	var uses: Dictionary[String, int] = {}
	for fight: int in fights:
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = first_seed + fight
		var state: CombatState = EncounterBuilder.build(ENCOUNTER, rng, build, _settings)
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
		if state.outcome() == CombatState.Outcome.ONGOING:
			unfinished += 1
		if state.outcome() == CombatState.Outcome.VICTORY:
			wins += 1
			hp_left += state.player().hp
	print("%s : %d/%d victoires, %d sans fin, %.1f tours, %.0f PV restants en cas de victoire, %s" % [
		label, wins, fights, unfinished, float(turns) / fights, float(hp_left) / maxi(wins, 1), uses])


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
	for skill: SkillData in state.player().skills:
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
			score -= maxf(1.0, after.entities[i].hp - _pending_damage(after.entities[i])) + 10.0 + 0.2 * distances.get(after.entities[i].cell, 20)
	return score


## PV que les états en cours prendront encore, comptés aux trois quarts.
func _pending_damage(entity: CombatEntity) -> float:
	var total: float = 0.0
	for status: StatusData in entity.statuses:
		var charges: int = entity.statuses[status]
		while charges > 0:
			total += charges * status.damage_per_charge
			charges = floori(charges / 2.0) if entity.on_fire and status.is_burn() else 0
	return total * 0.75
