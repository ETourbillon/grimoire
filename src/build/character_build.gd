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
	var next: Dictionary[TreeNodeData, TreeNodeData] = {node: null}
	var queue: Array[TreeNodeData] = [node]
	while not queue.is_empty():
		var current: TreeNodeData = queue.pop_front()
		if _is_reached(current):
			var route: Array[TreeNodeData] = []
			while current != null:
				route.append(current)
				current = next[current]
			return route
		for neighbor: TreeNodeData in catalog.neighbors(current):
			if not next.has(neighbor):
				next[neighbor] = current
				queue.append(neighbor)
	return []


## Prend un nœud et ceux qui y mènent, ou rien si les points manquent.
func take_route(node: TreeNodeData) -> bool:
	var route: Array[TreeNodeData] = route_to(node)
	if route.is_empty() or route.size() > points_left():
		return false
	nodes.append_array(route)
	return true


## Rend un nœud, avec ceux qui ne sont plus reliés au centre sans lui.
func give_back(node: TreeNodeData) -> void:
	nodes.erase(node)
	var linked: Array[TreeNodeData] = nodes.filter(func(other: TreeNodeData) -> bool: return other.is_root)
	var queue: Array[TreeNodeData] = linked.duplicate()
	while not queue.is_empty():
		for neighbor: TreeNodeData in catalog.neighbors(queue.pop_front()):
			if neighbor in nodes and neighbor not in linked:
				linked.append(neighbor)
				queue.append(neighbor)
	nodes = nodes.filter(func(other: TreeNodeData) -> bool: return other in linked)


## Modificateurs de l'arme et de l'arbre, au même format.
func modifiers() -> Array[StatModifier]:
	var result: Array[StatModifier] = weapon.modifiers.duplicate()
	for node: TreeNodeData in nodes:
		result.append_array(node.modifiers)
	return result


func skills() -> Array[SkillData]:
	return weapon.skills + catalog.common_skills


func affinities() -> Array[AffinityData]:
	return AffinityData.awakened(catalog.affinities, modifiers())


func _is_reached(node: TreeNodeData) -> bool:
	return node.is_root or catalog.neighbors(node).any(func(other: TreeNodeData) -> bool: return other in nodes)


## Faux si aucun effet du nœud ne sert avec les compétences de l'arme en main.
func is_useful(node: TreeNodeData) -> bool:
	return node.modifiers.any(func(modifier: StatModifier) -> bool:
		return modifier.required_tags.is_empty() or skills().any(func(skill: SkillData) -> bool:
			return modifier.applies_to(weapon.tags + skill.tags)))


func copy() -> CharacterBuild:
	var other: CharacterBuild = CharacterBuild.new(catalog)
	other.weapon = weapon
	other.nodes = nodes.duplicate()
	return other
