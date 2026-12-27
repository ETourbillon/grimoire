class_name StatusData
extends Resource
## Un état porté par une entité, en charges cumulables : brûlure, trempé.

@export var display_name: String = ""
@export_multiline var description: String = ""
@export var color: Color = Color.WHITE
## PV perdus par charge à la fin du tour du joueur, armure ignorée.
@export var damage_per_charge: int = 0
## Charges perdues à chaque nouveau tour. 0 : toutes.
@export var decay: int = 0
## Effets d'une seule charge.
@export var modifiers: Array[StatModifier] = []


func scaled_modifiers(charges: int) -> Array[StatModifier]:
	var result: Array[StatModifier] = []
	for modifier: StatModifier in modifiers:
		result.append(modifier.scaled(charges))
	return result
