extends RefCounted

## 209.5.d、303.2、601.6–7。手牌规则先选完所有公开对象和战位。中途取消不移动任何牌。
const Rule := preload("res://core/StoneRules.gd")
const R := preload("res://core/M23Effects.gd")
const A := preload("res://core/M23Actions.gd")
const DEF := Enums.ZoneType.DEFENSE_ZONE
const ATK := Enums.ZoneType.ATTACK_ZONE
const KEYS := ["M2-10","M2-25","M2-42","M2-43","M2-46","M2-63","M2-64","M2-65","M2-120","M3-53","M3-68","M3-30"]
const MATERIALS := {"M2-10":3,"M2-43":3,"M2-46":1,"M2-65":3,"M3-68":1}
const VACATE := ["M2-10","M2-65","M3-68"]

static func choices(s: GameState,p: int,c: CardData) -> Dictionary:
	if not s.has_priority(p) or c not in s.hand[p]: return {}
	var id := R.sid(c)
	if id == "M3-30": return preload("res://core/M3Exchange.gd").hand(s,p,c)
	if id == "M2-25": return preload("res://core/M23Tactics.gd").hero(s,p,c)
	return s.with_effect_scope("rule",p,_step.bind(s,p,c,id,[]),false,c)

static func _eligible(s: GameState,p: int,c: CardData,id: String) -> bool:
	if not s.has_priority(p) or c not in s.hand[p]: return false
	if id == "M2-46": return R.meets(s,p,{Enums.Element.LIGHT:1})
	if not s.boards[p].allows_unit(c): return false
	match id:
		"M2-10": return R.meets(s,p,{Enums.Element.FIRE:1,Enums.Element.DARK:1,Enums.Element.NEUTRAL:2})
		"M2-65": return R.meets(s,p,{Enums.Element.DARK:2,Enums.Element.NEUTRAL:3})
		"M3-68": return R.meets(s,p,{Enums.Element.DARK:1,Enums.Element.NEUTRAL:2})
		"M2-63","M2-64":
			if not R.meets(s,p,{Enums.Element.DARK:2,Enums.Element.NEUTRAL:2}) or not s.can_exile_grave(p,p): return false
	return not PrintDuel.placement_options(s,p,c,s.hand[p]).is_empty()

static func _pool(s: GameState,p: int,c: CardData,id: String) -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	match id:
		"M2-42","M2-43","M3-53":
			for i in s.stones[p].size():
				if id == "M2-43" and s.mana_zone[p][i] != Enums.Element.EARTH: continue
				var serial := s.stone_id(p,i)
				if s.can_target_stone(p,serial,p):
					entries.append({"id":serial,"label":"破坏法力石%d"%(i+1)})
		"M2-63","M2-64":
			for i in s.graveyard[p].size():
				var target: CardData = s.graveyard[p][i]
				if not s.can_move_grave(p,target,"removed",p): continue
				if not (A.spell(target,"混乱") if id == "M2-63" else A.spirit(target,"幽冥")): continue
				entries.append({"id":i,"card":target,"label":"移出 · 墓地%d %s"%[i+1,target.card_name]})
		"M2-46","M2-120":
			var retrieve := id == "M2-46"
			for i in s.graveyard[p].size():
				var target: CardData = s.graveyard[p][i]
				if not s.can_move_grave(p,target,"hand" if retrieve else "deck",p): continue
				if retrieve:
					if "机械" not in target.subtypes: continue
				elif not A.spirit(target,"妖精") and not A.spirit(target,"岩石"): continue
				var title := "舍弃戈登，取回" if retrieve else "放到卡组底"
				entries.append({"id":i,"card":target,"label":"%s · 墓地%d %s"%[title,i+1,target.card_name]})
		"M2-10","M2-65","M3-68":
			for u: UnitInstance in A.Members.all_units(s.boards[p]):
				if not A.affects(s,p,c,u,A.SPIRIT,true): continue
				if id == "M2-10" and "紫炎" not in u.card_data.subtypes: continue
				if id == "M3-68" and "幽冥" not in u.card_data.subtypes: continue
				if id != "M2-10" and s.blocks_effect_move(u,p,c): continue
				entries.append({"id":u,"label":("破坏 · " if id == "M2-10" else "移出 · ")+A.place_label(p,u,s)})
	return entries

static func _valid(pool: Array[Dictionary],chosen: Array) -> bool:
	var seen := []
	for item: Dictionary in chosen:
		if item.id in seen or not pool.has(item): return false
		seen.append(item.id)
	return true

static func _step(s: GameState,p: int,c: CardData,id: String,chosen: Array) -> Dictionary:
	if not _eligible(s,p,c,id): return {}
	var need: int = MATERIALS.get(id,2)
	var pool := _pool(s,p,c,id)
	if pool.size() < need or not _valid(pool,chosen): return {}
	var choices := {}
	var full := id in VACATE and PrintDuel.placement_options(s,p,c,s.hand[p]).is_empty()
	if full and not pool.any(func(item: Dictionary) -> bool: return item.id in s.boards[p].face_up_units()): return {}
	if chosen.size() < need:
		for entry: Dictionary in pool:
			if entry in chosen: continue
			var next := chosen+[entry]
			if full and next.size() == need and not next.any(func(item: Dictionary) -> bool: return item.id in s.boards[p].face_up_units()): continue
			var title := "手牌规则 · %s · 第%d张"%[entry.label,next.size()]
			if id == "M2-46":
				choices[title] = Rule.Command.new(_commit.bind(s,p,c,id,next,DEF,-1)).as_callable()
			else:
				choices[title] = Rule.Command.new(Callable(),_step.bind(s,p,c,id,next)).as_callable()
		return choices
	for zone: Enums.ZoneType in [DEF,ATK]:
		for i in 3:
			if not _can_use_slot(s,p,id,chosen,zone,i): continue
			var label := PrintDuel.placement_label(c,zone,i)
			choices[label] = Rule.Command.new(_commit.bind(s,p,c,id,chosen,zone,i)).as_callable()
	return choices

static func _can_use_slot(s: GameState,p: int,id: String,chosen: Array,z: Enums.ZoneType,i: int) -> bool:
	if s.boards[p].is_slot_empty(z,i): return true
	if id not in VACATE: return false
	var base: UnitInstance = (s.boards[p].attack_slots if z == ATK else s.boards[p].defense_slots)[i]
	return chosen.any(func(item: Dictionary) -> bool: return item.id == base)

static func _commit(s: GameState,p: int,c: CardData,id: String,chosen: Array,z: Enums.ZoneType,i: int) -> Dictionary:
	if not _eligible(s,p,c,id) or not _valid(_pool(s,p,c,id),chosen): return {}
	if i != -1 and not _can_use_slot(s,p,id,chosen,z,i): return {}
	s.rule_action_resolved(p)
	match id:
		"M2-42","M2-43","M3-53":
			for entry: Dictionary in chosen:
				var index := s.stone_index(p,entry.id)
				if index < 0 or not s.move_stone_out(p,index,"grave"): return {}
		"M2-46":
			if not s.discard_card(p,c): return {}
			var picked: Dictionary = chosen[0]
			if picked.id < s.graveyard[p].size() and s.graveyard[p][picked.id] == picked.card and s.can_move_grave(p,picked.card,"hand",p):
				s.graveyard[p].remove_at(picked.id)
				s.hand[p].append(picked.card)
			return {}
		"M2-63","M2-64":
			for n in 2:
				var index: int = chosen[n].id
				if n and chosen[0].id < index: index -= 1
				if not s.move_card_to_removed(p,chosen[n].card,"graveyard",index): return {}
		"M2-10","M2-65","M3-68":
			var destroying := id == "M2-10"
			for entry: Dictionary in chosen:
				if not A.Members.leave(s,entry.id,s.graveyard[p] if destroying else s.removed[p],null,destroying,false,p): return {}
		"M2-120":
			# 物理下标从大到小移走，卡组底的顺序仍以选择先后为准。
			s.graveyard[p].remove_at(maxi(chosen[0].id,chosen[1].id))
			s.graveyard[p].remove_at(mini(chosen[0].id,chosen[1].id))
			for entry: Dictionary in chosen: s.deck[p].append(entry.card)
	return PrintDuel._place_by_effect(s,p,c,s.hand[p],z,i,false,Callable())
