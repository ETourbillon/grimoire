class_name RunData
extends Resource
## Les règles d'une run : combien de combats, contre qui, et à quel rythme ils durcissent.

@export var encounter: EncounterData
@export var catalog: BuildCatalog
@export var fights: int = 8
## Chaque rencontre est menée par l'un d'eux.
@export var common_enemies: Array[EntityData] = []
## Ceux qui se servent des cadavres : un par rencontre, à partir du deuxième combat.
@export var grave_enemies: Array[EntityData] = []
@export var max_group: int = 5
## À partir de ce combat, l'une des deux rencontres est menée par une élite. La dernière l'est toujours.
@export var first_elite_fight: int = 3
## Hausse des PV et des dégâts des monstres à chaque combat, en pourcentage.
@export var hp_growth: int = 30
@export var damage_growth: int = 18
## Expérience pour le premier niveau. Chaque niveau en demande 1 de plus.
@export var first_level: int = 5
## Puissance donnée par le premier corps d'une famille, puis par les suivants.
@export var flesh_power: Array[int] = [2, 1, 1, 0]
## Après un combat : part des PV manquants rendue, en pourcentage, puis un bonus fixe.
@export var rest_percent: int = 50
@export var rest_flat: int = 4
