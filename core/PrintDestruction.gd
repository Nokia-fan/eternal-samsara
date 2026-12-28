extends RefCounted
## 白皮书 838。保留原实例和结界，待玩家表态后才决定是否执行离场。
# 这些卡的保护发生在破坏前，不应再由通用离场解析器复制一次。
const Costs := preload("res://core/PrintSaveCosts.gd")
const PREVENT_ONLY := ["P3-X23","M12-81","M12-33","M13-15","M14-12","SP-144","M12-31","P3-X33","M12-25","M14-29","SP-106","M13-29","M13-40","M14-43","M12-03","SP-128","M13-07","M14-40","P3-S17","SP-143","SP-96","M12-18","M12-27","M11-32"]
const EVENT := "prevent_destruction"

static func _protectors(s: GameState, u: UnitInstance) -> Array[UnitInstance]:
	var sources: Array[UnitInstance] = []
	if u.max_dp <= 0: return sources
	var p := u.owner_id
	if not u.effects_suppressed_this_turn:
		match u.card_data.id:
			"M14-40":
				if s.mana_count(p) >= 3 and s.mana_count(p,Enums.Element.EARTH) >= 2:
					sources.append(u)
			"M13-07":
				sources.append(u)
	if u.card_data.card_type == Enums.CardType.BATTLE_SPIRIT and "武将" in u.card_data.subtypes:
		for ally: UnitInstance in s.boards[p].face_up_units():
			if ally != u and ally.card_data.id == "P3-S17" and not ally.effects_suppressed_this_turn and u.allows_effect(p,ally.card_data):
				sources.append(ally)
	if u.card_data.card_type == Enums.CardType.BATTLE_SPIRIT and "植物" in u.card_data.subtypes and s.mana_count(p,Enums.Element.LIGHT) >= 2 and not s.used.has("han_save_%d" % p):
		# 致死伤害已使自身不在存活列表中，破坏发生前仍能保护自身。
		for ally: UnitInstance in s.boards[p].attack_slots + s.boards[p].defense_slots:
			if not ally or ally.face_down or ally.card_data.id != "SP-143" or ally.effects_suppressed_this_turn: continue
			if ally == u or (not ally.is_destroyed() and u.allows_effect(p,ally.card_data)):
				sources.append(ally)
	return sources

# 从手牌放置救援者。同类效果共用对方来源、区域、属性门槛和同名唯一校验。
const HAND_RESCUE := {
	"SP-106":[Enums.Element.LIGHT,2,4,["龙","恶魔"]],
	"M13-29":[Enums.Element.WIND,2,2,["恶魔"]],
	"M13-40":[Enums.Element.LIGHT,2,4,["阿萨神族","瓦尔基莉","英灵"]],
	"M14-43":[Enums.Element.EARTH,2,2,["F·J"]],
	"M12-03":[Enums.Element.WATER,2,4,["神","二重命运","三国"]],
}

static func _can_call(s: GameState,u: UnitInstance,c: CardData) -> bool:
	if not u or u.effects_suppressed_this_turn or c.card_type != Enums.CardType.BATTLE_SPIRIT: return false
	var owner := u.owner_id
	if s.mana_count(owner) < 4: return false
	match u.card_data.id:
		"P3-X33": return "行者" in c.subtypes
		"M12-25": return s.mana_count(owner,Enums.Element.EARTH) >= 2 and not c.variable_cost and c.total_cost <= 5 and ("虚华" in c.subtypes or "空暝" in c.subtypes)
		"M14-29": return s.mana_count(owner,Enums.Element.WIND) >= 2 and "西游" in c.subtypes and s.mana_count(owner,c.primary_element) >= 2
	return false

static func _rescuers(s: GameState,event: Dictionary) -> Array[CardData]:
	var p: int = event.owner_id
	var result: Array[CardData] = []
	if not event.enemy: return result
	var target: CardData = event.card
	for c: CardData in s.hand[p]:
		if not c or c in result: continue
		if _can_call(s,event.unit,c) and not PrintDuel.placement_options(s,p,c,s.hand[p]).is_empty():
			result.append(c)
			continue
		if c.id not in HAND_RESCUE: continue
		var rule: Array = HAND_RESCUE[c.id]
		if s.mana_count(p) < rule[2] or s.mana_count(p,rule[0]) < rule[1]: continue
		if not target.subtypes.any(func(tag: String) -> bool: return tag in rule[3]): continue
		if c.id != "M12-03" and target.card_type != Enums.CardType.BATTLE_SPIRIT: continue
		if c.id == "M13-29" and event.unit.max_dp > 7: continue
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
				if not spirit or not u.is_destroyed() or s.mana_count(p,Enums.Element.WATER) < 2 or s.mana_count(p) < 4: continue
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

static func offer_magic(s: GameState,p: int,item: Dictionary,by_activation: bool,controller: int,after_destroy: Callable) -> bool:
	if controller < 0: controller = s.current_effect_controller
	if controller != 1-p or _forbids(s.current_effect_card,item.card): return false
	var event := {"kind":EVENT,"owner_id":p,"card":item.card,"unit":null,"magic":item,
		"by_activation":by_activation,"enemy":true,"after_destroy":after_destroy,
		"effect_owner":controller,"origin":s.current_effect_card,"effect_kind":s.current_effect_kind}
	if _rescuers(s,event).is_empty() and _field_protection(s,event).is_empty(): return false
	s.pending_leave_triggers.push_front(event)
	return true

static func pending(s: GameState,u: UnitInstance) -> Dictionary:
	for queued: Dictionary in s.pending_leave_triggers:
		if queued.get("kind") == EVENT and queued.unit == u: return queued
	return {}

## 有待决定的保护时等选择；已自动无效时可立即继续。
static func on_saved(s: GameState,u: UnitInstance,action: Callable) -> bool:
	var event := pending(s,u)
	if not event.is_empty():
		if action.is_valid(): event.after_save = action
		return true
	if not _alive(s,u): return false
	if action.is_valid(): action.call()
	return true

static func _alive(s: GameState,u: UnitInstance) -> bool:
	return not u.is_destroyed() and u in preload("res://core/M1Units.gd").all_units(s.boards[u.owner_id])

static func offer(s: GameState,u: UnitInstance,dest: Array,source: UnitInstance,top: bool,by_effect: bool,after_destroy: Callable,effect_owner: int = -1,combat_destroyed: bool = false,mounted_host: UnitInstance = null) -> bool:
	if not pending(s,u).is_empty(): return true
	if u.max_dp <= 0: return false
	var cause := source.card_data if source else s.current_effect_card
	if (not source or not source.effects_suppressed_this_turn) and _forbids(cause,u.card_data): return false
	var controller := effect_owner if effect_owner >= 0 else (source.owner_id if source else s.current_effect_controller)
	var event := {"kind":EVENT,"owner_id":u.owner_id,"card":u.card_data,"enemy":controller == 1-u.owner_id,
		"unit":u,"destination":dest,"source":source,"top":top,"by_effect":by_effect,"after_destroy":after_destroy,
		"effect_owner":controller,"origin":cause,"effect_kind":s.current_effect_kind,"combat_destroyed":combat_destroyed}
	if mounted_host:
		event.mounted_host = mounted_host
		if Costs.options(s,event).is_empty(): return false
		s.pending_leave_triggers.push_front(event)
		return true
	var first := "first_break:%d" % u.get_instance_id()
	if u.card_data.id == "M12-27" and event.enemy and not s.used.has(first):
		s.used[first] = true
		if not u.effects_suppressed_this_turn and s.mana_count(u.owner_id,Enums.Element.EARTH) >= 1:
			u.current_dp = u.max_dp
			return true
	if u.card_data.card_name == "太阳" and not s.used.has(first):
		event.sun_first = true
		s.used[first] = true
	if Costs.options(s,event).is_empty() and _protectors(s,u).is_empty() and _rescuers(s,event).is_empty() and _field_protection(s,event).is_empty() and preload("res://core/DiyCao.gd").save_options(s,event).is_empty(): return false
	s.pending_leave_triggers.push_front(event)
	return true

static func choices(s: GameState,event: Dictionary) -> Dictionary:
	if event.has("mounted_host"):
		var mounted := Costs.options(s,event)
		mounted["不发动 · 结算破坏"] = _decide.bind(s,event,null)
		return _track_protection(s,event,mounted) if event.has("after_save") else mounted
	var u: UnitInstance = event.unit
	var options := {}
	var p: int = event.owner_id
	options.merge(_field_protection(s,event))
	if u: options.merge(Costs.options(s,event))
	if u: options.merge(preload("res://core/DiyCao.gd").save_options(s,event))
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
	return _track_protection(s,event,options) if event.has("after_save") else options

static func _track_protection(s: GameState,event: Dictionary,options: Dictionary) -> Dictionary:
	for label: String in options:
		options[label] = _finish_protection.bind(s,event,options[label])
	return options

static func _finish_protection(s: GameState,event: Dictionary,action: Callable) -> Dictionary:
	var next := PrintDuel.resolve(action)
	if not next.is_empty(): return _track_protection(s,event,next)
	var u: UnitInstance = event.unit
	var after_save: Callable = event.get("after_save",Callable())
	event.erase("after_save")
	if after_save.is_valid() and _alive(s,u): after_save.call()
	return {}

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
	if not u: return {}
	u.current_dp = u.max_dp
	if _can_call(s,u,card):
		if u.card_data.id == "M14-29": s.used["banish_at_end_%d" % u.get_instance_id()] = true
		return {}
	if card.id == "SP-106":
		u.temporary_enemy_spirit_immunity = true
		u.temporary_enemy_magic_immunity = true
	if card.id in ["M13-40","M14-43"]:
		var tiger := card.id == "M14-43"
		if tiger and not s.draw_card(p): return {}
		var follow := {}
		var source: UnitInstance
		for ally: UnitInstance in s.boards[p].face_up_units():
			if ally.card_data == card: source = ally
		for other: UnitInstance in s.boards[1-p].face_up_units():
			if tiger and other.card_data.card_type != Enums.CardType.BATTLE_SPIRIT: continue
			if other.immune_to_opponent_battle_spirit_effects() or not other.allows_effect(p,card): continue
			var title := "%s · %s%d · %s" % ["6点物理伤害" if tiger else "10点自然伤害","攻" if other.current_zone == Enums.ZoneType.ATTACK_ZONE else "防",other.slot_index+1,other.card_data.card_name]
			follow[title] = _rescue_damage.bind(s,source,other,tiger)
		if tiger and not follow.is_empty(): follow["不发动追加伤害"] = func() -> void: pass
		return follow
	return {}

static func _rescue_damage(s: GameState,source: UnitInstance,other: UnitInstance,tiger: bool) -> void:
	if not source or other not in s.boards[other.owner_id].face_up_units(): return
	var hit := DamageResolver.hit(s,other,6 if tiger else 10,source,false,true,tiger)
	if DamageResolver.apply_hit(s,other,hit,source,not tiger):
		s.leave_field(other,s.graveyard[other.owner_id],source,false,true)

static func _decide(s: GameState,event: Dictionary,protector: UnitInstance) -> void:
	var u: UnitInstance = event.unit
	if not u or event.has("mounted_host"):
		confirm(s,event)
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
	confirm(s,event)

static func confirm(s: GameState,event: Dictionary) -> void:
	var kind: String = event.effect_kind
	if kind.is_empty(): kind = "combat" if event.get("combat_destroyed",false) else "automatic"
	s.with_effect_scope(kind,event.effect_owner,_confirm_in_scope.bind(s,event),false,event.origin)

static func _confirm_in_scope(s: GameState,event: Dictionary) -> Dictionary:
	if event.has("mounted_host"):
		preload("res://core/M1Units.gd").leave(s,event.unit,event.destination,event.source,event.by_effect,event.top,event.effect_owner,event.combat_destroyed,false,event.after_destroy)
	elif event.unit:
		s.leave_field(event.unit,event.destination,event.source,event.top,event.by_effect,event.effect_owner,event.combat_destroyed,false,event.after_destroy)
	else:
		preload("res://core/FieldMagic.gd").destroy(s,event.owner_id,event.magic,event.by_activation,event.effect_owner,false,event.after_destroy)
	return {}
