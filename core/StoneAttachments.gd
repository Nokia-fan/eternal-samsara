extends RefCounted

## 结界的基础卡在战区用单位实例标识，在法力区用本次进区编号标识。
const SPIRIT := Enums.CardType.BATTLE_SPIRIT
const ATK := Enums.ZoneType.ATTACK_ZONE
const DEF := Enums.ZoneType.DEFENSE_ZONE
const WATER := Enums.Element.WATER
const WIND := Enums.Element.WIND
const FIRE := Enums.Element.FIRE

static func choices(s: GameState, p: int, serial: int, c: CardData) -> Dictionary:
	var board := s.boards[p]
	var m := s.available_mana(p)
	var options := {}
	match c.id:
		"M9-16":
			if m.count(WATER) < 2 or board.sea_replaces_magic or board.has_sanctuary(): return {}
			for zone: String in ["hand","graveyard"]:
				for heart: CardData in (s.hand_for_stone(p) if zone == "hand" else s.graveyard[p]):
					if heart.card_name == "传承之心":
						options["结界 · %s · %s %s" % ["手牌" if zone == "hand" else "墓地",heart.card_name,heart.id]] = _heart_targets.bind(s,p,heart,zone,-1)
		"M9-21":
			if s.mana_count(p,WIND) < 2: return {}
			for slot in board.magic_slots.size():
				var heart: CardData = board.magic_slots[slot]
				if not heart or heart.card_name != "传承之心": continue
				options.merge(_heart_targets(s,p,heart,"magic",slot))
		"S8-07":
			if m.count(FIRE) < 2 or s.mana_count(p) < 4 or board.sea_replaces_magic or board.has_magic_named(c.card_name): return {}
			if not board.has_unit_named("人王—伏羲") and (board.attack_slots.has(null) or board.defense_slots.has(null)):
				options["检视卡组 · 放置人王—伏羲并结界万象"] = _search_king.bind(s,p,serial,c)
		"S8-73","S8-73v1","AS-04":
			if c.id == "AS-04" and s.mana_count(p,WIND) < 2: return {}
			for target: UnitInstance in board.face_up_units():
				if _can_equip(p,target):
					options["结界于"+PrintDuel.Stones._label(p,target)] = _equip.bind(s,p,serial,c,target)
	return options

static func _heart_targets(s: GameState, p: int, heart: CardData, zone: String, slot: int) -> Dictionary:
	var board := s.boards[p]
	var opts := {}
	for u: UnitInstance in board.face_up_units():
		if "遗迹兽" not in u.card_data.subtypes or board.shield_targets.get(slot) == u: continue
		if not u.allows_effect(p,null,true) or u.card_data.id.begins_with("TOKEN-"): continue
		opts["结界于"+PrintDuel.Stones._label(p,u)] = _link_heart.bind(s,p,heart,zone,slot,u,-1)
	for i in s.stones[p].size():
		var stone: CardData = s.stones[p][i]
		var serial := s.stone_id(p,i)
		if "遗迹兽" not in stone.subtypes or board.shield_stones.get(slot) == serial: continue
		opts["结界于法力石%d · %s" % [i+1,stone.card_name]] = _link_heart.bind(s,p,heart,zone,slot,null,serial)
	return opts

static func _link_heart(s: GameState, p: int, heart: CardData, zone: String, slot: int, unit: UnitInstance, serial: int) -> void:
	var b := s.boards[p]
	if unit:
		if unit not in b.face_up_units() or not unit.allows_effect(p,null,true) or "遗迹兽" not in unit.card_data.subtypes: return
	elif s.stone_index(p,serial) < 0: return
	if zone == "magic":
		if b.magic_slots[slot] != heart or (unit and b.shield_targets.get(slot) == unit) or (serial >= 0 and b.shield_stones.get(slot) == serial): return
		b.remove_magic(slot)
	else:
		var source := s.hand_for_stone(p) if zone == "hand" else s.graveyard[p]
		slot = b.next_magic_slot()
		if slot < 0 or b.has_sanctuary() or heart not in source: return
		source.erase(heart)
	b.place_magic(heart,slot)
	b.shield_stat_applied[slot] = false
	if unit: b.shield_targets[slot] = unit
	else: b.shield_stones[slot] = serial

static func _can_equip(p: int, u: UnitInstance) -> bool:
	if u.card_data.card_type != SPIRIT or "圆桌骑士" not in u.card_data.subtypes: return false
	if not u.allows_effect(p,null,true) or u.attached_arms.size() >= 2: return false
	for arm: Dictionary in u.attached_arms:
		if arm.card.id in ["S8-73","S8-73v1","AS-04"]: return false
	return true

static func _equip(s: GameState, p: int, serial: int, card: CardData, host: UnitInstance) -> void:
	if host not in s.boards[p].face_up_units() or not _can_equip(p,host): return
	var idx := s.stone_index(p,serial)
	var owner := s.stone_owner(p,idx)
	if not s.take_stone(p,idx,null,true): return
	PrintDuel.attach_arm(host,card,owner,null,s)
	s.check_arm_hosts(p)
	if card.id != "AS-04": PrintDuel._put_top_into_mana(s,p)

static func _search_king(s: GameState, p: int, serial: int, spell: CardData) -> Dictionary:
	var options := {}
	var b := s.boards[p]
	if b.sea_replaces_magic or b.has_magic_named(spell.card_name): return {}
	for king: CardData in s.deck[p]:
		if king.id != "S8-09" or not b.allows_unit(king): continue
		for z: Enums.ZoneType in [ATK,DEF]:
			for i in 3:
				if b.is_slot_empty(z,i):
					options["放置人王—伏羲 · %s区%d" % ["攻击" if z == ATK else "防守",i+1]] = _place_king.bind(s,p,serial,spell,king,z,i)
		break
	if options.is_empty(): s.deck[p].shuffle()
	return options

static func _place_king(s: GameState, p: int, serial: int, spell: CardData, king: CardData, z: Enums.ZoneType, i: int) -> void:
	var b := s.boards[p]
	var slot := b.next_magic_slot()
	if king not in s.deck[p] or slot < 0 or not b.is_slot_empty(z,i) or not b.allows_unit(king): return
	PrintDuel._place_by_effect(s,p,king,s.deck[p],z,i,false,Callable())
	s.deck[p].shuffle()
	if s.take_stone(p,s.stone_index(p,serial)):
		b.place_magic(spell,slot)
		b.shield_targets[slot] = b.attack_slots[i] if z == ATK else b.defense_slots[i]
		b.shield_stat_applied[slot] = false
