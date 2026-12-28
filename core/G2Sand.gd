extends RefCounted

## 猎戈利的四张甲系是公开对象，在宣言时按回底顺序指定。
## 虫巢只移动已经在场的法力石。它移到战区时没有「进场」事件。
const Targets := preload("res://core/G2Targets.gd")
const Units := preload("res://core/M1Units.gd")
const Costs := preload("res://core/M23Effects.gd")
const ATK := Enums.ZoneType.ATTACK_ZONE
const DEF := Enums.ZoneType.DEFENSE_ZONE
const EARTH := Enums.Element.EARTH
const NEUTRAL := Enums.Element.NEUTRAL

static func abilities(s: GameState, u: UnitInstance) -> Dictionary:
	if not u.has_skill("G2-81"): return {}
	return Units.activation(s,u,"甲系",_armor(s,u,[]))

static func _armor(s: GameState, u: UnitInstance, selected: Array) -> Dictionary:
	var p := u.owner_id
	var grave: Array = s.graveyard[p]
	var out := {}
	var seen := {}
	for i in grave.size():
		var c: CardData = grave[i]
		if c.card_type != Targets.SPIRIT or "甲系" not in c.subtypes: continue
		seen[c] = int(seen.get(c,0))+1
		if not s.can_move_grave(p,c,"deck",p): continue
		var item := {"card":c,"copy":seen[c]}
		if item in selected: continue
		var next := selected + [item]
		var label := "甲系回底 %d/4 · 墓地%d · %s" % [next.size(),i+1,c.card_name]
		if next.size() < 4:
			out[label] = EffectChain.preselect(_armor.bind(s,u,next))
		else:
			out[label] = _return_armor.bind(s,p,u,next)
	return out if out.size()+selected.size() >= 4 else {}

static func _return_armor(s: GameState, p: int, u: UnitInstance, selected: Array) -> void:
	# 303.5、826.2。部分丢失仍处理其余对象，不再给予后半段修正。
	var valid: Array[CardData] = []
	for item: Dictionary in selected:
		var c: CardData = item.card
		if s.graveyard[p].count(c) >= item.copy and s.can_move_grave(p,c,"deck",p): valid.append(c)
	for c in valid:
		s.graveyard[p].erase(c)
		s.deck[p].append(c)
	if valid.size() != 4: return
	var current := u.current_target()
	if not Targets.present(s,current): return
	PrintDuel._m1_apply_temp_stats(s,current,4,4)
	current.temporary_enemy_spirit_immunity = true
	current.temporary_unpreventable = true

static func _ready(s: GameState, p: int) -> bool:
	return Costs.meets(s,p,{EARTH:2,NEUTRAL:2}) or Targets.expensive(s,1-p,6)

static func _sand(c: CardData) -> bool:
	return c and c.total_cost <= 4 and "沙怒" in c.subtypes

static func nest(s: GameState, p: int, slot: int, c: CardData) -> Dictionary:
	var board := s.boards[p]
	if slot < 0 or slot >= board.magic_slots.size() or board.magic_slots[slot] != c: return {}
	if not _ready(s,p) or not s.has_priority(p): return {}
	var options := {}
	for i in s.stones[p].size():
		var stone: CardData = s.stones[p][i]
		if not _sand(stone) or not board.allows_unit(stone): continue
		var serial := s.stone_id(p,i)
		if not s.can_target_stone(p,serial,p): continue
		for zone: Enums.ZoneType in [ATK,DEF]:
			for pos in 3:
				if not board.is_slot_empty(zone,pos): continue
				var label := "槽%d · 沙怒 · 法力石%d %s → %s区%d" % [
					slot+1,i+1,stone.card_name,"攻击" if zone == ATK else "防守",pos+1]
				options[label] = _summon.bind(s,p,c,serial,stone,zone,pos)
	var item := {"zone":"magic","card":c,"index":slot,"generation":board.magic_generation[slot]}
	return preload("res://core/EarlyRules.gd").activated(s,p,c,null,item,options,"虫巢",5)

static func _summon(s: GameState, p: int, c: CardData, serial: int, stone: CardData, zone: Enums.ZoneType, pos: int) -> void:
	var i := s.stone_index(p,serial)
	if i < 0 or i >= s.mana_zone[p].size() or s.stones[p][i] != stone: return
	if not _sand(stone) or not s.can_target_stone(p,serial,p): return
	var board := s.boards[p]
	if not board.allows_unit(stone) or not board.is_slot_empty(zone,pos): return
	var u := UnitInstance.new(stone,p,pos,zone)
	if not board.place_unit(u,zone,pos): return
	s.take_stone(p,i,u)
	if not preload("res://core/PrintStoneEntry.gd").deck_immune_to_magic_and_stones(s,p):
		PrintDuel._put_top_into_mana(s,p)
