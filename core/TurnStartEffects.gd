extends RefCounted

const ATK := Enums.ZoneType.ATTACK_ZONE
const DEF := Enums.ZoneType.DEFENSE_ZONE
const SPIRIT := Enums.CardType.BATTLE_SPIRIT
const HAND_RULES := ["M7-56","M7-65","M8-92","M14-21","SP-125"]
const GRAVE_RULES := ["M4-92","M7-56","M7-65","M8-92","M13-39","SP-125"]
const RETURN_TO_HAND := ["M1-50","M1-51","M1-52","M1-53","M1-54","M1-55"]

## 只收集回合开始时已在指定区域的卡。重新开放优先权不会再次触发。
static func collect(s: GameState) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	var active := s.active_player_id
	if not s.print_mode: return events
	var board := s.boards[active]
	for slot in board.magic_slots.size():
		var magic: CardData = board.magic_slots[slot]
		if magic and magic.id == "M1-140" and preload("res://core/EarlyRules.gd").magic_active(s,magic):
			events.append({"owner_id":active,"card":magic,"origin":"魔法区%d" % (slot+1),
				"slot":slot,"generation":board.magic_generation[slot]})
	for index in s.stones[active].size():
		var stone: CardData = s.stones[active][index]
		if stone.id == "M8-30" and not s.deck[active].is_empty():
			events.append({"owner_id":active,"card":stone,"origin":"灵石%d" % (index+1),
				"stone_id":s.stone_id(active,index),"private":true})
	# 未限定「我方回合」的时点双方都检查。只记录时点到来时已经满足条件的来源。
	for p: int in [active,1-active]:
		preload("res://core/JianxiaAdjustments.gd").start_collect(s,p,events)
		if s.deck[p].is_empty() and s.graveyard[p].is_empty():
			var field := s.boards[p]
			for slot in field.magic_slots.size():
				var source: CardData = field.magic_slots[slot]
				if source and source.id == "M5-80" and preload("res://core/EarlyRules.gd").magic_active(s,source):
					events.append({"owner_id":p,"card":source,"origin":"魔法区%d" % (slot+1),
						"slot":slot,"generation":field.magic_generation[slot]})
		if p == active: preload("res://core/M3Angels.gd").collect(s,p,events)
		preload("res://core/G2Seals.gd").collect(s,p,events)
		if s.available_mana(p).count(Enums.Element.DARK) >= 2 and s.mana_count(p) >= 3:
			for inventor: UnitInstance in s.boards[p].face_up_units():
				if inventor.card_data.id != "M8-58" or preload("res://core/FantasyEvents.gd").triggers_blocked(s,inventor): continue
				var event := {"owner_id":p,"card":inventor.card_data,"inventor":inventor,"origin":"战区"}
				if not _choices(s,event).is_empty(): events.append(event)
		if p != active:
			for unit: UnitInstance in preload("res://core/M1Units.gd").all_units(s.boards[p]):
				if CardDatabase.canonical_id(unit.card_data) in RETURN_TO_HAND and not preload("res://core/FantasyEvents.gd").triggers_blocked(s,unit):
					var area := "攻击" if unit.current_zone == ATK else "防守"
					events.append({"owner_id":p,"card":unit.card_data,"return_unit":unit,"origin":area+str(unit.slot_index+1)})
		for zone: String in ["graveyard","hand","extra_deck"]:
			var source: Array = s.get(zone)[p]
			for c: CardData in source:
				if zone == "graveyard" and c.id not in GRAVE_RULES: continue
				if zone == "hand" and c.id not in HAND_RULES: continue
				if zone == "extra_deck" and c.id != "M10-99": continue
				var event := {"owner_id":p,"card":c,"zone":zone}
				if not _choices(s,event).is_empty(): events.append(event)
	return events

## 102.5–6 同时点按控制者分组。先由回合玩家决定哪方先，再由各自选择下一项。
static func _needs_side_order(s: GameState) -> bool:
	var events := s.pending_turn_start
	return not s.turn_start_sides_ordered and events.size() > 1 and events[0].owner_id != events.back().owner_id

static func order_player(s: GameState) -> int:
	var events := s.pending_turn_start
	if s.is_game_over or events.size() < 2: return -1
	if _needs_side_order(s): return s.active_player_id
	if events[0].get("selected",false) or events[0].owner_id != events[1].owner_id: return -1
	return events[0].owner_id

static func options(s: GameState) -> Dictionary:
	var events := s.pending_turn_start
	if events.is_empty() or s.is_game_over: return {}
	var player := order_player(s)
	if player < 0: return _choices(s,events[0])
	var choices := {}
	if _needs_side_order(s):
		for p: int in [player,1-player]:
			choices["先结算 P%d 的效果" % p] = _choose_side.bind(s,events[0],p)
		return choices
	for i in events.size():
		var event := events[i]
		if event.owner_id != player: break
		var origin: String = {"hand":"手牌","graveyard":"墓地","extra_deck":"额外卡组"}.get(event.get("zone",""),event.get("origin",""))
		var label := "%d · %s · %s  %s" % [i+1,origin,event.card.id,event.card.card_name]
		choices[label] = _choose_event.bind(s,events[0],event)
	return choices

static func _choose_side(s: GameState,first: Dictionary,p: int) -> void:
	if not _needs_side_order(s) or s.is_game_over or not is_same(first,s.pending_turn_start[0]): return
	s.turn_start_sides_ordered = true
	# collect 已按控制者分组。换组时保持每组中同名副本及各来源的独立身份。
	while s.pending_turn_start[0].owner_id != p:
		s.pending_turn_start.push_back(s.pending_turn_start.pop_front())
	s.refresh_start_effects()

static func _choose_event(s: GameState,first: Dictionary,selected: Dictionary) -> void:
	if _needs_side_order(s) or order_player(s) != selected.owner_id or not is_same(first,s.pending_turn_start[0]): return
	for i in s.pending_turn_start.size():
		if not is_same(selected,s.pending_turn_start[i]): continue
		s.pending_turn_start.remove_at(i)
		selected["selected"] = true
		s.pending_turn_start.push_front(selected)
		s.refresh_start_effects()
		return

## 只重查这批事件。先结界的圣域、已离区的来源和被占用的空位都可能改变后续选择。
static func advance(s: GameState) -> void:
	var events := s.pending_turn_start
	while not s.is_game_over:
		for i in range(events.size()-1,-1,-1):
			var event := events[i]
			if event.has("return_unit"):
				if not preload("res://core/M1Wind.gd").can_return(s,event.return_unit): events.remove_at(i)
			elif _choices(s,event).is_empty():
				events.remove_at(i)
		# 琉璃回手没有目标选择。只在它已排到最前且无需再排序时自动结算。
		if events.is_empty() or order_player(s) >= 0: return
		if events[0].card.id == "JX-14":
			var event: Dictionary = events[0]
			var damage := preload("res://core/JianxiaAdjustments.gd").start_damage.bind(s,event)
			s.with_effect_scope("trigger",event.owner_id,PrintDuel.resolve.bind(damage),false,event.card)
			return
		if events[0].card.id == "M5-80":
			var victory: Dictionary = events.pop_front()
			s.with_effect_scope("trigger",victory.owner_id,PrintDuel.resolve.bind(_victory.bind(s,victory)),false,victory.card)
			continue
		if not events[0].has("return_unit"): return
		var next: Dictionary = events.pop_front()
		var action := preload("res://core/M1Wind.gd").self_return.bind(s,next.return_unit)
		s.with_effect_scope("trigger",next.owner_id,PrintDuel.resolve.bind(action),false,next.card)

static func _victory(s: GameState,event: Dictionary) -> void:
	if not s.is_game_over and not _choices_in_scope(s,event).is_empty():
		s.trigger_loss(1-event.owner_id,"泡沫悲歌 · 卡组与墓地均为空")

static func _choices(s: GameState,event: Dictionary) -> Dictionary:
	# 831.1。手牌、墓地、额外卡组及诸葛静的灵石按规则式处理。
	# 其他回合开始事件是触发式。查询、选择及后续每一步都要恢复真实来源。
	var kind := "rule" if event.has("zone") or event.has("stone_id") else "trigger"
	return s.with_effect_scope(kind,event.owner_id,_choices_in_scope.bind(s,event),true,event.card)

static func _choices_in_scope(s: GameState,event: Dictionary) -> Dictionary:
	var p: int = event.owner_id
	var card: CardData = event.card
	if event.has("zone") and card not in s.get(event.zone)[p]: return {}
	var skip := s.complete_start_effect.bind(event)
	if event.has("sun"):
		return {"真理太阳 · 对方玩家、战魂和载具各受7点神圣伤害":preload("res://core/M3Angels.gd").sunlight.bind(s,event)}
	if card.id == "G2-232": return preload("res://core/G2Seals.gd").start(s,event)
	match card.id:
		"JX-14": return preload("res://core/JianxiaAdjustments.gd").start_choices(s,event)
		"M5-80":
			var board := s.boards[p]
			if board.magic_slots[event.slot] != card or board.magic_generation[event.slot] != event.generation: return {}
			if not s.deck[p].is_empty() or not s.graveyard[p].is_empty(): return {}
			if not preload("res://core/EarlyRules.gd").magic_active(s,card): return {}
			return {"泡沫悲歌 · 赢得对局":_victory.bind(s,event)}
		"M8-58":
			var choices := {}
			var b := s.boards[p]
			if event.inventor not in b.face_up_units(): return {}
			for c: CardData in s.graveyard[p]:
				if "达芬奇" not in c.card_name: continue
				choices.merge(PrintDuel.placement_options(s,p,c,s.graveyard[p],false,skip))
				if b.sea_replaces_magic: continue
				for u: UnitInstance in b.face_up_units():
					if u.card_data.card_type != Enums.CardType.VEHICLE or not u.allows_enchant(p,c): continue
					var zone := "攻" if u.current_zone == ATK else "防"
					var key := "%s · 结界于%s%d %s" % [c.card_name,zone,u.slot_index+1,u.card_data.card_name]
					choices[key] = _attach_inventor.bind(s,event,c,u)
			if not choices.is_empty(): choices["不发动 · 达芬奇"] = skip
			return choices
		"M8-30":
			var index := s.stone_index(p,event.stone_id)
			if index < 0 or s.stones[p][index] != card or s.deck[p].is_empty(): return {}
			return {
				"灵石 · 检视并重排卡组顶的三张牌": _order_options.bind(s,event,0),
				"不发动 · 保留原顺序": skip
			}
		"M1-140":
			var board := s.boards[p]
			if board.magic_slots[event.slot] != card or board.magic_generation[event.slot] != event.generation: return {}
			var choices := {}
			for q: int in [1-p,p]:
				if PrintDuel.M1Spells.Quick.player(s,p,card,q):
					choices[("我方" if q==p else "对方")+"玩家 · 造成2点黑暗伤害并治疗我方"] = _drain.bind(s,event,q)
			return choices
		"M4-92":
			if s.available_mana(p).count(Enums.Element.DARK) < 3: return {}
			return {
				"暗3 · 从墓地移回我方卡组顶": _return_to_top.bind(s,event),
				"不发动 · 留在墓地": skip
			}
		"M7-65","M8-92":
			return _sword_options(s,event)
		"M10-99":
			return _dream_options(s,event)
		"M7-56","M13-39","M14-21","SP-125":
			return _summon_options(s,event)
	return {}

static func _current(s: GameState,event: Dictionary) -> bool:
	return not s.is_game_over and not s.pending_turn_start.is_empty() and is_same(s.pending_turn_start[0],event) and order_player(s) < 0

static func _order_options(s: GameState,event: Dictionary,offset: int) -> Dictionary:
	if not _current(s,event): return {}
	var deck := s.deck[event.owner_id]
	var options_out := {}
	for i in range(offset,mini(3,deck.size())):
		var card: CardData = deck[i]
		var label := "第%d张放置 · %s（当前第%d张）" % [offset+1,card.card_name,i+1]
		options_out[label] = _order_card.bind(s,event,offset,i)
	return options_out

static func _order_card(s: GameState,event: Dictionary,offset: int,index: int) -> Dictionary:
	if not _current(s,event) or offset != int(event.get("ordered",0)): return {}
	var deck := s.deck[event.owner_id]
	deck.insert(offset,deck.pop_at(index))
	event.ordered = offset+1
	if offset+2 < mini(3,deck.size()):
		return _order_options(s,event,offset+1)
	s.complete_start_effect(event)
	return {}

static func _return_to_top(s: GameState,event: Dictionary) -> void:
	if not _current(s,event): return
	var p: int = event.owner_id
	if event.card in s.graveyard[p] and s.available_mana(p).count(Enums.Element.DARK) >= 3:
		s.graveyard[p].erase(event.card)
		s.deck[p].push_front(event.card)
	s.complete_start_effect(event)

static func _attach_inventor(s: GameState, event: Dictionary, c: CardData, u: UnitInstance) -> void:
	if not _current(s,event): return
	var p: int = event.owner_id
	var b := s.boards[p]
	if c not in s.graveyard[p] or u not in b.face_up_units() or not u.allows_enchant(p,c): return
	var slot := b.next_magic_slot()
	if not b.place_magic(c,slot): return
	b.shield_targets[slot] = u
	b.shield_stat_applied[slot] = false
	s.graveyard[p].erase(c)
	s.complete_start_effect(event)

static func _drain(s: GameState,event: Dictionary,target: int) -> void:
	if not _current(s,event): return
	var p: int = event.owner_id
	var before := s.player_hp[target]
	s.apply_damage_to_player(target,2,false,p)
	if not s.is_game_over:
		s.heal_by_magic(p,before-s.player_hp[target])
	s.complete_start_effect(event)

static func _can_place(b: BoardState,c: CardData) -> bool:
	if c.card_type == SPIRIT: return b.allows_unit(c)
	if c.is_sanctuary and b.has_sanctuary(): return false
	if not c.unique_group.is_empty() and b.has_card_name_containing(c.unique_group,true): return false
	return not c.is_unique_on_field or not b.has_magic_named(c.card_name)

static func _sword_options(s: GameState,event: Dictionary) -> Dictionary:
	var p: int = event.owner_id
	var b := s.boards[p]
	if event.card.id == "M7-65" and s.available_mana(p).count(Enums.Element.WATER) < 2: return {}
	if b.sea_replaces_magic or not _can_place(b,event.card): return {}
	var choices := {}
	for u: UnitInstance in b.face_up_units(true):
		if u.card_data.card_type != SPIRIT or "魔剑士" not in u.card_data.subtypes: continue
		var label := "从%s结界于%s%d · %s" % ["手牌" if event.zone == "hand" else "墓地","攻" if u.current_zone == ATK else "防",u.slot_index+1,u.card_data.card_name]
		choices[label] = _enchant.bind(s,event,u)
	return choices

static func _enchant(s: GameState,event: Dictionary,u: UnitInstance) -> void:
	if not _current(s,event): return
	var p: int = event.owner_id
	var b := s.boards[p]
	var slot := b.next_magic_slot()
	if event.card in s.get(event.zone)[p] and u in b.face_up_units() and _can_place(b,event.card) and b.place_magic(event.card,slot):
		s.get(event.zone)[p].erase(event.card)
		b.shield_targets[slot] = u
		b.shield_stat_applied[slot] = false
	s.complete_start_effect(event)

## M10-99 只把场上的「梦境」补足三张，其他魔法不参与这项计数。
static func _can_add_dream(s: GameState,p: int) -> bool:
	if s.boards[p].sea_replaces_magic: return false
	var dreams := 0
	for entry: Dictionary in preload("res://core/FieldMagic.gd").entries(s,p,false):
		if "梦境" in entry.card.subtypes: dreams += 1
	return dreams < 3

static func _dream_options(s: GameState,event: Dictionary) -> Dictionary:
	var p: int = event.owner_id
	var b := s.boards[p]
	if not _can_add_dream(s,p): return {}
	var choices := {}
	for c: CardData in s.extra_deck[p]:
		if "梦境" not in c.subtypes or c.card_type not in [Enums.CardType.SPELL,Enums.CardType.CONTINUOUS_SPELL]: continue
		if _can_place(b,c): choices["放置梦境 · "+c.card_name] = _place_dream.bind(s,event,c)
	if not choices.is_empty() and not event.get("started",false):
		choices["不发动 · 保留额外卡组"] = s.complete_start_effect.bind(event)
	return choices

static func _place_dream(s: GameState,event: Dictionary,c: CardData) -> Dictionary:
	if not _current(s,event): return {}
	var p: int = event.owner_id
	var b := s.boards[p]
	if c in s.extra_deck[p] and _can_add_dream(s,p) and _can_place(b,c) and b.add_magic(c):
		s.extra_deck[p].erase(c)
		event.started = true
		var more := _dream_options(s,event)
		if not more.is_empty(): return more
	s.complete_start_effect(event)
	return {}

## 手牌、墓地规则放置独立于通常部署。先同时确定费用与空位，避免先移出再取消。
static func _summon_options(s: GameState,event: Dictionary) -> Dictionary:
	var p: int = event.owner_id
	var c: CardData = event.card
	var mana := s.available_mana(p)
	var b := s.boards[p]
	if not _can_place(b,c): return {}
	var choices := {}
	match c.id:
		"M14-21":
			if s.mana_count(p) < 3 or mana.count(Enums.Element.WATER) < 2 or b.magic_count() == 0: return {}
			_slots(s,event,choices,"水2无1 · 从手牌放置")
		"M13-39":
			if s.mana_count(p) < 2 or Enums.Element.LIGHT not in mana: return {}
			for shown: CardData in s.hand[p]:
				if shown.card_name == "天巫": _slots(s,event,choices,"光1无1 · 展示手牌「天巫」")
			if b.has_unit_named("天巫"): _slots(s,event,choices,"光1无1 · 展示战区「天巫」")
		"M7-56","SP-125":
			if s.mana_count(p) < 3 or mana.count(Enums.Element.DARK) < 2: return {}
			var witch := c.id == "M7-56"
			if witch and Enums.Element.LIGHT not in mana: return {}
			var trait_name := "恶魔" if witch else "刺客"
			for zone: String in (["graveyard"] if witch else ["graveyard","hand","field"]):
				var cards: Array = b.face_up_units(true) if zone == "field" else s.get(zone)[p]
				for target: Variant in cards:
					var cost: CardData = target.card_data if zone == "field" else target
					if cost.card_type != SPIRIT or trait_name not in cost.subtypes: continue
					if zone == event.zone and cost == c and cards.count(c) < 2: continue
					var where := "手牌" if zone == "hand" else "墓地"
					if zone == "field": where = ("攻" if target.current_zone == ATK else "防")+str(target.slot_index+1)
					_slots(s,event,choices,"移出%s「%s」" % [where,cost.card_name],zone,target)
	if not choices.is_empty(): choices["不发动 · 留在原区域"] = s.complete_start_effect.bind(event)
	return choices

static func _slots(s: GameState,event: Dictionary,choices: Dictionary,label: String,cost_zone: String = "",cost: Variant = null) -> void:
	var b := s.boards[event.owner_id]
	for z: Enums.ZoneType in [ATK,DEF]:
		for i in 3:
			var frees_slot: bool = cost_zone == "field" and cost.current_zone == z and cost.slot_index == i
			if not b.is_slot_empty(z,i) and not frees_slot: continue
			var key := "%s · %s→%s%d" % [label,"手牌" if event.zone == "hand" else "墓地","攻" if z == ATK else "防",i+1]
			choices[key] = _summon.bind(s,event,cost_zone,cost,z,i)

static func _summon(s: GameState,event: Dictionary,cost_zone: String,cost: Variant,z: Enums.ZoneType,i: int) -> Dictionary:
	if not _current(s,event): return {}
	var p: int = event.owner_id
	var c: CardData = event.card
	var b := s.boards[p]
	if cost_zone == "field":
		# SP-125 明示这次移出和放置不引发其他触发效果。
		var count := s.pending_leave_triggers.size()
		s.leave_field(cost,s.removed[p])
		s.pending_leave_triggers.resize(count)
	elif c.id == "SP-125":
		s.get(cost_zone)[p].erase(cost)
		s.removed[p].append(cost)
	elif c.id == "M7-56":
		s.move_card_to_removed(p,cost,cost_zone)
	var unit := UnitInstance.new(c,p,i,z)
	unit.entered_turn = s.current_turn
	if not b.place_unit(unit,z,i): return {}
	s.get(event.zone)[p].erase(c)
	if c.id == "M13-39": s.draw_card(p)
	if c.id == "M7-56":
		var follow := {}
		for ally: CardData in s.hand[p]:
			if ally.card_type != SPIRIT or "恶魔" not in ally.subtypes or ally.total_cost > 4 or not _can_place(b,ally): continue
			for zone: Enums.ZoneType in [ATK,DEF]:
				for slot in 3:
					if b.is_slot_empty(zone,slot):
						follow["进场触发 · %s→%s%d" % [ally.card_name,"攻" if zone == ATK else "防",slot+1]] = _summon_ally.bind(s,event,ally,zone,slot)
		if not follow.is_empty():
			follow["不发动 · 不放置其他恶魔"] = s.complete_start_effect.bind(event)
			return follow
	s.complete_start_effect(event)
	return {}

static func _summon_ally(s: GameState,event: Dictionary,c: CardData,z: Enums.ZoneType,i: int) -> void:
	if not _current(s,event): return
	var p: int = event.owner_id
	PrintDuel._place_by_effect(s,p,c,s.hand[p],z,i,false,Callable())
	s.complete_start_effect(event)
