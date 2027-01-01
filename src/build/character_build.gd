class_name CharacterBuild
extends RefCounted
## Ce que le héros est devenu : son niveau, les nœuds de son arbre et les mutations de son bras.

## Puissance gagnée à chaque niveau.
const POWER_PER_LEVEL: int = 2

var catalog: BuildCatalog
## Chaque niveau donne aussi un point pour l'arbre.
var level: int = 0
var nodes: Array[TreeNodeData] = []
var mutations: Array[MutationData] = []
## Puissance tirée des corps consommés, en plus de leurs mutations.
var flesh: int = 0
## Forme choisie parmi celles que les mutations ont apportées.
var form: SkillData.Form = SkillData.Form.NONE


func _init(build_catalog: BuildCatalog) -> void:
	catalog = build_catalog


func points_left() -> int:
	return level - nodes.size()


## Nœuds à prendre pour atteindre celui-ci, lui compris, dans l'ordre et par le plus court chemin.
func route_to(node: TreeNodeData) -> Array[TreeNodeData]:
	if node in nodes:
		return []
	var next: Dictionary[TreeNodeData, TreeNodeData] = {node: null}
	var queue: Array[TreeNodeData] = [node]
	while not queue.is_empty():
		var current: TreeNodeData = queue.pop_front()
		if is_reached(current):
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


## Prend un nœud et ceux qui y mènent, ou rien si les points manquent. Un nœud pris ne se rend pas.
func take_route(node: TreeNodeData) -> bool:
	var route: Array[TreeNodeData] = route_to(node)
	if route.is_empty() or route.size() > points_left():
		return false
	nodes.append_array(route)
	return true


func is_reached(node: TreeNodeData) -> bool:
	return node.is_root or catalog.neighbors(node).any(func(other: TreeNodeData) -> bool: return other in nodes)


func mutate(mutation: MutationData) -> void:
	mutations.append(mutation)
	if mutation.form != SkillData.Form.NONE:
		form = mutation.form


## Formes que le bras peut prendre, dans l'ordre où il les a gagnées.
func forms() -> Array[SkillData.Form]:
	var result: Array[SkillData.Form] = []
	for mutation: MutationData in mutations:
		if mutation.form != SkillData.Form.NONE and mutation.form not in result:
			result.append(mutation.form)
	return result


func modifiers() -> Array[StatModifier]:
	var power: StatModifier = StatModifier.new()
	power.value = level * POWER_PER_LEVEL + flesh
	var result: Array[StatModifier] = [power]
	for node: TreeNodeData in nodes:
		result.append_array(node.modifiers)
	for mutation: MutationData in mutations:
		result.append_array(mutation.modifiers)
	return result


func tags() -> Array[StringName]:
	var result: Array[StringName] = []
	for mutation: MutationData in mutations:
		result.append_array(mutation.tags)
	return result


func affinities() -> Array[AffinityData]:
	return AffinityData.awakened(catalog.affinities, modifiers())


func copy() -> CharacterBuild:
	var other: CharacterBuild = CharacterBuild.new(catalog)
	other.level = level
	other.nodes = nodes.duplicate()
	other.mutations = mutations.duplicate()
	other.flesh = flesh
	other.form = form
	return other
