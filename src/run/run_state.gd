class_name RunState
extends RefCounted
## Une run : ce que le héros devient d'un combat à l'autre. Sans affichage, et rejouable avec la même graine.

enum Phase { MAP, FIGHT, MUTATION, OVER }

var data: RunData
var run_seed: int
var phase: Phase = Phase.MAP
var won: bool = false
## Combats déjà gagnés.
var stage: int = 0
var build: CharacterBuild
var hp: int
var experience: int = 0
## Corps consommés, par famille.
var eaten: Dictionary[StringName, int] = {}
## Rencontres au choix, et graine du combat de chacune.
var offers: Array[Array] = []
var offer_seeds: Array[int] = []
var combat: CombatState = null
## Mutations au choix après avoir consommé `consumed`.
var options: Array[MutationData] = []
var consumed: Foe = null
## Pour le bilan.
var kills: int = 0
var experience_lost: int = 0
var corpses_stolen: int = 0

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
## Rencontre en cours, pour pouvoir la relancer.
var _offer: int = 0
var _start: Dictionary = {}


func _init(run_data: RunData, new_seed: int) -> void:
	data = run_data
	run_seed = new_seed
	_rng.seed = new_seed
	build = CharacterBuild.new(data.catalog)
	hp = max_hp()
	_draw_offers()


func max_hp() -> int:
	return CombatEntity.new(data.encounter.player, Vector2i.ZERO, true, build).max_hp()


func next_level_at() -> int:
	return data.first_level + build.level


## Deux rencontres, menées par deux monstres différents.
func _draw_offers() -> void:
	offers.clear()
	offer_seeds.clear()
	var last: bool = stage == data.fights - 1
	var leads: Array = _shuffled(data.common_enemies).slice(0, 2)
	for i: int in leads.size():
		var size: int = mini(data.max_group, 2 + floori((stage + 1) / 2.0))
		var group: Array[Foe] = [Foe.new(leads[i], last or (stage + 1 >= data.first_elite_fight and i == stage % 2))]
		# Au deuxième combat, une seule des deux rencontres se sert des cadavres.
		if stage > 0 and not (i == 1 and stage == 1):
			group.append(Foe.new(data.grave_enemies[(stage + i) % data.grave_enemies.size()]))
		while group.size() < size:
			var follower: EntityData = leads[i] if _rng.randf() < 0.35 else _pick(data.common_enemies)
			group.append(Foe.new(follower, last and group.size() == 2))
		offers.append(group)
		offer_seeds.append(_rng.randi())


## Lance la rencontre choisie.
func begin(offer: int, settings: FightSettings = FightSettings.new()) -> void:
	_offer = offer
	_start = to_dict()
	_enter_combat(settings)


func _enter_combat(settings: FightSettings) -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = offer_seeds[_offer]
	var group: Array[Foe] = []
	group.assign(offers[_offer])
	combat = EncounterBuilder.build(data.encounter, rng, build, settings, group,
		100 + data.hp_growth * stage, 100 + data.damage_growth * stage)
	combat.player().hp = hp
	phase = Phase.FIGHT


## Nombre de monstres prévus dans la rencontre en cours.
func group_size() -> int:
	return offers[_offer].size()


func fight_seed() -> int:
	return offer_seeds[_offer]


## Recommence la rencontre en cours depuis son début, sur une autre carte si `new_map`.
func restart_fight(settings: FightSettings, new_map: bool) -> void:
	_load(_start)
	if new_map:
		offer_seeds[_offer] = hash(offer_seeds[_offer])
	_start = to_dict()
	_enter_combat(settings)


## Tire les conséquences de ce qui vient de se passer en combat.
func absorb(events: Array[CombatEvent]) -> void:
	for event: CombatEvent in events:
		match event.kind:
			CombatEvent.Kind.DEATH when event.entity != CombatState.PLAYER:
				kills += 1
			CombatEvent.Kind.CORPSE_GONE:
				_gain(event.amount)
			CombatEvent.Kind.DEVOUR, CombatEvent.Kind.RAISE:
				corpses_stolen += 1
			CombatEvent.Kind.CONSUME:
				_consume(combat.entities[event.entity])
	hp = combat.player().hp
	if combat.outcome() == CombatState.Outcome.DEFEAT:
		phase = Phase.OVER


## Tous les ennemis sont morts, et le héros ne veut ou ne peut plus rien consommer.
func is_fight_over() -> bool:
	return phase == Phase.FIGHT and combat.outcome() == CombatState.Outcome.VICTORY and not combat.can_still_consume()


## Quitte le combat gagné : les cadavres restants donnent leur expérience.
func leave_fight() -> void:
	for corpse: Corpse in combat.corpses.values():
		_gain(combat.entities[corpse.entity].experience())
	hp = combat.player().hp
	combat = null
	stage += 1
	if stage >= data.fights:
		won = true
		phase = Phase.OVER
		return
	hp = mini(max_hp(), roundi(hp + (max_hp() - hp) * data.rest_percent / 100.0 + data.rest_flat))
	phase = Phase.MAP
	_draw_offers()


func _gain(amount: int) -> void:
	experience += amount
	while experience >= next_level_at():
		experience -= next_level_at()
		build.level += 1
	_refresh_hero()


## Le héros change en plein combat.
func _refresh_hero() -> void:
	if combat != null and combat.player().is_alive():
		combat.player().apply_build(build)
		hp = combat.player().hp


func _consume(corpse: CombatEntity) -> void:
	consumed = Foe.new(corpse.data, corpse.elite)
	experience_lost += corpse.experience()
	var before: int = eaten.get(corpse.data.family, 0)
	build.flesh += data.flesh_power[mini(before, data.flesh_power.size() - 1)]
	eaten[corpse.data.family] = before + 1
	options = _draw_options(corpse.data.family, corpse.elite)
	phase = Phase.MUTATION
	_refresh_hero()


## Trois mutations : les majeures d'abord pour une élite, puis la racine de la famille, une hybride, une sans malus, une avec.
func _draw_options(family: StringName, elite: bool) -> Array[MutationData]:
	var open: Array[MutationData] = data.catalog.mutations.filter(func(mutation: MutationData) -> bool:
		return mutation not in build.mutations and family in mutation.families \
			and mutation.families.all(func(other: StringName) -> bool: return eaten.has(other)))
	var of_rank: Callable = func(rank: MutationData.Rank) -> Array:
		return _shuffled(open.filter(func(mutation: MutationData) -> bool: return mutation.rank == rank))
	var tradeoffs: Array = of_rank.call(MutationData.Rank.TRADEOFF)
	var plain: Array = of_rank.call(MutationData.Rank.PLAIN)
	var hybrids: Array = tradeoffs.filter(func(mutation: MutationData) -> bool: return mutation.families.size() > 1)
	var queue: Array = of_rank.call(MutationData.Rank.MAJOR).slice(0, 2) if elite else []
	queue += of_rank.call(MutationData.Rank.ROOT) + hybrids.slice(0, 1) + plain.slice(0, 1) + tradeoffs.slice(0, 1)
	queue += _shuffled(open.filter(func(mutation: MutationData) -> bool: return mutation.rank != MutationData.Rank.MAJOR))
	queue.append(data.catalog.fallback_mutation)
	var result: Array[MutationData] = []
	for mutation: MutationData in queue:
		if result.size() < 3 and mutation not in result:
			result.append(mutation)
	return result


func mutate(mutation: MutationData) -> void:
	build.mutate(mutation)
	options.clear()
	phase = Phase.FIGHT
	_refresh_hero()


## Prend un nœud de l'arbre et le chemin qui y mène. Les PV suivent les PV max.
func invest(node: TreeNodeData) -> bool:
	var before: int = max_hp()
	if not build.take_route(node):
		return false
	if combat != null:
		_refresh_hero()
	else:
		hp = maxi(1, hp + max_hp() - before)
	return true


func set_form(form: SkillData.Form) -> void:
	build.form = form
	_refresh_hero()


func _pick(list: Array) -> Variant:
	return list[_rng.randi_range(0, list.size() - 1)]


func _shuffled(list: Array) -> Array:
	var result: Array = list.duplicate()
	for i: int in range(result.size() - 1, 0, -1):
		var j: int = _rng.randi_range(0, i)
		var swap: Variant = result[i]
		result[i] = result[j]
		result[j] = swap
	return result


## Tout ce qu'il faut pour reprendre la run entre deux combats. Les ressources y sont désignées par leur chemin.
func to_dict() -> Dictionary:
	var path: Callable = func(resource: Resource) -> String: return resource.resource_path
	return {
		"seed": run_seed, "rng": str(_rng.state), "stage": stage, "hp": hp, "experience": experience, "level": build.level,
		"nodes": build.nodes.map(path), "mutations": build.mutations.map(path), "flesh": build.flesh, "form": build.form,
		"eaten": eaten.duplicate(), "kills": kills, "experience_lost": experience_lost, "corpses_stolen": corpses_stolen,
		"offers": offers.map(func(group: Array) -> Array:
			return group.map(func(foe: Foe) -> Array: return [foe.data.resource_path, foe.elite])),
		"offer_seeds": offer_seeds.duplicate(),
	}


## Reprend une run sauvegardée, ou renvoie null si elle vient d'une version trop différente du jeu.
static func from_dict(run_data: RunData, saved: Dictionary) -> RunState:
	for key: String in ["seed", "rng", "stage", "hp", "experience", "level", "nodes", "mutations", "flesh", "form", "eaten", "kills",
			"experience_lost", "corpses_stolen", "offers", "offer_seeds"]:
		if not saved.has(key):
			return null
	var paths: Array = saved["nodes"] + saved["mutations"]
	for group: Array in saved["offers"]:
		paths += group.map(func(foe: Array) -> String: return foe[0])
	if not paths.all(func(path: String) -> bool: return ResourceLoader.exists(path)):
		return null
	var run: RunState = RunState.new(run_data, int(saved["seed"]))
	run._load(saved)
	return run


func _load(saved: Dictionary) -> void:
	_rng.state = int(saved["rng"])
	stage = int(saved["stage"])
	hp = int(saved["hp"])
	experience = int(saved["experience"])
	build = CharacterBuild.new(data.catalog)
	build.level = int(saved["level"])
	build.nodes.assign(saved["nodes"].map(func(path: String) -> Resource: return load(path)))
	build.mutations.assign(saved["mutations"].map(func(path: String) -> Resource: return load(path)))
	build.flesh = int(saved["flesh"])
	build.form = int(saved["form"]) as SkillData.Form
	eaten.clear()
	for family: String in saved["eaten"]:
		eaten[StringName(family)] = int(saved["eaten"][family])
	kills = int(saved["kills"])
	experience_lost = int(saved["experience_lost"])
	corpses_stolen = int(saved["corpses_stolen"])
	offers.clear()
	for group: Array in saved["offers"]:
		offers.append(group.map(func(foe: Array) -> Foe: return Foe.new(load(foe[0]), bool(foe[1]))))
	offer_seeds.assign(saved["offer_seeds"].map(func(value: Variant) -> int: return int(value)))
	options.clear()
	combat = null
	phase = Phase.MAP
