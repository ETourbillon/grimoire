class_name MutationData
extends Resource
## Ce que le bras gagne quand le héros consomme un cadavre.

## ROOT : première mutation d'une famille. TRADEOFF : avec un malus. PLAIN : sans malus. MAJOR : réservée aux élites.
enum Rank { ROOT, TRADEOFF, PLAIN, MAJOR }

## Familles de mutations. Un monstre donne celle de sa propre attaque.
const FAMILIES: Dictionary[StringName, String] = {
	&"reach": "Portée",
	&"slash": "Tranche",
	&"impact": "Choc",
	&"drill": "Vrille",
}
const FAMILY_COLORS: Dictionary[StringName, Color] = {
	&"reach": Color("6fb4ee"),
	&"slash": Color("f2ab3c"),
	&"impact": Color("ee6a52"),
	&"drill": Color("9fdc7c"),
}

@export var display_name: String = ""
@export_multiline var description: String = ""
@export var rank: Rank = Rank.ROOT
## Une mutation hybride n'est proposée qu'une fois ses deux familles consommées.
@export var families: Array[StringName] = []
## Forme que la zone peut prendre grâce à elle. NONE : elle n'en apporte pas.
@export var form: SkillData.Form = SkillData.Form.NONE
## Tags que l'attaque gagne : une lame coupe les ronces, un choc brise les rochers.
@export var tags: Array[StringName] = []
@export var modifiers: Array[StatModifier] = []
