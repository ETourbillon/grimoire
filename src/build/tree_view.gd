class_name TreeView
extends Control
## Dessine l'arbre en cercle : le départ au centre, les nœuds sur des anneaux de plus en plus spécialisés.
## Il ne montre que des icônes : le détail du nœud touché s'affiche à côté, dans `BuildScreen`.

signal node_tapped(node: TreeNodeData)
signal void_tapped

const COLOR_TAKEN: Color = Color("c9a45c")
const COLOR_OPEN: Color = Color("4a3d66")
const COLOR_CLOSED: Color = Color("241d2f")
const COLOR_LINK: Color = Color("5b4d78")
const COLOR_RING: Color = Color("2a2236")
const COLOR_SELECTED: Color = Color("f4ecff")
const COLOR_INK: Color = Color("16121b")
## Distance au centre de chaque anneau, en part du rayon de l'arbre.
const RINGS: Array[float] = [0.34, 0.56, 0.77, 1.0]
const MARGIN: float = 34.0
const CENTER_RADIUS: float = 30.0
const MAX_ZOOM: float = 1.8
const ZOOM_TIME: float = 0.2
## En deçà, un doigt qui glisse compte encore comme un toucher.
const DRAG_THRESHOLD: float = 14.0
## Un doigt est moins précis qu'une souris : on accepte un toucher un peu à côté.
const TOUCH_MARGIN: float = 14.0
const TITLE_SIZE: int = 20
const ARC_STEPS: int = 16

## Nœud dont le détail est affiché.
var selected: TreeNodeData
## Nœuds à prendre pour atteindre celui qui est affiché.
var route: Array[TreeNodeData] = []

var _build: CharacterBuild
var _zoom: float = 1.0
## Décalage de l'arbre à l'écran, utile seulement une fois zoomé.
var _pan: Vector2 = Vector2.ZERO
var _touches: Dictionary[int, Vector2] = {}
var _touch_start: Vector2 = Vector2.ZERO
var _dragging: bool = false
var _tween: Tween


func _ready() -> void:
	resized.connect(func() -> void: _set_view(1.0, Vector2.ZERO))


func show_build(build: CharacterBuild) -> void:
	_build = build
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if _build == null:
		return
	if event is InputEventScreenTouch:
		_on_touch(event)
	elif event is InputEventScreenDrag and _touches.has(event.index):
		_on_drag(event)


func _on_touch(touch: InputEventScreenTouch) -> void:
	if touch.pressed:
		if _tween != null:
			_tween.kill()
		_touches[touch.index] = touch.position
		# Un second doigt annule le toucher en cours : c'est un pincement.
		_dragging = _touches.size() > 1
		_touch_start = touch.position
		return
	_touches.erase(touch.index)
	if not _touches.is_empty() or _dragging or touch.canceled:
		return
	var node: TreeNodeData = node_at(touch.position)
	if node == null:
		_animate_to(1.0, Vector2.ZERO)
		void_tapped.emit()
		return
	if _zoom < MAX_ZOOM:
		# Le nœud reste sous le doigt : un second toucher au même endroit le confirme.
		_animate_to(MAX_ZOOM, _pan_around(node_position(node), MAX_ZOOM))
	node_tapped.emit(node)


func _on_drag(drag: InputEventScreenDrag) -> void:
	var before: Vector2 = _touches[drag.index]
	if _touches.size() == 1:
		_dragging = _dragging or drag.position.distance_to(_touch_start) > DRAG_THRESHOLD
		if _dragging:
			_set_view(_zoom, _pan + drag.position - before)
	else:
		var other: Vector2 = _touches[_touches.keys().filter(func(index: int) -> bool: return index != drag.index)[0]]
		var zoom: float = clampf(_zoom * drag.position.distance_to(other) / maxf(before.distance_to(other), 1.0), 1.0, MAX_ZOOM)
		_set_view(zoom, _pan_around((drag.position + other) / 2.0, zoom))
	if _dragging:
		_touches[drag.index] = drag.position


## Décalage qui garde ce point de l'écran immobile en passant à ce zoom.
func _pan_around(point: Vector2, zoom: float) -> Vector2:
	var offset: Vector2 = point - size / 2.0
	return offset - (offset - _pan) * zoom / _zoom


func _set_view(zoom: float, pan: Vector2) -> void:
	_zoom = zoom
	_pan = pan.limit_length(minf(size.x, size.y) / 2.0 * (zoom - 1.0))
	queue_redraw()


func _animate_to(zoom: float, pan: Vector2) -> void:
	var from_zoom: float = _zoom
	var from_pan: Vector2 = _pan
	_tween = create_tween()
	_tween.tween_method(func(part: float) -> void:
		_set_view(lerpf(from_zoom, zoom, part), from_pan.lerp(pan, part)), 0.0, 1.0, ZOOM_TIME)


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
	return _center() + Vector2.from_angle(deg_to_rad(node.angle)) * _ring_radius(node.ring)


func _center() -> Vector2:
	return size / 2.0 + _pan


func _ring_radius(ring: int) -> float:
	return RINGS[ring - 1] * (minf(size.x, size.y) / 2.0 - MARGIN) * _zoom


func _radius(node: TreeNodeData) -> float:
	match node.kind:
		TreeNodeData.Kind.SMALL: return 20.0 * _zoom
		TreeNodeData.Kind.NOTABLE: return 25.0 * _zoom
		_: return 30.0 * _zoom


func _draw() -> void:
	if _build == null:
		return
	for ring: int in range(1, RINGS.size() + 1):
		draw_arc(_center(), _ring_radius(ring), 0.0, TAU, 96, COLOR_RING, 2.0, true)
	_draw_links()
	_draw_start()
	for node: TreeNodeData in _build.catalog.nodes:
		_draw_node(node)
	_draw_titles()


func _draw_links() -> void:
	# Les passages les plus clairs en dernier, pour qu'aucun autre ne les coupe.
	var links: Array[Array] = [[], [], []]
	for node: TreeNodeData in _build.catalog.nodes:
		if node.is_root:
			links[_link_rank(null, node)].append(PackedVector2Array([_center(), node_position(node)]))
		for from: TreeNodeData in node.links:
			links[_link_rank(from, node)].append(_arc_between(from, node))
	var colors: Array[Color] = [COLOR_LINK, COLOR_TAKEN, COLOR_SELECTED]
	for rank: int in links.size():
		for link: PackedVector2Array in links[rank]:
			draw_polyline(link, colors[rank], (2.5 if rank == 0 else 5.0) * _zoom, true)


## Un passage s'enroule autour du centre : il contourne ainsi les nœuds des anneaux intérieurs.
func _arc_between(from: TreeNodeData, to: TreeNodeData) -> PackedVector2Array:
	var points: PackedVector2Array = []
	for i: int in ARC_STEPS + 1:
		var part: float = float(i) / ARC_STEPS
		var direction: float = lerp_angle(deg_to_rad(from.angle), deg_to_rad(to.angle), part)
		points.append(_center() + Vector2.from_angle(direction) * lerpf(_ring_radius(from.ring), _ring_radius(to.ring), part))
	return points


## 0 : passage libre, 1 : entre deux nœuds pris, 2 : sur la route vers le nœud affiché.
func _link_rank(from: TreeNodeData, node: TreeNodeData) -> int:
	if from != null and absi(route.find(from) - route.find(node)) == 1 and from in route and node in route:
		return 2
	# La route part du centre, ou d'un seul des nœuds déjà pris.
	if not route.is_empty() and route[0] in [from, node]:
		var start: TreeNodeData = node if route[0] == from else from
		return 2 if start == _route_start() else 0
	return 1 if (from == null or from in _build.nodes) and node in _build.nodes else 0


## Nœud déjà pris d'où part la route, ou null si elle part du centre.
func _route_start() -> TreeNodeData:
	if route[0].is_root:
		return null
	return _build.nodes[_build.nodes.find_custom(func(node: TreeNodeData) -> bool:
		return node in _build.catalog.neighbors(route[0]))]


func _draw_start() -> void:
	var radius: float = CENTER_RADIUS * _zoom
	draw_circle(_center(), radius, COLOR_INK, true, -1.0, true)
	draw_circle(_center(), radius, COLOR_TAKEN, false, 3.0, true)
	_draw_icon(_build.weapon.wielder_sprite, _center(), radius * 1.35, Color.WHITE)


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
	_draw_icon(node.icon, center, radius * 1.25, ink)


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


## Un titre par secteur, dans les coins que le cercle laisse libres. Zoomé, il n'y a plus de coin libre.
func _draw_titles() -> void:
	if _zoom > 1.0:
		return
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
