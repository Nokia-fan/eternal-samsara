extends RefCounted

## 209.5、304.1.e、804。进场只登记时点，结算到它时才查看手牌和墓地。
const SUN := "P3-S09"
const ZUO := "SP-113"
const LING := "M13-19"
const GUAN := "M14-25"
const PARTS := ["M14-26","M14-27"]
const BLADE := "M14-28"
const SPIRIT := Enums.CardType.BATTLE_SPIRIT
const Rules := preload("res://core/StoneRules.gd")

static func _mana(s: GameState,p: int,element: Enums.Element) -> bool:
	return s.has_priority(p) and s.mana_count(p) >= 4 and s.mana_count(p,element) >= 2

static func _ling_target(s: GameState,p: int,c: CardData,u: UnitInstance) -> bool:
	return _mana(s,p,Enums.Element.WATER) and not s.used.has("ling:%d" % p) and c in s.hand[p] \
		and u in s.boards[p].face_up_units() and is_spirit(u.card_data) and u.current_ap >= 3 \
		and not s.blocks_effect_move(u,p,c) and u.allows_effect(p,c,false,"rule") and s.boards[p].allows_unit(c)

static func ling_choices(s: GameState,p: int,c: CardData) -> Dictionary:
	var choices := {}
	for u: UnitInstance in s.boards[p].face_up_units():
		if not _ling_target(s,p,c,u): continue
		var zone := "攻" if u.current_zone == Enums.ZoneType.ATTACK_ZONE else "防"
		var label := "规则 · 水2无2 · 凌操替换%s%d %s" % [zone,u.slot_index+1,u.card_data.card_name]
		choices[label] = Rules.Command.new(_ling_swap.bind(s,p,c,u,s.current_turn)).as_callable()
	return choices

static func _ling_swap(s: GameState,p: int,c: CardData,u: UnitInstance,turn: int) -> void:
	if s.current_turn != turn or not _ling_target(s,p,c,u): return
	var old := u.card_data
	s.hand[p].erase(c)
	if old.is_extra_deck:
		var owner := u.true_owner()
		s.removed[owner].append(old)
		s.queue_banish_trigger(owner,old,"field")
	else:
		s.hand[u.true_owner()].append(old)
	s.used["ling:%d" % p] = true
	PrintDuel.Stones.replace_print(s,u,c)
	u.original_owner_id = p
	u.entered_turn = s.current_turn
	s.rule_action_resolved(p)
	PrintDuel.queue_placement_entry(s,u)
	if u.is_destroyed(): s.leave_field(u,s.graveyard[p])

static func guan_choices(s: GameState,p: int,c: CardData,host: UnitInstance = null) -> Dictionary:
	if not _mana(s,p,Enums.Element.WIND): return {}
	if host:
		if not _guan_host(s,p,c,host): return {}
	elif c not in s.graveyard[p] or not s.can_exile_grave(p,p) or not s.can_move_grave(p,c): return {}
	var blade := CardDatabase.get_card(BLADE)
	if not s.boards[p].allows_unit(blade): return {}
	var choices := {}
	var materials := {}
	for u: UnitInstance in s.boards[p].face_up_units():
		if u.card_data.id in PARTS and _guan_host(s,p,c,u):
			var zone := "攻" if u.current_zone == Enums.ZoneType.ATTACK_ZONE else "防"
			materials["场上%s%d %s" % [zone,u.slot_index+1,u.card_data.card_name]] = [u.card_data,u]
	for part: CardData in s.graveyard[p]:
		if part.id in PARTS and s.can_exile_grave(p,p) and s.can_move_grave(p,part): materials["墓地 "+part.card_name] = [part,null]
	for label: String in materials:
		var part: CardData = materials[label][0]
		var unit: UnitInstance = materials[label][1]
		for pile_name: String in ["手牌","卡组"]:
			var pile := s.hand[p] if pile_name == "手牌" else s.deck[p]
			if (pile_name == "手牌" and blade not in pile) or not s.can_enter_from(p,blade,"hand" if pile_name == "手牌" else "deck"): continue
			for zone: Enums.ZoneType in [Enums.ZoneType.ATTACK_ZONE,Enums.ZoneType.DEFENSE_ZONE]:
				for slot in 3:
					if not _guan_slot(s,p,host,unit,zone,slot): continue
					var title := "风2无2 · 移出关羽与%s · %s%s" % [label,pile_name,PrintDuel.placement_label(blade,zone,slot)]
					choices[title] = Rules.Command.new(_guan_place.bind(s,p,c,host,part,unit,blade,pile_name,zone,slot,s.current_turn)).as_callable()
	return choices

static func _guan_host(s: GameState,p: int,c: CardData,u: UnitInstance) -> bool:
	return u in s.boards[p].face_up_units() and not s.blocks_effect_move(u,p,c) and u.allows_effect(p,c,false,"rule")

static func _guan_slot(s: GameState,p: int,host: UnitInstance,part: UnitInstance,zone: Enums.ZoneType,slot: int) -> bool:
	if s.boards[p].is_slot_empty(zone,slot): return true
	for unit: UnitInstance in [host,part]:
		if unit and unit.current_zone == zone and unit.slot_index == slot: return true
	return false

static func _guan_place(s: GameState,p: int,c: CardData,host: UnitInstance,part: CardData,unit: UnitInstance,blade: CardData,pile_name: String,zone: Enums.ZoneType,slot: int,turn: int) -> void:
	if s.current_turn != turn or not _mana(s,p,Enums.Element.WIND): return
	var pile := s.hand[p] if pile_name == "手牌" else s.deck[p]
	if (pile_name == "手牌" and blade not in pile) or not s.boards[p].allows_unit(blade) or not _guan_slot(s,p,host,unit,zone,slot): return
	if not s.can_enter_from(p,blade,"hand" if pile_name == "手牌" else "deck"): return
	for pair: Array in [[c,host],[part,unit]]:
		var material: CardData = pair[0]
		var target: UnitInstance = pair[1]
		if target:
			if target.card_data != material or not _guan_host(s,p,c,target): return
		elif material not in s.graveyard[p] or not s.can_exile_grave(p,p) or not s.can_move_grave(p,material): return
	for pair: Array in [[c,host],[part,unit]]:
		var target: UnitInstance = pair[1]
		if target: s.leave_field(target,s.removed[p],null,false,false,p)
		else: s.move_card_to_removed(p,pair[0],"graveyard")
	PrintDuel._place_by_effect(s,p,blade,pile,zone,slot,false,Callable())
	if pile_name == "卡组": pile.shuffle()
	s.rule_action_resolved(p)

static func is_spirit(c: CardData) -> bool:
	return c != null and c.card_type == SPIRIT and "三国" in c.subtypes

static func on_entry(s: GameState, u: UnitInstance) -> void:
	if not s.print_mode or u.face_down or not is_spirit(u.card_data): return
	var p := u.owner_id
	var sun := CardDatabase.get_card(SUN)
	# 朱然等先结算自身进场效果。此时孙尚香仍可能在卡组里。
	if not sun or s.stones[p].is_empty(): return
	if sun not in s.hand[p] and sun not in s.graveyard[p] and sun not in s.deck[p]: return
	if not s.stones[p].any(func(c: CardData) -> bool: return c != null and c.card_name != sun.card_name): return
	s.pending_leave_triggers.append({"kind":"sun_exchange","owner_id":p,"card":sun,"entered":u.card_data})

static func _target(s: GameState, p: int, i: int, sun: CardData) -> bool:
	if i < 0 or i >= s.stones[p].size() or i >= s.mana_zone[p].size(): return false
	var old: CardData = s.stones[p][i]
	return old != null and old.card_name != sun.card_name

static func sun_choices(s: GameState, event: Dictionary) -> Dictionary:
	var p: int = event.owner_id
	var sun: CardData = event.card
	var opts := {}
	if s.is_game_over or not s.available_mana(p).has(Enums.Element.WATER): return opts
	for from_hand: bool in [true,false]:
		var source := s.hand[p] if from_hand else s.graveyard[p]
		if sun not in source: continue
		for i in s.stones[p].size():
			if not _target(s,p,i,sun): continue
			var old: CardData = s.stones[p][i]
			var dest := "手牌" if from_hand else "墓地"
			var result := "移出游戏" if old.is_extra_deck else "移至"+dest
			var label := "水1 · %s孙尚香替换法力石%d · %s%s，抽1张" % [dest,i+1,old.card_name,result]
			opts[label] = _swap_stone.bind(s,event,from_hand,s.stone_id(p,i),old)
	if not opts.is_empty(): opts["不发动 · 结束此次进场的替换"] = _pass
	return opts

static func _pass() -> void:
	pass

static func _swap_stone(s: GameState, event: Dictionary, from_hand: bool, serial: int, old: CardData) -> void:
	var p: int = event.owner_id
	var sun: CardData = event.card
	var source := s.hand[p] if from_hand else s.graveyard[p]
	var i := s.stone_index(p,serial)
	if s.is_game_over or sun not in source or not s.available_mana(p).has(Enums.Element.WATER): return
	if not _target(s,p,i,sun) or s.stones[p][i] != old: return
	# 804.4–5 保留同一法力石位置、对象和已结算的临时改色。不占通常下石次数。
	source.erase(sun)
	s.stones[p][i] = sun
	if s.prior_stone_colors.has(serial):
		s.prior_stone_colors[serial] = sun.primary_element
	else:
		s.mana_zone[p][i] = sun.primary_element
	if old.is_extra_deck:
		s.removed[p].append(old)
		s.queue_banish_trigger(p,old,"mana")
	else:
		source.append(old)
	if not s.draw_card(p): return
	# 已发动的副本在法力区，不能再作来源或同名目标。每次使用新的事件，防止重复点击。
	if sun in s.hand[p] or sun in s.graveyard[p]:
		var next := event.duplicate()
		if not sun_choices(s,next).is_empty(): s.pending_leave_triggers.push_front(next)

static func _can_swap(s: GameState, u: UnitInstance) -> bool:
	var p := u.owner_id
	if not s.has_priority(p) or u.card_data.id != ZUO or u not in s.boards[p].face_up_units(): return false
	if u.effects_suppressed_this_turn or PrintDuel.FantasyDamage.non_keyword_suppressed(s,u): return false
	if u.blocks_effect_move() or s.mana_count(p) < 4 or s.available_mana(p).count(Enums.Element.LIGHT) < 2: return false
	for slot: int in s.boards[p].shield_targets:
		if s.boards[p].shield_targets[slot] == u and s.boards[p].magic_slots[slot].id == "M4-97": return false
	return true

static func _legal(s: GameState, u: UnitInstance, c: CardData, hidden: bool) -> bool:
	if not is_spirit(c) or c.card_name == u.card_data.card_name or c not in s.hand[u.owner_id]: return false
	return c.has_ambush if hidden else s.boards[u.owner_id].allows_unit(c)

static func zuo_choices(s: GameState, u: UnitInstance) -> Dictionary:
	var opts := {}
	if not _can_swap(s,u): return opts
	for c: CardData in s.hand[u.owner_id]:
		for hidden: bool in [false,true]:
			if not _legal(s,u,c,hidden): continue
			var name := "%s（%s）" % [c.card_name,c.id]
			var label := "盖放%s · 左慈替换（光2无2）" % name if hidden else "规则 · 光2无2 · 左慈替换为"+name
			opts[label] = Rules.Command.new(_swap_unit.bind(s,u,c,hidden,s.current_turn)).as_callable()
	return opts

static func _swap_unit(s: GameState, u: UnitInstance, c: CardData, hidden: bool, turn: int) -> void:
	if s.current_turn != turn or not _can_swap(s,u) or not _legal(s,u,c,hidden): return
	var p := u.owner_id
	var old := u.card_data
	s.hand[p].erase(c)
	s.hand[p].append(old)
	s.boards[p].forbidden_names[old.card_name] = true
	s.rule_action_resolved(p)
	# 沿用实例，战斗目标、已攻击状态、伤害和修正按 804 继承。盖放改按 925 清理。
	PrintDuel.Stones.replace_print(s,u,c)
	u.entered_turn = s.current_turn
	if hidden:
		PrintDuel.Ambush._reset_and_cover(s,u)
		return
	PrintDuel.queue_placement_entry(s,u)
	if u.is_destroyed(): s.leave_field(u,s.graveyard[p])
