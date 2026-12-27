extends TestSuite

const HERO: EntityData = preload("res://data/entities/hero.tres")
const PROWLER: EntityData = preload("res://data/entities/prowler.tres")


func _state() -> CombatState:
	var state: CombatState = CombatState.new()
	state.grid = SquareGrid.new(Vector2i(8, 8))
	state.entities.append(CombatEntity.new(HERO, Vector2i(2, 2), true))
	for i: int in 2:
		var prowler: CombatEntity = CombatEntity.new(PROWLER, Vector2i(3 + i, 2), false)
		prowler.number = i + 1
		state.entities.append(prowler)
	return state


func _tell(state: CombatState, events: Array[CombatEvent]) -> PackedStringArray:
	var combat_log: CombatLog = CombatLog.new()
	for event: CombatEvent in events:
		combat_log.add(event, state)
	var tags: RegEx = RegEx.create_from_string("\\[[^\\]]*\\]")
	return PackedStringArray(Array(combat_log.lines).map(func(line: String) -> String: return tags.sub(line, "", true)))


func _skill(properties: Dictionary) -> SkillData:
	var skill: SkillData = SkillData.new()
	skill.display_name = "Test"
	for key: String in properties:
		skill.set(key, properties[key])
	return skill


func test_hits_of_one_attack_share_a_line() -> void:
	var state: CombatState = _state()
	var events: Array[CombatEvent] = state.use_skill(0, _skill({"power_ratio": 0.5, "hits": 3}), Vector2i.RIGHT)
	check_eq(_tell(state, events), PackedStringArray(["Héros utilise Test", "  Rôdeur 1 -15 PV (3 coups)"]))


func test_collision_is_told_apart_and_names_both_victims() -> void:
	var state: CombatState = _state()
	var skill: SkillData = _skill({"power_ratio": 0.5, "push": 1, "collision_damage": 4})
	check_eq(_tell(state, state.use_skill(0, skill, Vector2i.RIGHT)), PackedStringArray([
		"Héros utilise Test", "  Rôdeur 1 -5 PV", "  Rôdeur 1 -4 PV (choc)", "  Rôdeur 2 -4 PV (choc)"]))


func test_miss_move_and_death() -> void:
	var state: CombatState = _state()
	check_eq(_tell(state, state.use_skill(0, _skill({}), Vector2i.LEFT)), PackedStringArray(["Héros utilise Test, dans le vide"]))
	check_eq(_tell(state, state.move(0, Vector2i(1, 2))), PackedStringArray(["Héros se déplace de 1 case"]))
	var kill: SkillData = _skill({"power_ratio": 99.0, "reach": 2})
	check_eq(_tell(state, state.use_skill(0, kill, Vector2i.RIGHT))[-1], "  Rôdeur 1 meurt")
