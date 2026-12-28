class_name CombatEntity
extends RefCounted

var data: EntityData
var cell: Vector2i
var is_player: bool
var weapon: WeaponData
## Modificateurs permanents : créature, arme et arbre.
var modifiers: Array[StatModifier] = []
var skills: Array[SkillData] = []
var affinities: Array[AffinityData] = []
## Charges de chaque état en cours.
var statuses: Dictionary[StatusData, int] = {}
## Tours de suite finis dans une aura adverse.
var exposure: int = 0
## Distingue les entités du même type. 0 si elle est seule de son espèce.
var number: int = 0
var hp: int
var ap: int
var mp: int
## Action annoncée pour la prochaine phase ennemie, ou null.
var intent: SkillData = null
var intent_direction: Vector2i = Vector2i.ZERO


## Sans build, l'entité se bat avec l'arme et les compétences de ses données.
func _init(entity_data: EntityData, start_cell: Vector2i, player_side: bool, build: CharacterBuild = null) -> void:
	data = entity_data
	cell = start_cell
	is_player = player_side
	weapon = build.weapon if build != null else data.weapon
	modifiers = data.modifiers + (build.modifiers() if build != null else weapon.modifiers)
	skills = build.skills() if build != null else data.skills
	if build != null:
		affinities = build.affinities()
	hp = max_hp()
	refill()


func label() -> String:
	return "%s %d" % [data.display_name, number] if number > 0 else data.display_name


func sprite() -> Texture2D:
	return weapon.wielder_sprite if weapon.wielder_sprite != null else data.sprite


func is_alive() -> bool:
	return hp > 0


func refill() -> void:
	ap = max_ap()
	mp = max_mp()


func max_hp() -> int:
	return stat(StatModifier.MAX_HP, data.max_hp)


func max_ap() -> int:
	return stat(StatModifier.MAX_AP, data.max_ap)


func max_mp() -> int:
	return stat(StatModifier.MAX_MP, data.max_mp)


func stat(stat_name: StringName, base: float, tags: Array[StringName] = []) -> int:
	return roundi(StatModifier.resolve(base, stat_name, active_modifiers(), tags))


## Valeur d'une propriété de compétence (coût, portée, coups…) entre les mains de cette entité.
func skill_stat(skill: SkillData, stat_name: StringName) -> int:
	return stat(stat_name, skill.get(stat_name), attack_tags(skill))


func attack_tags(skill: SkillData) -> Array[StringName]:
	return weapon.tags + skill.tags


func active_modifiers() -> Array[StatModifier]:
	if statuses.is_empty():
		return modifiers
	var result: Array[StatModifier] = modifiers.duplicate()
	for status: StatusData in statuses:
		result.append_array(status.scaled_modifiers(statuses[status]))
	return result


func decay_statuses() -> void:
	for status: StatusData in statuses.keys():
		statuses[status] -= status.decay if status.decay > 0 else statuses[status]
		if statuses[status] <= 0:
			statuses.erase(status)


func copy() -> CombatEntity:
	var other: CombatEntity = CombatEntity.new(data, cell, is_player)
	other.weapon = weapon
	other.modifiers = modifiers
	other.affinities = affinities
	other.skills = skills
	other.exposure = exposure
	other.statuses = statuses.duplicate()
	other.number = number
	other.hp = hp
	other.ap = ap
	other.mp = mp
	other.intent = intent
	other.intent_direction = intent_direction
	return other
