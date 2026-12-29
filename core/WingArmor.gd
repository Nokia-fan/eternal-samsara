extends RefCounted

const ID := "SP-146"

static func active(u: UnitInstance) -> bool:
	return _controller(u.duel_state(),u,false) >= 0

static func bonus(s: GameState,u: UnitInstance) -> Vector2i:
	return Vector2i(2,2) if _controller(s,u,true) >= 0 else Vector2i.ZERO

static func _controller(s: GameState,u: UnitInstance,requires_wind: bool) -> int:
	if not s or not s.print_mode or u.face_down: return -1
	for entry: Dictionary in u.attached_enchantments:
		var armor: CardData = entry.card
		if armor.id != ID: continue
		var p: int = entry.owner_id
		if requires_wind and s.mana_count(p,Enums.Element.WIND) < 1: continue
		if preload("res://core/EarlyRules.gd").magic_active(s,armor) and u.allows_effect(p,armor,false,"automatic"):
			return p
	return -1
