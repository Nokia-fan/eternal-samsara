extends RefCounted

const ID := "GT-174"
const SPIRIT := Enums.CardType.BATTLE_SPIRIT

static func bonus(s: GameState,u: UnitInstance) -> Vector2i:
	if not u or u.card_data.card_type != SPIRIT: return Vector2i.ZERO
	if preload("res://core/VehicleGroups.gd").defense_count(s,u) <= 0: return Vector2i.ZERO
	return Vector2i(2,0) if _affects(s,u.owner_id,u) else Vector2i.ZERO

static func blocks_piercing(s: GameState,u: UnitInstance) -> bool:
	return u != null and u.card_data.card_type == SPIRIT and _affects(s,1-u.owner_id,u)

static func _affects(s: GameState,p: int,u: UnitInstance) -> bool:
	if not s or not s.print_mode or u.face_down: return false
	for source: UnitInstance in preload("res://core/M1Units.gd").all_units(s.boards[p]):
		if source.card_data.id != ID or source.face_down or source.is_destroyed(): continue
		if preload("res://core/FantasyDamage.gd").non_keyword_suppressed(s,source): continue
		if u.allows_effect(p,source.card_data,false,"automatic"): return true
	return false
