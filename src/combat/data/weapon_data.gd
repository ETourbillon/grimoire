class_name WeaponData
extends Resource
## La matière d'une attaque : puissance et tags, dont le type de dégâts. Elle apporte aussi ses compétences.

@export var display_name: String = ""
@export_multiline var description: String = ""
@export var power: int = 10
@export var tags: Array[StringName] = []
## Attaque de base, signature de l'arme, puis compétence secondaire. Vide pour les armes des ennemis.
@export var skills: Array[SkillData] = []
@export var modifiers: Array[StatModifier] = []
## Visuel du héros avec cette arme en main. Vide pour les armes des ennemis.
@export var wielder_sprite: Texture2D
