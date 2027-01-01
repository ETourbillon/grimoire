class_name CombatLog
extends RefCounted
## Raconte les événements du combat, une ligne par fait, en BBCode.

const COLOR_LOSS: String = "#ff6b5e"
const COLOR_MUTED: String = "#8f84a3"
const COLOR_GAIN: String = "#9fdc7c"
const COLOR_LIGHTNING: String = "#c79bf2"

var lines: PackedStringArray = []

## Dernier dégât écrit : les coups suivants de la même attaque s'y ajoutent.
var _last_damage: CombatEvent = null
var _damage_total: int = 0
var _damage_hits: int = 0


func start_turn(turn: int) -> void:
	_last_damage = null
	lines.append("[color=%s]— Tour %d —[/color]" % [COLOR_MUTED, turn])


func add_level(level: int) -> void:
	_last_damage = null
	lines.append("[color=%s]Niveau %d : 1 point pour l'arbre[/color]" % [COLOR_GAIN, level])


func add(event: CombatEvent, state: CombatState) -> void:
	if event.hidden:
		return
	var who: String = _name(event.entity, state) if event.entity >= 0 else ""
	if event.kind == CombatEvent.Kind.DAMAGE:
		_add_damage(event, who)
		return
	_last_damage = null
	match event.kind:
		CombatEvent.Kind.MOVE:
			lines.append("%s se déplace de %s" % [who, _cells_text(event.cells.size())])
		CombatEvent.Kind.PUSH:
			lines.append("  %s recule de %s" % [who, _cells_text(event.cells.size())])
		CombatEvent.Kind.SKILL:
			lines.append("%s utilise %s%s" % [who, event.skill.display_name, "" if event.amount > 0 else ", dans le vide"])
		CombatEvent.Kind.STATUS:
			lines.append("  %s : [color=#%s]%s +%d[/color]" % [
				who, event.status.color.to_html(false), event.status.display_name.to_lower(), event.amount])
		CombatEvent.Kind.BLAST:
			lines.append("  [color=%s]Explosion ![/color]" % COLOR_LOSS)
		CombatEvent.Kind.BOLT:
			lines.append("  [color=%s]La foudre saute sur[/color] %s" % [COLOR_LIGHTNING, who])
		CombatEvent.Kind.HEAL:
			lines.append("  %s regagne [color=%s]%d PV[/color]" % [who, COLOR_GAIN, event.amount])
		CombatEvent.Kind.CONSUME:
			lines.append("%s [color=%s]consomme le cadavre[/color] de %s" % [_name(event.source, state), COLOR_LOSS, who])
		CombatEvent.Kind.IGNITE:
			lines.append("  %s [color=%s]prend feu ![/color]" % [who, COLOR_LOSS])
		CombatEvent.Kind.REVEAL:
			lines.append("  %s sort de sa cachette" % who)
		CombatEvent.Kind.STEAM:
			lines.append("  [color=%s]L'eau s'évapore : un nuage de vapeur se forme[/color]" % COLOR_MUTED)
		CombatEvent.Kind.SHARDS:
			lines.append("  [color=%s]Le rocher vole en éclats ![/color]" % COLOR_LOSS)
		CombatEvent.Kind.TERRAIN_HIT:
			lines.append("  [color=%s]%s : -%d[/color]" % [COLOR_MUTED, event.terrain.display_name, event.amount])
		CombatEvent.Kind.TERRAIN:
			_add_terrain(event)
		CombatEvent.Kind.CORPSE_GONE:
			lines.append("  [color=%s]Le cadavre de %s %s :[/color] [color=%s]+%d exp.[/color]" % [COLOR_MUTED,
				state.entities[event.entity].label(), "disparaît" if event.source == -1 else "est détruit", COLOR_GAIN, event.amount])
		CombatEvent.Kind.DEVOUR:
			lines.append("%s [color=%s]dévore un cadavre[/color] et regagne %d PV" % [who, COLOR_LOSS, event.amount])
		CombatEvent.Kind.RAISE:
			lines.append("%s [color=%s]relève un cadavre[/color] : %s" % [_name(event.source, state), COLOR_LOSS, who])
		CombatEvent.Kind.DEATH:
			lines.append("  %s [color=%s]meurt[/color]" % [who, COLOR_LOSS])


## Un incendie touche plusieurs cases d'affilée : une seule ligne suffit.
func _add_terrain(event: CombatEvent) -> void:
	if event.terrain == null:
		return
	var line: String = "  [color=%s]Terrain : %s[/color]" % [COLOR_MUTED, event.terrain.display_name.to_lower()]
	if lines.is_empty() or lines[-1] != line:
		lines.append(line)


func _add_damage(event: CombatEvent, who: String) -> void:
	var same_attack: bool = _last_damage != null and _last_damage.entity == event.entity \
		and _last_damage.source == event.source and _last_damage.cause == event.cause
	if same_attack:
		lines.remove_at(lines.size() - 1)
	else:
		_damage_total = 0
		_damage_hits = 0
	_last_damage = event
	_damage_total += event.amount
	_damage_hits += 1
	var detail: String = " (%d coups)" % _damage_hits if _damage_hits > 1 else ""
	match event.cause:
		CombatEvent.Cause.COLLISION:
			detail = " (choc)"
		CombatEvent.Cause.BLAST:
			detail = " (explosion)"
		CombatEvent.Cause.SHARDS:
			detail = " (éclats)"
		CombatEvent.Cause.THORNS:
			detail = " (ronces)"
		CombatEvent.Cause.LIGHTNING:
			detail = " (foudre)"
		CombatEvent.Cause.STATUS:
			detail = " (%s)" % event.status.display_name.to_lower()
	lines.append("  %s [color=%s]-%d PV[/color]%s" % [who, COLOR_LOSS, _damage_total, detail])


func _name(index: int, state: CombatState) -> String:
	var entity: CombatEntity = state.entities[index]
	return "[color=#%s]%s[/color]" % [entity.data.color.lightened(0.25).to_html(false), entity.label()]


func _cells_text(count: int) -> String:
	return "%d case%s" % [count, "s" if count > 1 else ""]
