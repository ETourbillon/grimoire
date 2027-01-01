class_name StatusData
extends Resource
## Un état porté par une entité, en charges cumulables : brûlure, trempé.

@export var display_name: String = ""
@export_multiline var description: String = ""
@export var color: Color = Color.WHITE
## PV perdus par charge à la fin du tour de son porteur, armure ignorée. Les charges sont alors consommées.
@export var damage_per_charge: int = 0
## Charges perdues à chaque tour. 0 : toutes.
@export var decay: int = 0
## Les charges restent jusqu'à ce qu'un effet les retire.
@export var lasts: bool = false
## 0 : sans limite.
@export var max_charges: int = 0
## À ce nombre de charges, l'état laisse place à `becomes`. Tant que celui-ci dure, on ne peut pas le reposer.
@export var becomes_at: int = 0
@export var becomes: StatusData
## Le porteur passe son tour.
@export var skips_turn: bool = false
## Au-delà de ce nombre de charges, le porteur est « en feu » : la moitié seulement est consommée à chaque tour.
## 0 : cet état n'est pas une brûlure.
@export var ignites_above: int = 0
## Effets d'une seule charge.
@export var modifiers: Array[StatModifier] = []
## Effets qui s'ajoutent une seule fois, à partir de `heavy_from` charges.
@export var heavy_from: int = 0
@export var heavy_modifiers: Array[StatModifier] = []


func is_burn() -> bool:
	return ignites_above > 0


func scaled_modifiers(charges: int) -> Array[StatModifier]:
	var result: Array[StatModifier] = []
	for modifier: StatModifier in modifiers:
		result.append(modifier.scaled(charges))
	if heavy_from > 0 and charges >= heavy_from:
		result.append_array(heavy_modifiers)
	return result
