extends RefCounted

const ID := "SP-146"

static func active(u: UnitInstance) -> bool:
	return _controller(u.duel_state(),u,false) >= 0

static func bonus(s: GameState,u: UnitInstance) -> Vector2i:
	return Vector2i(2,2) if _controller(s,u,true) >= 0 else Vector2i.ZERO

static func _controller(s: GameState,u: UnitInstance,requires_wind: bool) -> int:
	if not s or not s.print_mode or u.face_down: return -1
	for p in 2:
		if requires_wind and s.mana_count(p,Enums.Element.WIND) < 1: continue
		var board := s.boards[p]
		for slot: int in board.shield_targets:
			if board.shield_targets[slot] != u: continue
			var armor: CardData = board.magic_slots[slot]
			if armor and armor.id == ID and preload("res://core/EarlyRules.gd").magic_active(s,armor) and u.allows_effect(p,armor,false,"automatic"):
				return p
	return -1
