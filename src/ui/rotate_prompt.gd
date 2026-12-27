extends CanvasLayer
## Invite à tourner le téléphone : le jeu se joue en paysage uniquement.


func _ready() -> void:
	get_viewport().size_changed.connect(_refresh)
	_refresh()


func _refresh() -> void:
	var size: Vector2 = get_viewport().get_visible_rect().size
	visible = size.y > size.x
