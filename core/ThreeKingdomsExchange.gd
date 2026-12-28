extends RefCounted

## 209.5、304.1.e、804。进场只登记时点，结算到它时才查看手牌和墓地。
const SUN := "P3-S09"
const ZUO := "SP-113"
const SPIRIT := Enums.CardType.BATTLE_SPIRIT
const Rules := preload("res://core/StoneRules.gd")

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
