extends RefCounted

const SPIRIT := Enums.CardType.BATTLE_SPIRIT
const TABLET := "M9-100"
const CHAIN := "M11-63"
const BLADE := "M11-79"
const FLAG := "M13-63"
const ENERGY := "M10-100"
const Magic := preload("res://core/FieldMagic.gd")
const FARIDUN := "蛇龙杀灭者—法里顿"
const RINALDO := "铁面具—李拿度"

static func entered(s: GameState, unit: UnitInstance) -> void:
	if not s.print_mode or unit.face_down or unit.card_data.card_type != SPIRIT:
		return
	var p := unit.owner_id
	if "元气幻兽" in unit.card_data.subtypes:
		_queue_energy(s,p,unit.card_data.card_name)
	if unit.card_data.total_cost >= 6 and "妖魔" in unit.card_data.subtypes and Enums.Element.FIRE in [unit.card_data.primary_element,unit.card_data.secondary_element]:
		_queue(s,p,FLAG)
	if unit.card_data.card_name == RINALDO:
		_queue(s,p,BLADE)
	if unit.field_total_cost() >= 6 and s.mana_count(1-p) < 6:
		_queue(s,1-p,TABLET)

static func departed(s: GameState, p: int, card: CardData) -> void:
	if s.print_mode and card.id == "JX-14":
		preload("res://core/JianxiaAdjustments.gd").magic_left_grave(s,p,card)
	if s.print_mode and card.card_name == FARIDUN:
		_queue(s,p,CHAIN)

static func _queue_energy(s: GameState,p: int,name: String) -> void:
	for card: CardData in s.extra_deck[p]:
		if card.id != ENERGY: continue
		s.pending_leave_triggers.append({"kind":"card_event","effect_kind":"rule","owner_id":p,"card":card,"builder":_energy_options,"entering_name":name})
		return

static func _energy_options(s: GameState,event: Dictionary) -> Dictionary:
	var p: int = event.owner_id
	if event.card not in s.extra_deck[p]: return {}
	return {"元气爆发 · 抽一张牌":s.draw_then.bind(p,1,_energy_magic_options.bind(s,p,event.entering_name))}

static func _energy_magic_options(s: GameState,p: int,name: String) -> Dictionary:
	var choices := {}
	var board := s.boards[p]
	if s.is_game_over or board.sea_replaces_magic: return choices
	for card: CardData in s.extra_deck[p]:
		if not _energy_can_place(s,p,card,name): continue
		for slot in board.magic_destinations():
			var label := "放置%s · 魔法区%d" % [card.card_name,slot+1]
			choices[label] = _energy_place.bind(s,p,card,name,slot)
	if not choices.is_empty():
		choices["不放置 · 保留专用魔法"] = _pass
	return choices

static func _energy_can_place(s: GameState,p: int,card: CardData,name: String) -> bool:
	if not Magic.is_spell(card) or "『%s』专用" % name not in card.subtypes: return false
	if not s.can_enter_from(p,card,"extra") or not preload("res://core/GalaxyExtra.gd").can_enter(s,p,card): return false
	return not card.is_unique_on_field or not Magic.has_named(s,p,card.card_name)

static func _energy_place(s: GameState,p: int,card: CardData,name: String,slot: int) -> void:
	if s.is_game_over or card not in s.extra_deck[p] or not _energy_can_place(s,p,card,name): return
	if not s.boards[p].place_magic(card,slot): return
	s.extra_deck[p].erase(card)
	s.refresh_print_effects()

static func _queue(s: GameState, p: int, id: String) -> void:
	for card: CardData in s.extra_deck[p]:
		if card.id != id: continue
		var event := {"kind":"card_event","effect_kind":"rule","owner_id":p,"card":card,"builder":options}
		if not options(s,event).is_empty():
			s.pending_leave_triggers.append(event)
		return

static func _can_place(s: GameState, p: int, card: CardData) -> bool:
	return card in s.extra_deck[p] and not s.boards[p].sea_replaces_magic \
		and not preload("res://core/FieldMagic.gd").has_named(s,p,card.card_name) \
		and s.can_enter_from(p,card,"extra")

static func _can_bind(s: GameState, p: int, card: CardData, host: UnitInstance) -> bool:
	var side := 1-p if card.id == CHAIN else p
	return host in s.boards[side].face_up_units() and host.card_data.card_type == SPIRIT \
		and s.with_effect_scope("rule",p,_binding_result.bind(host,p,card),false,card).allowed

static func _binding_result(host: UnitInstance, p: int, card: CardData) -> Dictionary:
	return {"allowed":host.allows_enchant(p,card)}

static func options(s: GameState, event: Dictionary) -> Dictionary:
	var card: CardData = event.card
	var p: int = event.owner_id
	if not _can_place(s,p,card):
		return {}
	var choices := {}
	if card.id in [TABLET,FLAG]:
		if card.id == TABLET and s.mana_count(p) >= 6: return {}
		for slot: int in s.boards[p].magic_destinations():
			var follow := "抽二张牌" if card.id == FLAG else "检视牌库顶十张"
			choices["放置进魔法区%d · %s" % [slot+1,follow]] = _place_spell.bind(s,p,card,slot)
	else:
		var side := 1-p if card.id == CHAIN else p
		for host: UnitInstance in s.boards[side].face_up_units():
			if not _can_bind(s,p,card,host): continue
			var row := "攻" if host.current_zone == Enums.ZoneType.ATTACK_ZONE else "防"
			var title := "结界于%s%s%d · %s" % ["己方" if side == p else "对方",row,host.slot_index+1,host.card_data.card_name]
			choices[title] = _bind_host.bind(s,p,card,host)
	if not choices.is_empty():
		choices["不放置 · 保留" + card.card_name] = _pass
	return choices

static func _bind_host(s: GameState, p: int, card: CardData, host: UnitInstance) -> void:
	host = host.current_target()
	if not _can_place(s,p,card) or not _can_bind(s,p,card,host):
		return
	var board := s.boards[p]
	var slot := board.next_magic_slot()
	if not board.place_magic(card,slot):
		return
	s.extra_deck[p].erase(card)
	board.shield_targets[slot] = host
	s.refresh_print_effects()

static func _place_spell(s: GameState, p: int, card: CardData, slot: int) -> Dictionary:
	if not _can_place(s,p,card) or (card.id == TABLET and s.mana_count(p) >= 6) or not s.boards[p].place_magic(card,slot):
		return {}
	s.extra_deck[p].erase(card)
	if card.id == FLAG:
		s.draw_batch(p,2)
		return {}
	return _relic_options(s,p,s.deck[p].slice(0,10),3)

static func _relic_options(s: GameState, p: int, top: Array, limit: int) -> Dictionary:
	if limit == 0 or top.is_empty():
		s.deck[p].shuffle()
		return {}
	var choices := {}
	var names := PackedStringArray()
	for i in top.size():
		names.append("%d.%s" % [i+1,top[i].card_name])
	var detail := "、".join(names)
	var step := {"done":false}
	for i in top.size():
		var card: CardData = top[i]
		if card.card_type != SPIRIT or "遗迹兽" not in card.subtypes: continue
		var label := "放置 %s 至法力区" % card.card_name
		choices[EffectChain.private_detail(label,"第%d张 · " % (i+1) + detail)] = _take_relic.bind(s,p,top,i,limit,step)
	choices[EffectChain.private_detail("结束选择 · 洗牌",detail)] = _take_relic.bind(s,p,top,-1,limit,step)
	return choices

static func _take_relic(s: GameState, p: int, top: Array, index: int, limit: int, step: Dictionary) -> Dictionary:
	if s.is_game_over or step.done or s.deck[p].slice(0,top.size()) != top:
		return {}
	step.done = true
	if index < 0:
		s.deck[p].shuffle()
		return {}
	var card: CardData = top[index]
	s.deck[p].remove_at(index)
	var remaining := top.duplicate()
	remaining.remove_at(index)
	s.add_stone(p,card,false,false,"deck")
	return _relic_options(s,p,remaining,limit-1)

static func _pass() -> void:
	pass
