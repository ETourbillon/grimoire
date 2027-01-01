class_name CombatEntity
extends RefCounted

const ELITE_EXPERIENCE: int = 3
## En pourcentage de ceux d'un monstre ordinaire.
const ELITE_HP: int = 170
const ELITE_DAMAGE: int = 130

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
## Forme de la zone de ses attaques, et tags que ses mutations leur donnent.
var form: SkillData.Form = SkillData.Form.NONE
var extra_tags: Array[StringName] = []
var elite: bool = false
## PV et dégâts gagnés au fil de la run, en pourcentage. Un sbire relevé les reçoit aussi.
var growth: Vector2i = Vector2i(100, 100)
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


func _init(entity_data: EntityData, start_cell: Vector2i, player_side: bool, build: CharacterBuild = null,
		settings_modifiers: Array[StatModifier] = []) -> void:
	extra_modifiers = settings_modifiers
	data = entity_data
	cell = start_cell
	is_player = player_side
	weapon = data.weapon
	modifiers = data.modifiers + weapon.modifiers + extra_modifiers
	skills = data.skills
	if build != null:
		apply_build(build)
	hp = max_hp()
	refill()


## Prend en compte ce que le héros est devenu, même en plein combat. Ses PV suivent ses PV max.
func apply_build(build: CharacterBuild) -> void:
	var wounds: int = max_hp() - hp
	modifiers = data.modifiers + weapon.modifiers + extra_modifiers + build.modifiers()
	form = build.form
	extra_tags = build.tags()
	affinities = build.affinities()
	skills = data.skills
	for affinity: AffinityData in affinities:
		skills = skills + affinity.skills
	hp = maxi(1, max_hp() - wounds)


func label() -> String:
	var kind: String = data.display_name + (" d'élite" if elite else "")
	return "%s %d" % [kind, number] if number > 0 else kind


## Monstre endurci par la run. Des bonus fixes, pour que Trempé retire bien 1 dégât par charge.
func grow(hp_percent: int, damage_percent: int) -> void:
	growth = Vector2i(hp_percent, damage_percent)
	if elite:
		hp_percent = roundi(hp_percent * ELITE_HP / 100.0)
		damage_percent = roundi(damage_percent * ELITE_DAMAGE / 100.0)
	modifiers = modifiers.duplicate()
	modifiers.append(StatModifier.flat(StatModifier.MAX_HP, roundi(data.max_hp * hp_percent / 100.0) - data.max_hp))
	modifiers.append(StatModifier.flat(StatModifier.DAMAGE_DEALT, roundi(weapon.power * damage_percent / 100.0) - weapon.power))
	hp = max_hp()


func experience() -> int:
	return data.experience * (ELITE_EXPERIENCE if elite else 1)


func skips_turn() -> bool:
	return statuses.keys().any(func(status: StatusData) -> bool: return status.skips_turn)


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
	return maxi(_floor(skill, stat_name), stat(stat_name, skill.get(stat_name), attack_tags(skill)))


## Une attaque qui se partage garde toujours 1 de portée, de zone, de coups et de coût.
func _floor(skill: SkillData, stat_name: StringName) -> int:
	return 1 if skill.shares_power and stat_name in [StatModifier.REACH, StatModifier.ZONE, StatModifier.HITS, StatModifier.AP_COST] else 0


## Malus que ce plancher empêche de payer. Ils se paient en puissance.
func unpaid_penalties(skill: SkillData) -> int:
	var debt: float = 0.0
	for stat_name: StringName in [StatModifier.REACH, StatModifier.ZONE, StatModifier.HITS]:
		var total: float = skill.get(stat_name)
		for modifier: StatModifier in active_modifiers():
			if modifier.stat == stat_name and modifier.applies_to(attack_tags(skill)):
				total += modifier.value
		debt += maxf(0.0, 1.0 - total)
	return roundi(debt)


func attack_tags(skill: SkillData) -> Array[StringName]:
	return weapon.tags + skill.tags + extra_tags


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
		if status.damage_per_charge == 0 and not status.lasts:
			set_charges(status, statuses[status] - status.decay if status.decay > 0 else 0)


func copy() -> CombatEntity:
	var other: CombatEntity = CombatEntity.new(data, cell, is_player)
	other.weapon = weapon
	other.modifiers = modifiers
	other.affinities = affinities
	other.skills = skills
	other.form = form
	other.extra_tags = extra_tags
	other.elite = elite
	other.growth = growth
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
