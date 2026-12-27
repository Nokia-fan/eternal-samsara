extends RefCounted
## 白皮书 838。保留原实例和结界，待玩家表态后才决定是否执行离场。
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

static func offer(s: GameState,u: UnitInstance,dest: Array,source: UnitInstance,top: bool,by_effect: bool) -> bool:
	for queued: Dictionary in s.pending_leave_triggers:
		if queued.get("kind") == EVENT and queued.unit == u: return true
	if _protectors(s,u).is_empty(): return false
	s.pending_leave_triggers.push_front({"kind":EVENT,"owner_id":u.owner_id,"card":u.card_data,
		"unit":u,"destination":dest,"source":source,"top":top,"by_effect":by_effect})
	return true

static func choices(s: GameState,event: Dictionary) -> Dictionary:
	var u: UnitInstance = event.unit
	var options := {}
	for protector: UnitInstance in _protectors(s,u):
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

static func _decide(s: GameState,event: Dictionary,protector: UnitInstance) -> void:
	var u: UnitInstance = event.unit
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
