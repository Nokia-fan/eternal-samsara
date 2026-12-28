extends RefCounted

const Units := preload("res://core/M1Units.gd")
const Act := preload("res://core/ActivatedEffect.gd")
const SPIRIT := Enums.CardType.BATTLE_SPIRIT
const ATK := Enums.ZoneType.ATTACK_ZONE
const DEF := Enums.ZoneType.DEFENSE_ZONE

static func handles(c: CardData) -> bool:
	return c and Units.key(c) in ["M1-144","M1-145","M1-146"]

## 阵型条件统计我方战区内的战魂。载具与法力区本来种类为战魂的石都不能填数。
static func eligible(s: GameState, p: int, c: CardData) -> bool:
	if not handles(c): return false
	var winged := 0
	var machines := 0
	var front := false
	var back := false
	for u: UnitInstance in Units.all_units(s.boards[p]):
		if u.card_data.card_type != SPIRIT: continue
		if "飞马" in u.card_data.subtypes: winged += 1
		if "机械" not in u.card_data.subtypes: continue
		machines += 1
		if u.current_zone == ATK and u.max_dp >= 4: front = true
		if u.current_zone == DEF and "远程" in u.card_data.subtypes: back = true
	match Units.key(c):
		"M1-144": return winged >= 3
		"M1-145": return front and back
		"M1-146": return machines >= 2
	return false

static func attack_from_defense(s: GameState, u: UnitInstance) -> bool:
	var c := s.boards[u.owner_id].formation_slot
	if not c or Units.key(c) != "M1-144" or u.card_data.card_type != SPIRIT or "飞马" not in u.card_data.subtypes: return false
	return eligible(s,u.owner_id,c) and u.allows_effect(u.owner_id,c)

static func protected(s: GameState, u: UnitInstance, controller: int, source: CardData) -> bool:
	if controller == u.owner_id or not source or source.card_type != SPIRIT: return false
	var c := s.boards[u.owner_id].formation_slot
	if not c or Units.key(c) != "M1-146" or u.card_data.card_type != SPIRIT or "机械" not in u.card_data.subtypes: return false
	return eligible(s,u.owner_id,c) and u.allows_effect(u.owner_id,c)

static func activation_options(s: GameState, p: int, c: CardData) -> Dictionary:
	if not c or Units.key(c) != "M1-145" or s.active_player_id != p: return {}
	var b := s.boards[p]
	if b.formation_slot != c or not eligible(s,p,c): return {}
	var serial := b.formation_generation
	var choices := {}
	var n := 0
	for side: int in [1-p,p]:
		for target: UnitInstance in Units.all_units(s.boards[side]):
			if target.card_data.card_type != SPIRIT or not Units.targetable(s,p,c,target): continue
			n += 1
			choices["移出零距离射击 · %s · %d · 5点不可防止神圣伤害" % [Units.label(p,target),n]] = _shoot.bind(s,p,c,serial,target)
	var limit := 2 if c.id == "G2-257" else 1
	return Act.wrap(s,p,"M1-145:%d:%d" % [p,serial],choices,limit,_present.bind(s,p,c,serial))

static func _present(s: GameState, p: int, c: CardData, serial: int) -> bool:
	var b := s.boards[p]
	return s.active_player_id == p and b.formation_slot == c and b.formation_generation == serial

static func _shoot(s: GameState, p: int, c: CardData, serial: int, old: UnitInstance) -> void:
	if not _present(s,p,c,serial): return
	var target := old.current_target()
	if target not in Units.all_units(s.boards[target.owner_id]) or target.card_data.card_type != SPIRIT: return
	if not Units.targetable(s,p,c,target): return
	if not preload("res://core/Formations.gd").move_by_effect(s,p,p): return
	var hit := DamageResolver.hit(s,target,5,null,false,true,true,{},true,true)
	if DamageResolver.apply_hit(s,target,hit):
		Units.leave(s,target,s.graveyard[target.owner_id],null,true)
