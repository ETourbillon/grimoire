class_name TouchGesture
extends RefCounted
## Distingue, dans une suite d'événements tactiles, un toucher, un glissement et un pincement.

signal tapped(point: Vector2)
signal dragged(motion: Vector2)
## `ratio` : écart entre les deux doigts, rapporté au précédent.
signal pinched(center: Vector2, ratio: float)

## En deçà, un doigt qui glisse compte encore comme un toucher.
const DRAG_THRESHOLD: float = 14.0

var _touches: Dictionary[int, Vector2] = {}
var _start: Vector2 = Vector2.ZERO
var _dragging: bool = false


## Vrai si l'événement est tactile, et donc pris en compte ici.
func handle(event: InputEvent) -> bool:
	if event is InputEventScreenTouch:
		_on_touch(event)
		return true
	if event is InputEventScreenDrag and _touches.has(event.index):
		_on_drag(event)
		return true
	return false


func _on_touch(touch: InputEventScreenTouch) -> void:
	if touch.pressed:
		_touches[touch.index] = touch.position
		# Un second doigt annule le toucher en cours : c'est un pincement.
		_dragging = _touches.size() > 1
		_start = touch.position
		return
	var known: bool = _touches.erase(touch.index)
	if known and _touches.is_empty() and not _dragging and not touch.canceled:
		tapped.emit(touch.position)


func _on_drag(drag: InputEventScreenDrag) -> void:
	var before: Vector2 = _touches[drag.index]
	if _touches.size() == 1:
		_dragging = _dragging or drag.position.distance_to(_start) > DRAG_THRESHOLD
		if _dragging:
			dragged.emit(drag.position - before)
	else:
		var other: Vector2 = _touches[_touches.keys().filter(func(index: int) -> bool: return index != drag.index)[0]]
		pinched.emit((drag.position + other) / 2.0, drag.position.distance_to(other) / maxf(before.distance_to(other), 1.0))
	if _dragging:
		_touches[drag.index] = drag.position
