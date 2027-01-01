extends TestSuite

const CATALOG: BuildCatalog = preload("res://data/build_catalog.tres")
const HERO: EntityData = preload("res://data/entities/hero.tres")


func _node(id: String) -> TreeNodeData:
	return load("res://data/tree/%s.tres" % id)


func _build(level: int = 0) -> CharacterBuild:
	var build: CharacterBuild = CharacterBuild.new(CATALOG)
	build.level = level
	return build


## Chiffres propres aux tests : régler l'équilibre des données ne doit pas les casser.
func _fighter(affinities: Array[AffinityData] = [], modifiers: Array[StatModifier] = []) -> CombatEntity:
	var data: EntityData = EntityData.new()
	data.max_hp = 50
	data.max_ap = 6
	data.max_mp = 3
	data.weapon = WeaponData.new()
	data.modifiers = modifiers
	var entity: CombatEntity = CombatEntity.new(data, Vector2i.ZERO, true)
	entity.affinities = affinities
	return entity


func _modifier(stat: StringName, value: float, tags: Array[StringName] = []) -> StatModifier:
	var modifier: StatModifier = StatModifier.new()
	modifier.stat = stat
	modifier.value = value
	modifier.required_tags = tags
	return modifier


func _duel(attacker: CombatEntity, enemy_cells: Array[Vector2i]) -> CombatState:
	var state: CombatState = CombatState.new()
	state.grid = HexGrid.new(Vector2i(8, 8))
	attacker.cell = Vector2i(2, 2)
	state.entities.append(attacker)
	for cell: Vector2i in enemy_cells:
		var enemy: CombatEntity = _fighter()
		enemy.is_player = false
		enemy.cell = cell
		state.entities.append(enemy)
	return state


func _skill(properties: Dictionary = {}) -> SkillData:
	var skill: SkillData = SkillData.new()
	for key: String in properties:
		skill.set(key, properties[key])
	return skill


func _status(damage: int, decay: int, modifiers: Array[StatModifier] = []) -> StatusData:
	var status: StatusData = StatusData.new()
	status.damage_per_charge = damage
	status.decay = decay
	status.modifiers = modifiers
	return status


func _affinity(status: StatusData, blast_radius: int = 0) -> AffinityData:
	var affinity: AffinityData = AffinityData.new()
	affinity.needs = {StatModifier.FAITH: 2}
	affinity.power_per_point = 1.0
	affinity.status = status
	affinity.blast_radius = blast_radius
	return affinity


func test_nodes_need_a_path_and_points() -> void:
	var build: CharacterBuild = _build(5)
	check_eq(build.route_to(_node("burning_bush")).size(), 5, "du centre au bord")
	check_eq(build.take_route(_node("ecstasy")), true, "route prise")
	check_eq(build.nodes.size(), 5, "avec ce qui y mène")
	check_eq(build.route_to(_node("ecstasy")).size(), 0, "déjà pris")
	check_eq(build.take_route(_node("morning_prayer")), false, "sans point")
	build.level = 7
	check_eq(build.take_route(_node("burning_mind")), false, "trop cher")
	check_eq(build.nodes.size(), 5, "rien de pris à moitié")


func test_every_node_is_linked_readable_and_apart() -> void:
	var view: TreeView = TreeView.new()
	view.size = Vector2(600, 684)
	view.show_build(_build())
	check_eq(CATALOG.nodes.size(), 36, "nœuds")
	for node: TreeNodeData in CATALOG.nodes:
		check_eq(view.node_at(view.node_position(node)), node, node.display_name)
		check_eq(node.icon != null, true, "icône de " + node.display_name)
		check_eq(_build().route_to(node).size() in range(1, 7), true, "à portée : " + node.display_name)
		for other: TreeNodeData in CATALOG.nodes:
			var gap: float = view.node_position(node).distance_to(view.node_position(other))
			check_eq(node == other or gap >= view._radius(node) + view._radius(other), true,
				"%s et %s" % [node.display_name, other.display_name])
	view.free()


func test_devotions_awaken_affinities_and_fervor_replaces_two() -> void:
	var names: Callable = func(points: Dictionary) -> Array:
		var modifiers: Array[StatModifier] = []
		for stat: StringName in points:
			modifiers.append(_modifier(stat, points[stat]))
		return AffinityData.awakened(CATALOG.affinities, modifiers).map(func(affinity: AffinityData) -> String:
			return affinity.display_name + " %d" % affinity.power(modifiers))
	check_eq(names.call({StatModifier.FAITH: 1}), [], "trop peu")
	check_eq(names.call({StatModifier.FAITH: 2}), ["Feu 2"], "feu")
	check_eq(names.call({StatModifier.FAITH: 6}), ["Feu 5", "Radiance 3"], "radiance")
	check_eq(names.call({StatModifier.FAITH: 2, StatModifier.BEATITUDE: 2}), ["Ferveur 2"], "ferveur")
	check_eq(names.call({StatModifier.SILENCE: 6}), ["Froid 2", "Vide 3"], "froid")
	check_eq(names.call({StatModifier.REVELATION: 3}), ["Foudre 5"], "foudre")


func test_build_changes_the_hero() -> void:
	var build: CharacterBuild = _build(6)
	build.take_route(_node("march"))
	build.take_route(_node("held_breath"))
	var hero: CombatEntity = CombatEntity.new(HERO, Vector2i.ZERO, true, build)
	check_eq(hero.max_hp() > HERO.max_hp and hero.hp == hero.max_hp(), true, "PV")
	check_eq(hero.mp, HERO.max_mp + 1, "PM")
	check_eq(hero.copy().max_hp(), hero.max_hp(), "copie")


func test_inflicted_status_follows_the_damage_dealt() -> void:
	var venom: StatModifier = _modifier(StatModifier.INFLICT, 50, [&"test"])
	venom.status = _status(1, 0)
	var state: CombatState = _duel(_fighter([], [venom]), [Vector2i(3, 2)])
	var enemy: CombatEntity = state.entities[1]
	state.use_skill(0, _skill(), Vector2i.RIGHT)
	check_eq(enemy.statuses.size(), 0, "autre famille")
	state.use_skill(0, _skill({"tags": [&"test"] as Array[StringName]}), Vector2i.RIGHT)
	check_eq(enemy.statuses[venom.status], 5, "moitié des dégâts")


func test_aura_burns_those_who_end_their_turn_nearby() -> void:
	var affinity: AffinityData = _affinity(_status(1, 1))
	affinity.aura_radius = 2
	affinity.status_on_hit = false
	var state: CombatState = _duel(_fighter([affinity], [_modifier(StatModifier.FAITH, 2)]), [Vector2i(4, 2), Vector2i(7, 2)])
	state.use_skill(0, _skill({"reach": 2, "power_ratio": 0.0}), Vector2i.RIGHT)
	check_eq(state.entities[1].statuses.size(), 0, "pas par les coups")
	state.play_enemies()
	check_eq([state.entities[1].hp, state.entities[2].hp], [48, 50])


func test_skill_properties_go_through_the_pipeline() -> void:
	var attacker: CombatEntity = _fighter([], [_modifier(StatModifier.AP_COST, -1, [&"test"]),
		_modifier(StatModifier.HITS, 1), _modifier(StatModifier.REACH, 1)])
	var state: CombatState = _duel(attacker, [Vector2i(4, 2)])
	state.use_skill(0, _skill({"ap_cost": 3, "tags": [&"test"] as Array[StringName]}), Vector2i.RIGHT)
	check_eq(attacker.ap, 4, "coût")
	check_eq(state.entities[1].hp, 30, "deux coups à deux cases")


func test_burning_ignores_armor_and_fades() -> void:
	var state: CombatState = _duel(_fighter([_affinity(_status(1, 1))], [_modifier(StatModifier.FAITH, 2)]), [Vector2i(3, 2)])
	var enemy: CombatEntity = state.entities[1]
	enemy.modifiers = [_modifier(StatModifier.DAMAGE_TAKEN, -10)]
	state.use_skill(0, _skill({"hits": 2}), Vector2i.RIGHT)
	check_eq(enemy.hp, 50, "coups arrêtés")
	state.play_enemies()
	check_eq(enemy.hp, 46, "brûlure")
	state.start_next_turn()
	state.play_enemies()
	check_eq(enemy.hp, 43, "brûlure affaiblie")


func test_status_modifiers_scale_with_charges_then_end() -> void:
	var soaked: StatusData = _status(0, 0, [_modifier(StatModifier.DAMAGE_DEALT, -1), _modifier(StatModifier.MAX_MP, -1)])
	var state: CombatState = _duel(_fighter([_affinity(soaked)], [_modifier(StatModifier.FAITH, 2)]), [Vector2i(3, 2)])
	var enemy: CombatEntity = state.entities[1]
	state.use_skill(0, _skill(), Vector2i.RIGHT)
	check_eq([state.hit_damage(enemy, _skill(), state.player()), enemy.max_mp()], [8, 1], "trempé")
	var copied: CombatState = state.copy()
	state.start_next_turn()
	check_eq([state.hit_damage(enemy, _skill(), state.player()), enemy.max_mp()], [10, 3], "séché")
	check_eq(copied.entities[1].statuses.size(), 1, "copie intacte")


func test_blast_spares_nobody_nearby() -> void:
	var state: CombatState = _duel(_fighter([_affinity(null, 1)], [_modifier(StatModifier.FAITH, 5)]),
		[Vector2i(3, 2), Vector2i(4, 2), Vector2i(6, 2)])
	state.use_skill(0, _skill(), Vector2i.RIGHT)
	check_eq(state.entities.map(func(entity: CombatEntity) -> int: return entity.hp), [45, 35, 45, 50])


func test_chill_freezes_at_five_and_costs_one_turn() -> void:
	var frozen: StatusData = _status(0, 0)
	frozen.skips_turn = true
	var chill: StatusData = _status(0, 0)
	chill.lasts = true
	chill.becomes_at = 5
	chill.becomes = frozen
	var void_affinity: AffinityData = _affinity(null)
	void_affinity.shatters = frozen
	void_affinity.shatter_percent = 50
	var state: CombatState = _duel(_fighter([_affinity(chill), void_affinity], [_modifier(StatModifier.FAITH, 3)]), [Vector2i(3, 2)])
	var enemy: CombatEntity = state.entities[1]
	enemy.data.skills = [_skill({"shape": SkillData.Shape.TARGET})]
	state.use_skill(0, _skill(), Vector2i.RIGHT)
	check_eq(enemy.statuses, {chill: 3} as Dictionary[StatusData, int], "givre")
	state.use_skill(0, _skill(), Vector2i.RIGHT)
	check_eq(enemy.statuses, {frozen: 1} as Dictionary[StatusData, int], "gelé")
	state.play_enemies()
	check_eq(state.player().hp, 50, "passe son tour")
	state.player().ap = 6
	state.use_skill(0, _skill(), Vector2i.RIGHT)
	check_eq(enemy.hp, 15, "brisé")
	check_eq(enemy.statuses.has(chill), false, "pas de givre sur la glace")
	state.start_next_turn()
	check_eq(enemy.skips_turn(), false, "dégelé")
	state.play_enemies()
	check_eq(state.player().hp < 50, true, "reprend")


func test_lightning_jumps_to_the_nearest_unhit_enemy() -> void:
	var lightning: AffinityData = _affinity(null)
	lightning.chain_jumps = 2
	var state: CombatState = _duel(_fighter([lightning], [_modifier(StatModifier.FAITH, 4)]),
		[Vector2i(3, 2), Vector2i(5, 2), Vector2i(7, 2), Vector2i(3, 7)])
	state.use_skill(0, _skill({"hits": 2, "power_ratio": 0.0}), Vector2i.RIGHT)
	check_eq(state.entities.map(func(entity: CombatEntity) -> int: return entity.hp), [50, 50, 42, 42, 50])


func test_soaked_gets_heavy_and_dries_slowly() -> void:
	var soaked: StatusData = load("res://data/statuses/soaked.tres")
	var state: CombatState = _duel(_fighter(), [Vector2i(3, 2)])
	var enemy: CombatEntity = state.entities[1]
	state._add_status(1, 0, soaked, 2, [] as Array[CombatEvent])
	check_eq([enemy.max_mp(), state.hit_damage(enemy, _skill())], [3, 8], "léger")
	state._add_status(1, 0, soaked, 9, [] as Array[CombatEvent])
	check_eq([enemy.max_mp(), state.hit_damage(enemy, _skill())], [2, 5], "plafonné")
	state.start_next_turn()
	check_eq(enemy.statuses[soaked], 3, "sèche")
