class_name CombatEntity
extends RefCounted

var data: EntityData
var cell: Vector2i
var is_player: bool
## Distingue les entités du même type. 0 si elle est seule de son espèce.
var number: int = 0
var hp: int
var ap: int
var mp: int
## Action annoncée pour la prochaine phase ennemie, ou null.
var intent: SkillData = null
var intent_direction: Vector2i = Vector2i.ZERO


func _init(entity_data: EntityData, start_cell: Vector2i, player_side: bool) -> void:
	data = entity_data
	cell = start_cell
	is_player = player_side
	hp = data.max_hp
	refill()


func label() -> String:
	return "%s %d" % [data.display_name, number] if number > 0 else data.display_name


func is_alive() -> bool:
	return hp > 0


func refill() -> void:
	ap = data.max_ap
	mp = data.max_mp


func copy() -> CombatEntity:
	var other: CombatEntity = CombatEntity.new(data, cell, is_player)
	other.number = number
	other.hp = hp
	other.ap = ap
	other.mp = mp
	other.intent = intent
	other.intent_direction = intent_direction
	return other
