class_name ArmPainter
extends RefCounted
## Dessine le bras du héros d'après ses chiffres : un membre par coup, épais s'il est puissant, au bout taillé selon sa forme.
## Tout est tracé dans le repère du héros, pieds en zéro, tourné vers la droite, puis placé par `place`.

const MAX_LIMBS: int = 10
const SHOULDER: Vector2 = Vector2(0.28, -1.25)
const SEGMENTS: int = 14
const COLOR_OUTLINE: Color = Color("3a1420")
const COLOR_BONE: Color = Color("d9c9a3")
const COLOR_EYE: Color = Color("f6ecda")
const COLOR_BULB: Color = Color("c2566a")


## Hauteur d'une unité de ce repère, pour un héros dessiné à cette hauteur. Son visuel fait 2,55 unités.
static func unit(sprite_height: float) -> float:
	return sprite_height / 2.55


## Le bras tendu vers `targets`, dans le repère du héros. `extension` va de 0, replié, à 1, tendu.
static func draw(canvas: CanvasItem, arm: Arm, place: Transform2D, targets: Array[Vector2], extension: float, alpha: float = 1.0) -> void:
	var count: int = mini(MAX_LIMBS, arm.hits)
	var width: float = minf(0.85, 0.2 + arm.power * 0.009) / sqrt(1.0 + (count - 1) * 0.35)
	for i: int in count:
		var target: Vector2 = targets[i % targets.size()]
		var offset: float = i - (count - 1) / 2.0
		var end: Vector2 = SHOULDER + (Vector2(target.x * 0.93, target.y - 0.45 + offset * 0.16) - SHOULDER) * extension
		var bend: float = -0.45 - 0.16 * targets[0].length() * extension + offset * 0.45
		var hand: Transform2D = _draw_limb(canvas, arm.flesh, place, SHOULDER + Vector2(0, offset * 0.05), end, bend, width, i * 2, alpha)
		_draw_tip(canvas, arm, place * hand.scaled_local(Vector2.ONE * minf(1.1, 0.55 + width * 0.75)), alpha)


## Un ruban qui s'amincit le long d'une courbe, avec ses renflements. Renvoie la position et l'angle de son bout.
static func _draw_limb(canvas: CanvasItem, flesh: Color, place: Transform2D, from: Vector2, to: Vector2, bend: float,
		width: float, twist: float, alpha: float) -> Transform2D:
	var length: float = from.distance_to(to)
	var control: Vector2 = (from + to) / 2.0 + Vector2(0, bend)
	var left: PackedVector2Array = []
	var right: PackedVector2Array = []
	var hand: Transform2D
	for step: int in SEGMENTS + 1:
		var t: float = float(step) / SEGMENTS
		var point: Vector2 = from.lerp(control, t).lerp(control.lerp(to, t), t) + Vector2(0, sin(t * 9.0 + twist) * width * 0.12)
		var along: Vector2 = (control - from).lerp(to - control, t).normalized()
		var side: Vector2 = along.orthogonal() * width * (0.5 + 0.28 * sin(t * PI) + 0.12 * sin(t * (6.0 + length * 2.0) + twist))
		left.append(place * (point + side))
		right.append(place * (point - side))
		hand = Transform2D(along.angle(), point)
	# Un ruban replié sur lui-même ne se remplit pas comme un polygone : on le pose bande par bande.
	var points: PackedVector2Array = left + right
	var indices: PackedInt32Array = []
	var colors: PackedColorArray = []
	colors.resize(points.size())
	colors.fill(Color(flesh, alpha))
	for step: int in SEGMENTS:
		var other: int = step + SEGMENTS + 1
		indices.append_array([step, step + 1, other, step + 1, other + 1, other])
	RenderingServer.canvas_item_add_triangle_array(canvas.get_canvas_item(), indices, points, colors)
	var outline: float = 0.07 * place.get_scale().x
	canvas.draw_polyline(left, Color(COLOR_OUTLINE, alpha), outline, true)
	canvas.draw_polyline(right, Color(COLOR_OUTLINE, alpha), outline, true)
	var spots: int = mini(8, ceili(length) - 1)
	for spot: int in range(1, spots + 1):
		var step: int = roundi(float(spot) / maxf(2.0, length) * SEGMENTS)
		canvas.draw_circle(left[step].lerp(right[step], 0.65), width * 0.13 * place.get_scale().x, Color(flesh.darkened(0.4), alpha), true, -1.0, true)
	return hand


## Lame pour un arc, pointe pour une ligne, œil pour un cercle, masse si elle repousse, griffe sinon.
static func _draw_tip(canvas: CanvasItem, arm: Arm, place: Transform2D, alpha: float) -> void:
	if arm.is_wide() and arm.form == SkillData.Form.ARC:
		_draw_bone(canvas, place, _curve([Vector2(-0.25, 0.2), Vector2(0.3, 0.3), Vector2(0.7, -0.2), Vector2(0.55, -1.3),
			Vector2(1.25, -0.3), Vector2(1, 0.75), Vector2(-0.1, 0.6)]), alpha)
	elif arm.is_wide() and arm.form == SkillData.Form.DISC:
		var size: float = place.get_scale().x
		canvas.draw_circle(place.origin, 0.68 * size, Color(COLOR_OUTLINE, alpha), true, -1.0, true)
		canvas.draw_circle(place.origin, 0.58 * size, Color(COLOR_BULB, alpha), true, -1.0, true)
		canvas.draw_circle(place * Vector2(0.1, -0.1), 0.3 * size, Color(COLOR_EYE, alpha), true, -1.0, true)
		canvas.draw_circle(place * Vector2(0.14, -0.1), 0.13 * size, Color(COLOR_OUTLINE, alpha), true, -1.0, true)
	elif arm.is_wide():
		_draw_bone(canvas, place, [Vector2(-0.2, -0.4), Vector2(1.6, 0), Vector2(-0.2, 0.4)], alpha)
		for ring: Array in [[Vector2(0.15, -0.32), Vector2(0.35, 0.27)], [Vector2(0.55, -0.22), Vector2(0.72, 0.18)], [Vector2(0.95, -0.13), Vector2(1.05, 0.1)]]:
			canvas.draw_line(place * ring[0], place * ring[1], Color(COLOR_OUTLINE, alpha), 0.08 * place.get_scale().x, true)
	elif arm.push > 0:
		_draw_bone(canvas, place, [Vector2(-0.35, -0.45), Vector2(0.1, -0.72), Vector2(0.55, -0.55), Vector2(0.8, -0.1),
			Vector2(0.62, 0.45), Vector2(0.15, 0.7), Vector2(-0.35, 0.45)], alpha)
	else:
		_draw_bone(canvas, place, [Vector2(-0.2, -0.32), Vector2(0.75, -0.18), Vector2(0.1, -0.02), Vector2(0.8, 0.12), Vector2(-0.2, 0.34)], alpha)


static func _draw_bone(canvas: CanvasItem, place: Transform2D, shape: PackedVector2Array, alpha: float) -> void:
	var points: PackedVector2Array = place * shape
	canvas.draw_colored_polygon(points, Color(COLOR_BONE, alpha))
	points.append(points[0])
	canvas.draw_polyline(points, Color(COLOR_OUTLINE, alpha), 0.09 * place.get_scale().x, true)


## Suite de courbes de Bézier cubiques : un point de départ, puis deux poignées et un point par courbe.
static func _curve(points: PackedVector2Array) -> PackedVector2Array:
	var result: PackedVector2Array = [points[0]]
	for start: int in range(0, points.size() - 1, 3):
		for step: int in range(1, 9):
			result.append(points[start].bezier_interpolate(points[start + 1], points[start + 2], points[start + 3], step / 8.0))
	return result
