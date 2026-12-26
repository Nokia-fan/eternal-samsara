extends RefCounted

const ATK := Enums.ZoneType.ATTACK_ZONE
const DEF := Enums.ZoneType.DEFENSE_ZONE
const SPIRIT := Enums.CardType.BATTLE_SPIRIT
const HAND_RULES := ["M7-56","M7-65","M8-92","M14-21","SP-125"]
const GRAVE_RULES := ["M4-92","M7-56","M7-65","M8-92","M13-39","SP-125"]

## 只收集回合开始时已在指定区域的卡。重新开放优先权不会再次触发。
static func collect(s: GameState) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	var active := s.active_player_id
	if not s.print_mode: return events
	for magic: CardData in s.boards[active].magic_slots:
		if magic and magic.id == "M1-140":
			events.append({"owner_id":active, "card":magic})
	for stone: CardData in s.stones[active]:
		if stone.id == "M8-30" and not s.deck[active].is_empty():
			events.append({"owner_id":active, "card":stone, "private":true})
	# 未限定「我方回合」的时点双方都检查。只记录时点到来时已经满足条件的来源。
	for p: int in [active,1-active]:
		for zone: String in ["graveyard","hand","extra_deck"]:
			var source: Array = s.get(zone)[p]
			for c: CardData in source:
				if zone == "graveyard" and c.id not in GRAVE_RULES: continue
				if zone == "hand" and c.id not in HAND_RULES: continue
				if zone == "extra_deck" and c.id != "M10-99": continue
				var event := {"owner_id":p,"card":c,"zone":zone}
				if not _choices(s,event).is_empty(): events.append(event)
	return events

static func options(s: GameState) -> Dictionary:
	if s.pending_turn_start.is_empty() or s.is_game_over: return {}
	return _choices(s,s.pending_turn_start[0])

static func _choices(s: GameState,event: Dictionary) -> Dictionary:
	var p: int = event.owner_id
	var card: CardData = event.card
	if event.has("zone") and card not in s.get(event.zone)[p]: return {}
	var skip := s.complete_start_effect.bind(event)
	match card.id:
		"M8-30":
			return {
				"灵石 · 检视并重排卡组顶的三张牌": _order_options.bind(s,event,0),
				"不发动 · 保留原顺序": skip
			}
		"M1-140":
			return {
				"对方玩家 · 造成2点黑暗伤害并治疗我方": _drain.bind(s,event,1-p),
				"我方玩家 · 造成2点黑暗伤害并治疗我方": _drain.bind(s,event,p)
			}
		"M4-92":
			if s.mana_zone[p].count(Enums.Element.DARK) < 3: return {}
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
	return not s.is_game_over and not s.pending_turn_start.is_empty() and is_same(s.pending_turn_start[0],event)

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
	if event.card in s.graveyard[p] and s.mana_zone[p].count(Enums.Element.DARK) >= 3:
		s.graveyard[p].erase(event.card)
		s.deck[p].push_front(event.card)
	s.complete_start_effect(event)

static func _drain(s: GameState,event: Dictionary,target: int) -> void:
	if not _current(s,event): return
	var p: int = event.owner_id
	var before := s.player_hp[target]
	s.apply_damage_to_player(target,2)
	if not s.is_game_over:
		s.player_hp[p] = mini(30,s.player_hp[p]+before-s.player_hp[target])
	s.complete_start_effect(event)

static func _can_place(b: BoardState,c: CardData) -> bool:
	if c.is_sanctuary and b.has_sanctuary(): return false
	if not c.unique_group.is_empty() and b.has_card_name_containing(c.unique_group,c.card_type != SPIRIT): return false
	if not c.is_unique_on_field: return true
	return not b.has_unit_named(c.card_name) if c.card_type == SPIRIT else not b.has_magic_named(c.card_name)

static func _sword_options(s: GameState,event: Dictionary) -> Dictionary:
	var p: int = event.owner_id
	var b := s.boards[p]
	if event.card.id == "M7-65" and s.mana_zone[p].count(Enums.Element.WATER) < 2: return {}
	if not b.magic_slots.has(null) or not _can_place(b,event.card): return {}
	var choices := {}
	for u: UnitInstance in b.get_attack_units()+b.get_guard_units():
		if u.card_data.card_type != SPIRIT or "魔剑士" not in u.card_data.subtypes: continue
		var label := "从%s结界于%s%d · %s" % ["手牌" if event.zone == "hand" else "墓地","攻" if u.current_zone == ATK else "防",u.slot_index+1,u.card_data.card_name]
		choices[label] = _enchant.bind(s,event,u)
	return choices

static func _enchant(s: GameState,event: Dictionary,u: UnitInstance) -> void:
	if not _current(s,event): return
	var p: int = event.owner_id
	var b := s.boards[p]
	var slot := b.magic_slots.find(null)
	if event.card in s.get(event.zone)[p] and u in b.attack_slots+b.defense_slots and _can_place(b,event.card) and b.place_magic(event.card,slot):
		s.get(event.zone)[p].erase(event.card)
		b.shield_targets[slot] = u
		b.shield_stat_applied[slot] = false
	s.complete_start_effect(event)

static func _dream_options(s: GameState,event: Dictionary) -> Dictionary:
	var p: int = event.owner_id
	var b := s.boards[p]
	if not b.magic_slots.has(null): return {}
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
	if c in s.extra_deck[p] and _can_place(b,c) and b.place_magic(c,b.magic_slots.find(null)):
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
	var mana := s.mana_zone[p]
	var b := s.boards[p]
	if not _can_place(b,c): return {}
	var choices := {}
	match c.id:
		"M14-21":
			if mana.size() < 3 or mana.count(Enums.Element.WATER) < 2 or b.magic_slots.count(null) == b.magic_slots.size(): return {}
			_slots(s,event,choices,"水2无1 · 从手牌放置")
		"M13-39":
			if mana.size() < 2 or Enums.Element.LIGHT not in mana: return {}
			for shown: CardData in s.hand[p]:
				if shown.card_name == "天巫": _slots(s,event,choices,"光1无1 · 展示手牌「天巫」")
			if b.has_unit_named("天巫"): _slots(s,event,choices,"光1无1 · 展示战区「天巫」")
		"M7-56","SP-125":
			if mana.size() < 3 or mana.count(Enums.Element.DARK) < 2: return {}
			var witch := c.id == "M7-56"
			if witch and Enums.Element.LIGHT not in mana: return {}
			var trait_name := "恶魔" if witch else "刺客"
			for zone: String in (["graveyard"] if witch else ["graveyard","hand","field"]):
				var cards: Array = b.get_attack_units()+b.get_guard_units() if zone == "field" else s.get(zone)[p]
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
	s.get(event.zone)[p].erase(c)
	b.place_unit(UnitInstance.new(c,p,i,z),z,i)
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
	if c in s.hand[p] and s.boards[p].place_unit(UnitInstance.new(c,p,i,z),z,i):
		s.hand[p].erase(c)
	s.complete_start_effect(event)
