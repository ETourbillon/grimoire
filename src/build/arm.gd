class_name Arm
extends RefCounted
## L'attaque du héros, telle que son bras la porte : ses chiffres, son nom et les cases qu'elle touche.

const FORM_NAMES: Dictionary[SkillData.Form, String] = {
	SkillData.Form.LINE: "Ligne",
	SkillData.Form.ARC: "Arc",
	SkillData.Form.DISC: "Cercle",
}

## Couleur de sa chair, selon la dévotion la plus forte.
const FLESH: Color = Color("d9776b")
const FLESH_COLORS: Dictionary[StringName, Color] = {
	StatModifier.FAITH: Color("e8803a"),
	StatModifier.REVELATION: Color("a97fd8"),
	StatModifier.SILENCE: Color("9cc4d2"),
	StatModifier.BEATITUDE: Color("5a94cc"),
}
## Points à partir desquels une dévotion teinte le bras : ceux qui éveillent son élément.
const FLESH_THRESHOLD: int = 2

var flesh: Color = FLESH
var power: int
## Dégâts d'un coup.
var hit: int
var hits: int
var reach: int
var zone: int
var push: int
var cost: int
var form: SkillData.Form
var grid: HexGrid = HexGrid.new(Vector2i(41, 41))
var origin: Vector2i = Vector2i(20, 20)


static func of(hero: EntityData, build: CharacterBuild) -> Arm:
	return of_entity(CombatEntity.new(hero, Vector2i.ZERO, true, build))


static func of_entity(entity: CombatEntity) -> Arm:
	var skill: SkillData = entity.data.skills[0]
	var arm: Arm = Arm.new()
	arm.power = roundi(CombatState.attack_power(entity, skill))
	arm.hit = CombatState.hit_damage(entity, skill)
	arm.hits = entity.skill_stat(skill, StatModifier.HITS)
	arm.reach = entity.skill_stat(skill, StatModifier.REACH)
	arm.zone = entity.skill_stat(skill, StatModifier.ZONE)
	arm.push = entity.skill_stat(skill, StatModifier.PUSH)
	arm.cost = entity.skill_stat(skill, StatModifier.AP_COST)
	arm.form = entity.form
	var strongest: int = FLESH_THRESHOLD - 1
	for devotion: StringName in FLESH_COLORS:
		if entity.stat(devotion, 0) > strongest:
			strongest = entity.stat(devotion, 0)
			arm.flesh = FLESH_COLORS[devotion]
	return arm


## Cases touchées en visant aussi loin que possible vers la droite, autour de `origin`.
func cells() -> Array[Vector2i]:
	return grid.zone(origin, aimed_cell(), form, zone)


## Vrai si l'attaque touche plus d'une case.
func is_wide() -> bool:
	return cells().size() > 1


func aimed_cell() -> Vector2i:
	return origin + Vector2i(1, 0) * reach


func title() -> String:
	var far: bool = reach >= 3
	var name: String = ""
	if not is_wide():
		name = ("Bélier" if far else "Masse") if push > 0 else "Fouet" if far else "Griffes" if hits > 2 else "Moignon"
	elif form == SkillData.Form.ARC:
		name = "Fléau" if push > 1 else "Faux" if far else "Tranchoir"
	elif form == SkillData.Form.DISC:
		name = "Bulbe jeté" if far else "Éclosion"
	else:
		name = "Harpon" if far else "Vrille"
	var feminine: String = "es" if name == "Griffes" else "e" if name in ["Masse", "Faux", "Vrille", "Éclosion"] else ""
	if hits >= 5:
		return "%s grouillant%s" % [name, feminine]
	if power >= 45:
		return "%s colossal%s" % [name, feminine]
	return name


## [libellé, valeur, +1 si plus c'est mieux, -1 sinon]
func figures() -> Array[Array]:
	return [["Dégâts", hit, 1], ["Coups", hits, 1], ["Portée", reach, 1], ["Cases", cells().size(), 1], ["Recul", push, 1], ["PA", cost, -1]]
