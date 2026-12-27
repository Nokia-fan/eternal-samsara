extends RefCounted
## 白皮书 838。保留原实例和结界，待玩家表态后才决定是否执行离场。
# 这些卡的保护发生在破坏前，不应再由通用离场解析器复制一次。
const Costs := preload("res://core/PrintSaveCosts.gd")
const PREVENT_ONLY := Costs.SELF + ["SP-128","M13-07","M14-40","P3-S17","SP-143","SP-96","M12-18","M12-27","M11-32"]
const EVENT := "prevent_destruction"

static func _protectors(s: GameState, u: UnitInstance) -> Array[UnitInstance]:
	var sources: Array[UnitInstance] = []
	if u.max_dp <= 0: return sources
	var p := u.owner_id
	if not u.effects_suppressed_this_turn:
		match u.card_data.id:
			"M14-40":
				if s.mana_zone[p].size() >= 3 and s.mana_zone[p].count(Enums.Element.EARTH) >= 2:
					sources.append(u)
			"M13-07":
				sources.append(u)
	if u.card_data.card_type == Enums.CardType.BATTLE_SPIRIT and "武将" in u.card_data.subtypes:
		for ally: UnitInstance in s.boards[p].face_up_units():
			if ally != u and ally.card_data.id == "P3-S17" and not ally.effects_suppressed_this_turn and u.allows_effect(p,ally.card_data):
				sources.append(ally)
	if u.card_data.card_type == Enums.CardType.BATTLE_SPIRIT and "植物" in u.card_data.subtypes and s.mana_zone[p].count(Enums.Element.LIGHT) >= 2 and not s.used.has("han_save_%d" % p):
		# 致死伤害已使自身不在存活列表中，破坏发生前仍能保护自身。
		for ally: UnitInstance in s.boards[p].attack_slots + s.boards[p].defense_slots:
			if not ally or ally.face_down or ally.card_data.id != "SP-143" or ally.effects_suppressed_this_turn: continue
			if ally == u or (not ally.is_destroyed() and u.allows_effect(p,ally.card_data)):
				sources.append(ally)
	return sources

# 从手牌放置救援者。同类效果共用对方来源、区域、属性门槛和同名唯一校验。
const HAND_RESCUE := {
	"M12-03":[Enums.Element.WATER,2,4,["神","二重命运","三国"]],
}

static func _rescuers(s: GameState,event: Dictionary) -> Array[CardData]:
	var p: int = event.owner_id
	var result: Array[CardData] = []
	if not event.enemy: return result
	var target: CardData = event.card
	for c: CardData in s.hand[p]:
		if not c or c.id not in HAND_RESCUE or c in result: continue
		var rule: Array = HAND_RESCUE[c.id]
		if s.mana_zone[p].size() < rule[2] or s.mana_zone[p].count(rule[0]) < rule[1]: continue
		if not target.subtypes.any(func(tag: String) -> bool: return tag in rule[3]): continue
		if c.id != "M12-03" and target.card_type != Enums.CardType.BATTLE_SPIRIT: continue
		if event.unit and not event.unit.allows_effect(p,c): continue
		if c.is_unique_on_field and target.card_name == c.card_name: continue
		if PrintDuel.placement_options(s,p,c,s.hand[p]).is_empty(): continue
		result.append(c)
	return result

static func _forbids(source: CardData,target: CardData) -> bool:
	if not source: return false
	return source.id in ["P3-S29","M12-49"] or (source.id == "P3-X01" and target.primary_element != Enums.Element.NEUTRAL)

static func _field_protection(s: GameState,event: Dictionary) -> Dictionary:
	var p: int = event.owner_id
	var u: UnitInstance = event.unit
	var options := {}
	var spirit := u != null and u.card_data.card_type == Enums.CardType.BATTLE_SPIRIT
	if event.enemy:
		for ally: UnitInstance in s.boards[p].attack_slots + s.boards[p].defense_slots:
			if not ally or ally.face_down or (ally != u and ally.is_destroyed()) or ally.effects_suppressed_this_turn: continue
			var card := ally.card_data
			if card.id not in ["SP-96","M12-18"] or s.used.has("protect:%d:%s" % [p,card.id]): continue
			if u and u != ally and not u.allows_effect(p,card): continue
			if card.id == "M12-18":
				if not spirit or not u.is_destroyed() or s.mana_zone[p].count(Enums.Element.WATER) < 2 or s.mana_zone[p].size() < 4: continue
			options[card.card_name+" · 无效此次破坏"] = _protect_field.bind(s,event,card.id)
	if not spirit: return options
	for magic: CardData in s.boards[p].magic_slots:
		if not magic or not u.allows_effect(p,magic): continue
		if magic.id == "P3-X30" and event.enemy and "妖魔" in u.card_data.subtypes and not s.used.has("protect:%d:P3-X30" % p):
			options["小雷音寺 · 无效此次破坏"] = _protect_field.bind(s,event,magic.id)
		if magic.id == "M13-71" and not u.card_data.variable_cost and u.card_data.total_cost >= 7 and u.card_data.regeneration_value > 0 and not u.effects_suppressed_this_turn:
			options["六日反创世 · 受到5点伤害，无效此次破坏并抽两张"] = _protect_field.bind(s,event,magic.id)
	if event.get("sun_first",false):
		for stone: CardData in s.stones[p]:
			if stone and stone.id == "M11-32" and u.allows_effect(p,stone,true):
				options["哲学王 · 无效太阳的破坏并抽两张"] = _protect_field.bind(s,event,stone.id)
	return options

static func _protect_field(s: GameState,event: Dictionary,id: String) -> void:
	var p: int = event.owner_id
	var u: UnitInstance = event.unit
	if not u and not preload("res://core/FieldMagic.gd").present(s,p,event.magic): return
	if u and u not in s.boards[p].attack_slots + s.boards[p].defense_slots: return
	if id in ["SP-96","M12-18","P3-X30"]: s.used["protect:%d:%s" % [p,id]] = true
	if not u: return
	if id == "M13-71": s.apply_damage_to_player(p,5,false,p)
	u.current_dp = u.max_dp
	if id == "M12-18" or (id == "P3-X30" and u.card_data.card_name == "黄眉大王"):
		var value := 10 if id == "M12-18" else 13
		PrintDuel._m1_apply_temp_stats(s,u,value-u.current_ap,value-u.max_dp)
	if id in ["M13-71","M11-32"] and not s.is_game_over:
		if s.draw_card(p): s.draw_card(p)

static func offer_magic(s: GameState,p: int,item: Dictionary,by_activation: bool,controller: int) -> bool:
	if controller < 0: controller = s.effect_chain.current_controller
	if controller != 1-p or _forbids(s.effect_chain.current_card,item.card): return false
	var event := {"kind":EVENT,"owner_id":p,"card":item.card,"unit":null,"magic":item,
		"by_activation":by_activation,"enemy":true}
	if _rescuers(s,event).is_empty() and _field_protection(s,event).is_empty(): return false
	s.pending_leave_triggers.push_front(event)
	return true

static func offer(s: GameState,u: UnitInstance,dest: Array,source: UnitInstance,top: bool,by_effect: bool) -> bool:
	for queued: Dictionary in s.pending_leave_triggers:
		if queued.get("kind") == EVENT and queued.unit == u: return true
	if u.max_dp <= 0: return false
	var cause := source.card_data if source else s.effect_chain.current_card
	if (not source or not source.effects_suppressed_this_turn) and _forbids(cause,u.card_data): return false
	var controller := source.owner_id if source else s.effect_chain.current_controller
	var event := {"kind":EVENT,"owner_id":u.owner_id,"card":u.card_data,"enemy":controller == 1-u.owner_id,
		"unit":u,"destination":dest,"source":source,"top":top,"by_effect":by_effect}
	var first := "first_break:%d" % u.get_instance_id()
	if u.card_data.id == "M12-27" and event.enemy and not s.used.has(first):
		s.used[first] = true
		if not u.effects_suppressed_this_turn and Enums.Element.EARTH in s.mana_zone[u.owner_id]:
			u.current_dp = u.max_dp
			return true
	if u.card_data.card_name == "太阳" and not s.used.has(first):
		event.sun_first = true
		s.used[first] = true
	if Costs.options(s,event).is_empty() and _protectors(s,u).is_empty() and _rescuers(s,event).is_empty() and _field_protection(s,event).is_empty(): return false
	s.pending_leave_triggers.push_front(event)
	return true

static func choices(s: GameState,event: Dictionary) -> Dictionary:
	var u: UnitInstance = event.unit
	var options := {}
	var p: int = event.owner_id
	options.merge(_field_protection(s,event))
	if u: options.merge(Costs.options(s,event))
	for card: CardData in _rescuers(s,event):
		for label: String in PrintDuel.placement_options(s,p,card,s.hand[p]):
			options[label] = _rescue.bind(s,event,card,label)
	for protector: UnitInstance in _protectors(s,u) if u else []:
		var label := "无效此次破坏"
		if protector.card_data.id == "SP-143":
			label = "韩梅梅 · 无效此次破坏并抽一张牌"
		elif protector != u:
			label = "移出白马义从（%s%d） · 无效此次破坏" % ["攻" if protector.current_zone == Enums.ZoneType.ATTACK_ZONE else "防",protector.slot_index+1]
		elif u.card_data.id == "M13-07":
			label += " · 回合结束移出游戏"
		options[label] = _decide.bind(s,event,protector)
	options["不发动 · 结算破坏"] = _decide.bind(s,event,null)
	return options

static func _rescue(s: GameState,event: Dictionary,card: CardData,label: String) -> Dictionary:
	var p: int = event.owner_id
	var u: UnitInstance = event.unit
	if u and u not in s.boards[p].attack_slots + s.boards[p].defense_slots: return {}
	if not u and not preload("res://core/FieldMagic.gd").present(s,p,event.magic): return {}
	var options := PrintDuel.placement_options(s,p,card,s.hand[p])
	if card not in _rescuers(s,event) or not options.has(label):
		_decide(s,event,null)
		return {}
	PrintDuel.resolve(options[label])
	if u: u.current_dp = u.max_dp
	return {}

static func _decide(s: GameState,event: Dictionary,protector: UnitInstance) -> void:
	var u: UnitInstance = event.unit
	if not u:
		preload("res://core/FieldMagic.gd").destroy(s,event.owner_id,event.magic,event.by_activation,-1,false)
		return
	var board := s.boards[event.owner_id]
	if u not in board.attack_slots + board.defense_slots: return
	if protector and protector in _protectors(s,u):
		if protector.card_data.id == "SP-143":
			s.used["han_save_%d" % u.owner_id] = true
			u.current_dp = u.max_dp
			s.draw_card(u.owner_id)
			return
		if protector != u:
			s.leave_field(protector,s.removed[event.owner_id])
		elif u.card_data.id == "M13-07":
			s.used["banish_at_end_%d" % u.get_instance_id()] = true
		u.current_dp = u.max_dp
		return
	s.leave_field(u,event.destination,event.source,event.top,event.by_effect,false)
