extends TestSuite

const CATALOG: BuildCatalog = preload("res://data/build_catalog.tres")
const HERO: EntityData = preload("res://data/entities/hero.tres")
const FIRE: AffinityData = preload("res://data/affinities/fire.tres")
const WATER: AffinityData = preload("res://data/affinities/water.tres")
const RADIANCE: AffinityData = preload("res://data/affinities/radiance.tres")
const FERVOR: AffinityData = preload("res://data/affinities/fervor.tres")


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
	affinity.needs = {StatModifier.FAITH: 2}
	affinity.power_per_point = 1.0
	affinity.status = status
	affinity.blast_radius = blast_radius
	return affinity


func _ids(build: CharacterBuild) -> Array:
	return build.nodes.map(func(node: TreeNodeData) -> String: return node.resource_path.get_file().get_basename())


func test_nodes_need_a_path_and_points() -> void:
	var build: CharacterBuild = _build()
	check_eq(build.take(_node("keen_edge")), false, "sans chemin")
	build = _build(["high_guard", "keen_edge", "long_thrust", "long_reach"])
	check_eq(build.points_left(), CATALOG.points - 4, "points")
	while build.points_left() > 0:
		build.take(CATALOG.nodes.filter(build.can_take)[0])
	check_eq(CATALOG.nodes.any(build.can_take), false, "sans point")


func test_links_go_both_ways() -> void:
	check_eq(_build(["sure_hand", "supple_wrist", "long_thrust", "keen_edge"]).nodes.size(), 4, "de l'extérieur vers l'intérieur")


func test_giving_back_a_node_returns_what_is_cut_from_the_center() -> void:
	var build: CharacterBuild = _build(["high_guard", "keen_edge", "long_thrust", "morning_prayer"])
	build.give_back(_node("high_guard"))
	check_eq(_ids(build), ["morning_prayer"], "îlot rendu")
	build = _build(["high_guard", "keen_edge", "long_thrust", "supple_wrist", "sure_hand"])
	build.give_back(_node("high_guard"))
	check_eq(build.nodes.size(), 4, "encore relié par l'autre côté")


func test_route_takes_the_shortest_path_or_nothing() -> void:
	var build: CharacterBuild = _build()
	check_eq(build.route_to(_node("unholy_blade")).size(), 5, "du centre au bord")
	check_eq(build.take_route(_node("unholy_blade")), true, "route prise")
	check_eq(build.route_to(_node("unholy_blade")).size(), 0, "déjà pris")
	check_eq(build.take_route(_node("burning_mind")), false, "trop cher")
	check_eq(build.nodes.size(), 5, "rien de pris à moitié")
	check_eq(build.route_to(_node("zealous_blade")).size(), 2, "depuis le nœud le plus proche")


func test_every_node_is_linked_readable_and_apart() -> void:
	var view: TreeView = TreeView.new()
	view.size = Vector2(600, 684)
	view.show_build(_build())
	for node: TreeNodeData in CATALOG.nodes:
		check_eq(view.node_at(view.node_position(node)), node, node.display_name)
		check_eq(node.icon != null, true, "icône de " + node.display_name)
		check_eq(_build().route_to(node).size() in range(1, CATALOG.points + 1), true, "à portée : " + node.display_name)
		check_eq(CATALOG.weapons.any(func(weapon: WeaponData) -> bool:
			var build: CharacterBuild = _build()
			build.weapon = weapon
			return build.is_useful(node)), true, "utile à une arme : " + node.display_name)
		for other: TreeNodeData in CATALOG.nodes:
			var gap: float = view.node_position(node).distance_to(view.node_position(other))
			check_eq(node == other or gap >= view._radius(node) + view._radius(other), true,
				"%s et %s" % [node.display_name, other.display_name])
	view.free()


func test_devotions_awaken_affinities_and_their_mix_replaces_them() -> void:
	check_eq(_build(["ash_letters"]).affinities().size(), 0, "trop peu")
	check_eq(_build(["ash_letters", "morning_prayer"]).affinities(), [FIRE] as Array[AffinityData], "feu")
	check_eq(_build(["serene_smile", "fair_current"]).affinities(), [WATER] as Array[AffinityData], "eau")
	check_eq(_build(["ash_letters", "incense", "serene_smile", "fair_current"]).affinities(),
		[FERVOR] as Array[AffinityData], "ferveur")
	check_eq(_build(["ash_letters", "morning_prayer", "fevered_reading", "vow", "burning_bush"]).affinities(),
		[RADIANCE] as Array[AffinityData], "radiance")


func test_each_weapon_brings_its_own_skills() -> void:
	var build: CharacterBuild = _build()
	var sword: Array[SkillData] = build.skills()
	build.weapon = CATALOG.weapons[1]
	check_eq(build.weapon.skills.size(), 2, "attaque de base et secondaire")
	check_eq(build.weapon.skills.any(func(skill: SkillData) -> bool: return skill in sword), false, "propres à l'arme")
	check_eq(CombatEntity.new(HERO, Vector2i.ZERO, true, build).skills, build.skills(), "en main du héros")


func test_nodes_only_help_matching_families() -> void:
	var build: CharacterBuild = _build()
	check_eq(build.is_useful(_node("heavy_arm")), false, "gourdin, épée en main")
	check_eq(build.is_useful(_node("long_reach")), true, "allonge, épée en main")
	build.weapon = CATALOG.weapons[1]
	check_eq(build.is_useful(_node("heavy_arm")), true, "gourdin en main")
	check_eq(build.is_useful(_node("long_reach")), false, "allonge, gourdin en main")


func test_build_changes_the_hero() -> void:
	var build: CharacterBuild = _build(["serene_smile", "light_step"])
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


func test_aura_burns_only_those_who_linger() -> void:
	var affinity: AffinityData = _affinity(_status(1, 1))
	affinity.aura_radius = 2
	affinity.aura_delay = 2
	var state: CombatState = _duel(_fighter([affinity], [_modifier(StatModifier.FAITH, 2)]), [Vector2i(4, 2), Vector2i(7, 2)])
	var near: CombatEntity = state.entities[1]
	state.resolve_intents()
	check_eq([near.exposure, near.hp], [1, 50], "un tour ne suffit pas")
	state.start_next_turn()
	check_eq(state.copy().entities[1].exposure, 1, "copie")
	state.resolve_intents()
	check_eq([near.hp, state.entities[2].hp], [48, 50], "le second tour embrase")
	near.cell = Vector2i(7, 6)
	state.resolve_intents()
	check_eq(near.exposure, 0, "s'éloigner remet à zéro")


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
	state.resolve_intents()
	check_eq(enemy.hp, 46, "brûlure")
	state.start_next_turn()
	state.resolve_intents()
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
