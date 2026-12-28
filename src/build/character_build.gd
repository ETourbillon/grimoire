class_name CharacterBuild
extends RefCounted
## L'assemblage choisi par le joueur : une arme et des nœuds de l'arbre.

var catalog: BuildCatalog
var weapon: WeaponData
var nodes: Array[TreeNodeData] = []


func _init(build_catalog: BuildCatalog) -> void:
	catalog = build_catalog
	weapon = catalog.weapons[0]


func points_left() -> int:
	return catalog.points - nodes.size()


func can_take(node: TreeNodeData) -> bool:
	return node not in nodes and points_left() > 0 and _is_reached(node)


func take(node: TreeNodeData) -> bool:
	if not can_take(node):
		return false
	nodes.append(node)
	return true


## Nœuds à prendre pour atteindre celui-ci, lui compris, dans l'ordre et par le plus court chemin.
func route_to(node: TreeNodeData) -> Array[TreeNodeData]:
	if node in nodes:
		return []
	var routes: Array[Array] = [[node]]
	var seen: Array[TreeNodeData] = [node]
	while not routes.is_empty():
		var route: Array = routes.pop_front()
		if _is_reached(route[0]):
			return Array(route, TYPE_OBJECT, &"Resource", TreeNodeData)
		for from: TreeNodeData in route[0].reached_from:
			if from not in seen:
				seen.append(from)
				routes.append([from] + route)
	return []


## Prend un nœud et ceux qui y mènent, ou rien si les points manquent.
func take_route(node: TreeNodeData) -> bool:
	var route: Array[TreeNodeData] = route_to(node)
	if route.is_empty() or route.size() > points_left():
		return false
	nodes.append_array(route)
	return true


## Rend un nœud, avec ceux qu'on ne peut plus atteindre sans lui.
func give_back(node: TreeNodeData) -> void:
	nodes.erase(node)
	var stranded: Array[TreeNodeData] = nodes.filter(func(other: TreeNodeData) -> bool: return not _is_reached(other))
	for other: TreeNodeData in stranded:
		if other in nodes:
			give_back(other)


## Modificateurs de l'arme et de l'arbre, au même format.
func modifiers() -> Array[StatModifier]:
	var result: Array[StatModifier] = weapon.modifiers.duplicate()
	for node: TreeNodeData in nodes:
		result.append_array(node.modifiers)
	return result


func affinities() -> Array[AffinityData]:
	return AffinityData.awakened(catalog.affinities, modifiers())


func _is_reached(node: TreeNodeData) -> bool:
	return node.reached_from.is_empty() or node.reached_from.any(func(from: TreeNodeData) -> bool: return from in nodes)


## Faux si aucun effet du nœud ne sert avec l'arme en main.
func is_useful(node: TreeNodeData) -> bool:
	var foreign: Array[StringName] = []
	for other: WeaponData in catalog.weapons:
		foreign.append_array(other.tags.filter(func(tag: StringName) -> bool: return tag not in weapon.tags))
	return node.modifiers.any(func(modifier: StatModifier) -> bool:
		return not modifier.required_tags.any(func(tag: StringName) -> bool: return tag in foreign))


func copy() -> CharacterBuild:
	var other: CharacterBuild = CharacterBuild.new(catalog)
	other.weapon = weapon
	other.nodes = nodes.duplicate()
	return other
