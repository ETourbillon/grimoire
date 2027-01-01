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
## En feu : ses brûlures durent plus longtemps, et enflamment ce qu'elle traverse.
var on_fire: bool = false
## S'est trahie en attaquant ou en étant touchée : ni les herbes ni la vapeur ne la cachent plus ce tour-ci.
var revealed: bool = false
## Nombre de cases où ses pas laisseront encore des traces.
var ash_steps: int = 0
## Réserve des capacités d'affinité, comme l'Éclat de la radiance.
var gauge: int = 0
## Distingue les entités du même type. 0 si elle est seule de son espèce.
var number: int = 0
var hp: int
var ap: int
var mp: int
## Modificateurs venus des réglages du combat. Ceux qu'elle relève les reçoivent aussi.
var extra_modifiers: Array[StatModifier] = []


## Sans build, l'entité se bat avec l'arme et les compétences de ses données.
func _init(entity_data: EntityData, start_cell: Vector2i, player_side: bool, build: CharacterBuild = null,
		settings_modifiers: Array[StatModifier] = []) -> void:
	extra_modifiers = settings_modifiers
	data = entity_data
	cell = start_cell
	is_player = player_side
	weapon = build.weapon if build != null else data.weapon
	modifiers = data.modifiers + (build.modifiers() if build != null else weapon.modifiers) + extra_modifiers
	skills = build.skills() if build != null else data.skills
	if build != null:
		affinities = build.affinities()
		for affinity: AffinityData in affinities:
			skills = skills + affinity.skills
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


func gauge_max() -> int:
	return affinities.reduce(func(total: int, affinity: AffinityData) -> int: return total + affinity.gauge_max, 0)


## Charges de brûlure en cours, tous états de ce type confondus.
func burns() -> int:
	var total: int = 0
	for status: StatusData in statuses:
		if status.is_burn():
			total += statuses[status]
	return total


## Retire des brûlures. L'entité n'est plus en feu quand il n'en reste pas.
func remove_burns(charges: int) -> void:
	for status: StatusData in statuses.keys():
		if status.is_burn():
			var removed: int = mini(charges, statuses[status])
			charges -= removed
			set_charges(status, statuses[status] - removed)


func set_charges(status: StatusData, charges: int) -> void:
	if charges > 0:
		statuses[status] = charges
		return
	statuses.erase(status)
	if status.is_burn():
		on_fire = false


## Charges qui restent une fois les dégâts de l'état infligés.
func charges_after_damage(status: StatusData) -> int:
	if status.is_burn():
		return floori(statuses[status] / 2.0) if on_fire else 0
	return statuses[status] - status.decay if status.decay > 0 else 0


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


## Les états qui blessent s'usent en blessant, les autres au début du tour.
func decay_statuses() -> void:
	for status: StatusData in statuses.keys():
		if status.damage_per_charge == 0:
			set_charges(status, statuses[status] - status.decay if status.decay > 0 else 0)


func copy() -> CombatEntity:
	var other: CombatEntity = CombatEntity.new(data, cell, is_player)
	other.weapon = weapon
	other.modifiers = modifiers
	other.affinities = affinities
	other.skills = skills
	other.exposure = exposure
	other.on_fire = on_fire
	other.revealed = revealed
	other.ash_steps = ash_steps
	other.gauge = gauge
	other.statuses = statuses.duplicate()
	other.number = number
	other.hp = hp
	other.ap = ap
	other.mp = mp
	other.extra_modifiers = extra_modifiers
	return other
