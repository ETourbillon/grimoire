class_name TreeView
extends Control
## Dessine l'arbre en cercle : le départ au centre, les nœuds sur des anneaux de plus en plus spécialisés.
## Il ne montre que des icônes : le détail du nœud touché s'affiche à côté, dans `BuildScreen`.

signal node_tapped(node: TreeNodeData)

const COLOR_TAKEN: Color = Color("c9a45c")
const COLOR_OPEN: Color = Color("4a3d66")
const COLOR_CLOSED: Color = Color("241d2f")
const COLOR_LINK: Color = Color("5b4d78")
const COLOR_RING: Color = Color("2a2236")
const COLOR_SELECTED: Color = Color("f4ecff")
const COLOR_INK: Color = Color("16121b")
## Distance au centre de chaque anneau, en part du rayon de l'arbre.
const RINGS: Array[float] = [0.36, 0.7, 1.0]
const MARGIN: float = 50.0
const CENTER_RADIUS: float = 38.0
## Un doigt est moins précis qu'une souris : on accepte un toucher un peu à côté.
const TOUCH_MARGIN: float = 14.0
const TITLE_SIZE: int = 20
const ARC_STEPS: int = 16

## Nœud dont le détail est affiché.
var selected: TreeNodeData
## Nœuds à prendre pour atteindre celui qui est affiché.
var route: Array[TreeNodeData] = []

var _build: CharacterBuild


func _ready() -> void:
	resized.connect(queue_redraw)


func show_build(build: CharacterBuild) -> void:
	_build = build
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	var touch: InputEventScreenTouch = event as InputEventScreenTouch
	if _build == null or touch == null or not touch.pressed or touch.index != 0:
		return
	var node: TreeNodeData = node_at(touch.position)
	if node != null:
		node_tapped.emit(node)


## Le nœud sous ce point, ou null.
func node_at(point: Vector2) -> TreeNodeData:
	var nearest: TreeNodeData = null
	var gap: float = TOUCH_MARGIN
	for node: TreeNodeData in _build.catalog.nodes:
		var distance: float = point.distance_to(node_position(node)) - _radius(node)
		if distance <= gap:
			gap = distance
			nearest = node
	return nearest


func node_position(node: TreeNodeData) -> Vector2:
	return size / 2.0 + Vector2.from_angle(deg_to_rad(node.angle)) * _ring_radius(node.ring)


func _ring_radius(ring: int) -> float:
	return RINGS[ring - 1] * (minf(size.x, size.y) / 2.0 - MARGIN)


func _radius(node: TreeNodeData) -> float:
	match node.kind:
		TreeNodeData.Kind.SMALL: return 28.0
		TreeNodeData.Kind.NOTABLE: return 36.0
		_: return 42.0


func _draw() -> void:
	if _build == null:
		return
	for ring: int in range(1, RINGS.size() + 1):
		draw_arc(size / 2.0, _ring_radius(ring), 0.0, TAU, 96, COLOR_RING, 2.0, true)
	_draw_links()
	_draw_center()
	for node: TreeNodeData in _build.catalog.nodes:
		_draw_node(node)
	_draw_titles()


func _draw_links() -> void:
	# Les passages les plus clairs en dernier, pour qu'aucun autre ne les coupe.
	var links: Array[Array] = [[], [], []]
	for node: TreeNodeData in _build.catalog.nodes:
		if node.reached_from.is_empty():
			links[_link_rank(null, node)].append(PackedVector2Array([size / 2.0, node_position(node)]))
		for from: TreeNodeData in node.reached_from:
			links[_link_rank(from, node)].append(_arc_between(from, node))
	var colors: Array[Color] = [COLOR_LINK, COLOR_TAKEN, COLOR_SELECTED]
	for rank: int in links.size():
		for link: PackedVector2Array in links[rank]:
			draw_polyline(link, colors[rank], 3.0 if rank == 0 else 6.0, true)


## Un passage s'enroule autour du centre : il contourne ainsi les nœuds des anneaux intérieurs.
func _arc_between(from: TreeNodeData, to: TreeNodeData) -> PackedVector2Array:
	var points: PackedVector2Array = []
	for i: int in ARC_STEPS + 1:
		var part: float = float(i) / ARC_STEPS
		var direction: float = lerp_angle(deg_to_rad(from.angle), deg_to_rad(to.angle), part)
		points.append(size / 2.0 + Vector2.from_angle(direction) * lerpf(_ring_radius(from.ring), _ring_radius(to.ring), part))
	return points


## 0 : passage libre, 1 : entre deux nœuds pris, 2 : sur la route vers le nœud affiché.
func _link_rank(from: TreeNodeData, node: TreeNodeData) -> int:
	var step: int = route.find(node)
	if step > 0:
		return 2 if route[step - 1] == from else 0
	if from != null and from not in _build.nodes:
		return 0
	if step == 0:
		return 2
	return 1 if node in _build.nodes else 0


func _draw_center() -> void:
	draw_circle(size / 2.0, CENTER_RADIUS, COLOR_INK, true, -1.0, true)
	draw_circle(size / 2.0, CENTER_RADIUS, COLOR_TAKEN, false, 3.0, true)
	_draw_icon(_build.weapon.wielder_sprite, size / 2.0, CENTER_RADIUS * 1.35, Color.WHITE)


func _draw_node(node: TreeNodeData) -> void:
	var taken: bool = node in _build.nodes
	var open: bool = taken or _build.can_take(node)
	var center: Vector2 = node_position(node)
	var radius: float = _radius(node)
	if node == selected:
		_draw_shape(node, center, radius + 8.0, COLOR_SELECTED)
		_draw_shape(node, center, radius + 4.0, COLOR_INK)
	_draw_shape(node, center, radius, COLOR_SELECTED if node in route else COLOR_TAKEN if open else COLOR_LINK)
	_draw_shape(node, center, radius - 3.0, COLOR_TAKEN if taken else COLOR_OPEN if open else COLOR_CLOSED)
	var ink: Color = COLOR_INK if taken else Color.WHITE
	ink.a = 1.0 if _build.is_useful(node) and (open or node in route) else 0.45
	_draw_icon(node.icon, center, radius * 1.2, ink)


## Une clé de voûte se reconnaît à sa forme.
func _draw_shape(node: TreeNodeData, center: Vector2, radius: float, color: Color) -> void:
	if node.kind != TreeNodeData.Kind.KEYSTONE:
		draw_circle(center, radius, color, true, -1.0, true)
		return
	var corners: PackedVector2Array = []
	for i: int in 6:
		corners.append(center + Vector2.from_angle(TAU * (i + 0.5) / 6.0) * radius)
	draw_colored_polygon(corners, color)
	corners.append(corners[0])
	draw_polyline(corners, color, 1.0, true)


func _draw_icon(icon: Texture2D, center: Vector2, side: float, color: Color) -> void:
	if icon != null:
		draw_texture_rect(icon, Rect2(center - Vector2.ONE * side / 2.0, Vector2.ONE * side), false, color)


## Un titre par secteur, dans les coins que le cercle laisse libres.
func _draw_titles() -> void:
	var font: Font = get_theme_default_font()
	var half: float = minf(size.x, size.y) / 2.0
	for i: int in _build.catalog.branches.size():
		var title: String = _build.catalog.branches[i]
		var width: float = font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, TITLE_SIZE).x
		var side: Vector2 = Vector2.from_angle(deg_to_rad(_build.catalog.branch_angle(i))).sign()
		draw_string(font, size / 2.0 + Vector2(
			-half if side.x < 0.0 else half - width,
			font.get_ascent(TITLE_SIZE) - half if side.y < 0.0 else half - font.get_descent(TITLE_SIZE)),
			title, HORIZONTAL_ALIGNMENT_LEFT, -1, TITLE_SIZE)
