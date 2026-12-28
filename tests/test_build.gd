extends TestSuite

const CATALOG: BuildCatalog = preload("res://data/build_catalog.tres")
const HERO: EntityData = preload("res://data/entities/hero.tres")
const FIRE: AffinityData = preload("res://data/affinities/fire.tres")
const WATER: AffinityData = preload("res://data/affinities/water.tres")
const EXPLOSION: AffinityData = preload("res://data/affinities/explosion.tres")


func _node(id: String) -> TreeNodeData:
	return load("res://data/tree/%s.tres" % id)


func _build(ids: Array[String] = []) -> CharacterBuild:
	var build: CharacterBuild = CharacterBuild.new(CATALOG)
	for id: String in ids:
		check_eq(build.take(_node(id)), true, id)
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
	affinity.needs = {StatModifier.INTELLIGENCE: 2}
	affinity.power_per_point = 1.0
	affinity.status = status
	affinity.blast_radius = blast_radius
	return affinity


func test_nodes_need_a_path_and_points() -> void:
	var build: CharacterBuild = _build()
	check_eq(build.take(_node("cadence")), false, "sans chemin")
	build = _build(["keen_edge", "cadence", "long_reach", "ash_letters", "fevered_reading", "burning_mind", "lucky_hand"])
	check_eq(build.points_left(), 0, "points")
	check_eq(build.can_take(_node("fair_current")), false, "sans point")


func test_giving_back_a_node_returns_what_depended_on_it() -> void:
	var build: CharacterBuild = _build(["keen_edge", "cadence", "burning_mind", "ash_letters"])
	build.give_back(_node("keen_edge"))
	check_eq(build.nodes, [_node("ash_letters")] as Array[TreeNodeData], "branche rendue")
	build = _build(["keen_edge", "cadence", "ash_letters", "fevered_reading", "long_reach"])
	build.give_back(_node("cadence"))
	check_eq(_node("long_reach") in build.nodes, true, "encore atteint par l'autre chemin")


func test_route_takes_the_shortest_path_or_nothing() -> void:
	var build: CharacterBuild = _build(["ash_letters", "fevered_reading"])
	check_eq(build.route_to(_node("long_reach")), [_node("long_reach")] as Array[TreeNodeData], "déjà à côté")
	check_eq(build.route_to(_node("shatter")).size(), 3, "depuis le centre")
	check_eq(build.route_to(_node("ash_letters")).size(), 0, "déjà pris")
	check_eq(build.take_route(_node("shatter")), true, "route prise")
	check_eq(build.points_left(), 2, "points de la route")
	check_eq(build.take_route(_node("cadence")), true, "deux nœuds")
	check_eq(build.take_route(_node("good_star")), false, "trop cher")
	check_eq(build.nodes.size(), 7, "rien de pris à moitié")


func test_tree_nodes_do_not_overlap() -> void:
	var view: TreeView = TreeView.new()
	view.size = Vector2(600, 684)
	view.show_build(_build())
	for node: TreeNodeData in CATALOG.nodes:
		check_eq(view.node_at(view.node_position(node)), node, node.display_name)
		check_eq(node.icon != null, true, "icône de " + node.display_name)
		for from: TreeNodeData in node.reached_from:
			check_eq(from.ring < node.ring, true, "vers le bord : " + node.display_name)
	view.free()


func test_statistics_awaken_affinities_and_their_mix_replaces_them() -> void:
	check_eq(_build(["ash_letters"]).affinities().size(), 0, "trop peu")
	check_eq(_build(["ash_letters", "fevered_reading"]).affinities(), [FIRE] as Array[AffinityData], "feu")
	check_eq(_build(["lucky_hand", "fair_current"]).affinities(), [WATER] as Array[AffinityData], "eau")
	check_eq(_build(["ash_letters", "fevered_reading", "lucky_hand", "fair_current"]).affinities(),
		[EXPLOSION] as Array[AffinityData], "mélange")


func test_mastery_only_helps_its_weapon() -> void:
	var build: CharacterBuild = _build(["heavy_arm"])
	check_eq(build.is_useful(_node("heavy_arm")), false, "épée en main")
	build.weapon = CATALOG.weapons[1]
	check_eq(build.is_useful(_node("heavy_arm")), true, "gourdin en main")


func test_build_changes_the_hero() -> void:
	var build: CharacterBuild = _build(["lucky_hand", "fair_current"])
	var hero: CombatEntity = CombatEntity.new(HERO, Vector2i.ZERO, true, build)
	check_eq(hero.max_hp() > HERO.max_hp and hero.hp == hero.max_hp(), true, "PV")
	check_eq(hero.mp, HERO.max_mp + 1, "PM")
	check_eq(hero.copy().max_hp(), hero.max_hp(), "copie")


func test_skill_properties_go_through_the_pipeline() -> void:
	var attacker: CombatEntity = _fighter([], [_modifier(StatModifier.AP_COST, -1, [&"test"]),
		_modifier(StatModifier.HITS, 1), _modifier(StatModifier.REACH, 1)])
	var state: CombatState = _duel(attacker, [Vector2i(4, 2)])
	state.use_skill(0, _skill({"ap_cost": 3, "tags": [&"test"] as Array[StringName]}), Vector2i.RIGHT)
	check_eq(attacker.ap, 4, "coût")
	check_eq(state.entities[1].hp, 30, "deux coups à deux cases")


func test_burning_ignores_armor_and_fades() -> void:
	var state: CombatState = _duel(_fighter([_affinity(_status(1, 1))], [_modifier(StatModifier.INTELLIGENCE, 2)]), [Vector2i(3, 2)])
	var enemy: CombatEntity = state.entities[1]
	enemy.modifiers = [_modifier(StatModifier.DAMAGE_TAKEN, -10)]
	state.use_skill(0, _skill({"hits": 2}), Vector2i.RIGHT)
	check_eq(enemy.hp, 50, "coups arrêtés")
	state.resolve_intents()
	check_eq(enemy.hp, 46, "brûlure")
	state.start_next_turn()
	state.resolve_intents()
	check_eq(enemy.hp, 43, "brûlure affaiblie")


func test_status_modifiers_scale_with_charges_then_end() -> void:
	var soaked: StatusData = _status(0, 0, [_modifier(StatModifier.DAMAGE_DEALT, -1), _modifier(StatModifier.MAX_MP, -1)])
	var state: CombatState = _duel(_fighter([_affinity(soaked)], [_modifier(StatModifier.INTELLIGENCE, 2)]), [Vector2i(3, 2)])
	var enemy: CombatEntity = state.entities[1]
	state.use_skill(0, _skill(), Vector2i.RIGHT)
	check_eq([state.hit_damage(enemy, _skill(), state.player()), enemy.max_mp()], [8, 1], "trempé")
	var copied: CombatState = state.copy()
	state.start_next_turn()
	check_eq([state.hit_damage(enemy, _skill(), state.player()), enemy.max_mp()], [10, 3], "séché")
	check_eq(copied.entities[1].statuses.size(), 1, "copie intacte")


func test_blast_spares_nobody_nearby() -> void:
	var state: CombatState = _duel(_fighter([_affinity(null, 1)], [_modifier(StatModifier.INTELLIGENCE, 5)]),
		[Vector2i(3, 2), Vector2i(4, 2), Vector2i(6, 2)])
	state.use_skill(0, _skill(), Vector2i.RIGHT)
	check_eq(state.entities.map(func(entity: CombatEntity) -> int: return entity.hp), [45, 35, 45, 50])
