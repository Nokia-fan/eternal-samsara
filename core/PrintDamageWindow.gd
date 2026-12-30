extends RefCounted

## 209.4、824.5。只在实际结算时暂停，沿用同一份伤害，不重算护盾或消耗第二次转移。
const EVENT := "before_damage"
const COVER := "ness_cover"
const Replacements := preload("res://core/DamageReplacements.gd")

static func offer(s: GameState, hit: DamageResolver.Hit, controller: int, resume: Callable) -> bool:
	if hit.decided or not s.print_mode or s.is_game_over or hit.amount <= 0: return false
	var p: int = hit.target if hit.target is int else hit.target.owner_id
	if hit.target is UnitInstance and hit.target not in preload("res://core/M1Units.gd").all_units(s.boards[p]): return false
	if Replacements.replace_with_healing(s,hit,controller): return false
	var event := {"kind":EVENT,"owner_id":p,"hit":hit,"resume":resume}
	if controller == 1-p and not hit.replaced:
		var goddess := Replacements.goddess(s,p,hit)
		if goddess:
			event.goddess = goddess
			event.card = goddess.card_data
			event.controller = controller
			event.origin_card = hit.source.card_data if hit.source else s.current_effect_card
	if controller == 1-p and not hit.unpreventable:
		var sources := _guards(s,p,hit)
		if not sources.is_empty():
			event.card = sources[0].card_data
			event.sources = sources
	if controller == 1-p and hit.target is int:
		for arm: CardData in s.hand[p]:
			if arm.id == "SP-21" and not _knights(s,p,arm).is_empty():
				event.arm = arm
				event.card = arm
				break
	if hit.target is UnitInstance and controller == 1-p and _can_share(s,hit):
		event.card = hit.target.card_data
		event.nettle = true
	if _can_mill(s,hit):
		event.card = hit.target.card_data
		event.mill = true
	if _crab_hand(s,hit) >= 0:
		event.card = hit.target.card_data
		event.crab = true
	if not event.has("card"):
		hit.decided = true
		return false
	# 战斗受击翻开的效果在本次战斗伤害处理完之后才结算。
	if hit.combat: s.pending_leave_triggers.push_front(event)
	else: s.pending_leave_triggers.append(event)
	return true

static func _guards(s: GameState,p: int,hit: DamageResolver.Hit) -> Array[UnitInstance]:
	var result: Array[UnitInstance] = []
	if hit.target is UnitInstance and hit.target.card_data.card_type != Enums.CardType.BATTLE_SPIRIT: return result
	if s.mana_count(p,Enums.Element.WATER) < 1: return result
	var board := s.boards[p]
	for u: UnitInstance in board.get_attack_units() + board.get_guard_units():
		if u.face_down and u.card_data.id == "M14-18" and not is_same(u,hit.target) and not u.effects_suppressed_this_turn:
			result.append(u)
	return result

static func choices(s: GameState,event: Dictionary) -> Dictionary:
	var p: int = event.owner_id
	var options := {}
	if event.kind == COVER:
		if _can_cover(s,event.unit):
			options["重新盖放 · 洛克·内斯"] = _cover.bind(s,event.unit)
			options["不发动 · 保持翻开"] = _skip
		return options
	var hit: DamageResolver.Hit = event.hit
	var name: String = "我方玩家" if hit.target is int else hit.target.card_data.card_name
	if event.has("nettle") and _can_share(s,hit):
		options["荨麻 · 对方承受 4 点，荨麻承受 %d 点" % (hit.amount-4)] = _share.bind(s,event)
	if event.has("mill") and _can_mill(s,hit):
		options["程咬金 · 舍弃对方卡组顶一张牌"] = _mill.bind(s,event)
	if event.has("arm"):
		options = _annwyn_options(s,event)
	if event.get("goddess") and Replacements.goddess(s,p,hit) == event.goddess:
		options["往昔女神 · 改为我方玩家受到3点神圣伤害"] = _goddess.bind(s,event)
	if event.has("crab") and _crab_hand(s,hit) >= 0:
		options["舍弃一张蟹将 · 防止该战斗伤害"] = _crab_discard.bind(s,event)
	var valid: Array = _guards(s,p,hit) if not event.has("step") else []
	for u: UnitInstance in event.get("sources",[]):
		if u not in valid: continue
		var zone := "攻击" if u.current_zone == Enums.ZoneType.ATTACK_ZONE else "防守"
		options["翻开%s区 %d 的洛克·内斯 · 防止%s的 %d 点伤害" % [zone,u.slot_index+1,name,hit.amount]] = _guard.bind(s,event,u)
	options["不发动 · %s将受到 %d 点伤害" % [name,hit.amount]] = _guard.bind(s,event,null)
	return options

static func _goddess(s: GameState,event: Dictionary) -> void:
	var p: int = event.owner_id
	var hit: DamageResolver.Hit = event.hit
	var unit := Replacements.goddess(s,p,hit)
	if not unit or unit != event.goddess:
		_guard(s,event,null)
		return
	s.used[Replacements.goddess_key(unit)] = true
	Replacements.replace(hit)
	s.with_effect_scope("damage",event.controller,_divine_hit.bind(s,p,event),false,event.origin_card,hit.source)

static func _divine_hit(s: GameState,p: int,event: Dictionary) -> Dictionary:
	s.apply_damage_to_player(p,3,false,event.controller,false,true,event.resume.bind(s))
	return {}

static func _guard(s: GameState,event: Dictionary,u: UnitInstance) -> void:
	var hit: DamageResolver.Hit = event.hit
	hit.decided = true
	if u and u in _guards(s,event.owner_id,hit) and hit.amount > 0:
		PrintDuel.Ambush.reveal(s,u)
		hit.prevented += hit.amount
		hit.amount = 0
		if hit.target is UnitInstance and _can_cover(s,u):
			s.pending_leave_triggers.push_front({"kind":COVER,"owner_id":u.owner_id,"card":u.card_data,"unit":u})
	event.resume.call(s)

static func _can_cover(s: GameState,u: UnitInstance) -> bool:
	return s.active_player_id == u.owner_id and PrintDuel.Ambush._can_cover(s,u)

static func _cover(s: GameState,u: UnitInstance) -> void:
	if not _can_cover(s,u): return
	u.last_cover_turn = s.current_turn
	PrintDuel.Ambush._reset_and_cover(s,u)

static func _skip() -> void:
	pass

## SP-21 的手牌规则并非 830.2 的共用起动。选择全部确认后才移动两张实体。
static func _knights(s: GameState,p: int,arm: CardData) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var b := s.boards[p]
	if arm not in s.hand[p] or s.mana_count(p) < 3 or s.mana_count(p,Enums.Element.WIND) < 2: return result
	if not b.allows_unit(arm) or (null not in b.attack_slots and null not in b.defense_slots): return result
	for pile: Array in [s.hand[p],s.graveyard[p]]:
		for c: CardData in pile:
			if c.card_type != Enums.CardType.BATTLE_SPIRIT or c.total_cost > 5 or "圆桌骑士" not in c.subtypes: continue
			var from_hand := is_same(pile,s.hand[p])
			if not s.can_enter_from(p,c,"hand" if from_hand else "graveyard"): continue
			if not from_hand and not s.can_move_grave(p,c,"field",p): continue
			if not b.allows_unit(c) or not UnitInstance.new(c,p,0,Enums.ZoneType.ATTACK_ZONE).allows_enchant(p,arm): continue
			result.append({"card":c,"pile":pile})
	return result

static func _next(s: GameState,event: Dictionary,selected: Dictionary) -> void:
	var next := event.duplicate()
	next.merge(selected,true)
	s.pending_leave_triggers.push_front(next)

static func _annwyn_options(s: GameState,event: Dictionary) -> Dictionary:
	var p: int = event.owner_id
	var options := {}
	match event.get("step","knight"):
		"knight":
			for item: Dictionary in _knights(s,p,event.arm):
				var origin := "手牌" if is_same(item.pile,s.hand[p]) else "墓地"
				options["永生之鞘 · %s · %s" % [origin,item.card.card_name]] = _next.bind(s,event,{"step":"slot","knight":item})
		"slot":
			for zone: Enums.ZoneType in [Enums.ZoneType.ATTACK_ZONE,Enums.ZoneType.DEFENSE_ZONE]:
				for slot in 3:
					if s.boards[p].is_slot_empty(zone,slot):
						options[PrintDuel.placement_label(event.knight.card,zone,slot)] = _next.bind(s,event,{"step":"share","zone":zone,"slot":slot})
		"share":
			# 832.1 最多 Y 的下限是一点。
			for amount in range(mini(4,event.hit.amount),0,-1):
				options["对方承受 %d 点 · 我方承受 %d 点" % [amount,event.hit.amount-amount]] = _equip.bind(s,event,amount)
	return options

static func _equip(s: GameState,event: Dictionary,amount: int) -> void:
	var p: int = event.owner_id
	var hit: DamageResolver.Hit = event.hit
	hit.decided = true
	if s.boards[p].is_slot_empty(event.zone,event.slot):
		for item: Dictionary in _knights(s,p,event.arm):
			if item.card != event.knight.card or not is_same(item.pile,event.knight.pile): continue
			var host := UnitInstance.new(item.card,p,event.slot,event.zone)
			host.entered_turn = s.current_turn
			if not s.boards[p].place_unit(host,event.zone,event.slot): break
			item.pile.erase(item.card)
			s.hand[p].erase(event.arm)
			PrintDuel.attach_arm(host,event.arm,p,null,s)
			PrintDuel.queue_placement_entry(s,host)
			hit.decided = false
			hit.assumed += amount
			hit.amount -= amount
			break
	event.resume.call(s)

## M8-37 只检查这次实际舍弃的卡。若不是战魂，仍可选择其他防伤效果。
static func _can_mill(s: GameState,hit: DamageResolver.Hit) -> bool:
	if hit.self_used or not hit.target is UnitInstance: return false
	var u: UnitInstance = hit.target
	return u.card_data.id == "M8-37" and u in s.boards[u.owner_id].face_up_units() \
		and not s.deck[1-u.owner_id].is_empty() and not PrintDuel.FantasyDamage.non_keyword_suppressed(s,u)

static func _mill(s: GameState,event: Dictionary) -> void:
	var hit: DamageResolver.Hit = event.hit
	var p: int = event.owner_id
	var valid := _can_mill(s,hit)
	hit.self_used = true
	if valid:
		var top: CardData = s.deck[1-p][0]
		if s.discard_card(1-p,top,"deck") and top.card_type == Enums.CardType.BATTLE_SPIRIT:
			if not hit.unpreventable:
				hit.prevented += hit.amount
				hit.amount = 0
			s.draw_card(p)
	if not s.is_game_over: event.resume.call(s)

static func _crab_hand(s: GameState,hit: DamageResolver.Hit) -> int:
	if not hit.combat or hit.self_used or hit.unpreventable or not hit.target is UnitInstance: return -1
	var unit: UnitInstance = hit.target
	if not unit.has_skill("P2-24") or PrintDuel.FantasyDamage.non_keyword_suppressed(s,unit): return -1
	return s.hand[unit.owner_id].find_custom(func(card: CardData) -> bool: return card.card_name == "蟹将")

static func _crab_discard(s: GameState,event: Dictionary) -> void:
	var hit: DamageResolver.Hit = event.hit
	var p: int = event.owner_id
	var index := _crab_hand(s,hit)
	hit.self_used = true
	if index >= 0 and s.discard_card(p,s.hand[p][index],"hand",index):
		hit.prevented += hit.amount
		hit.amount = 0
	if not s.is_game_over: event.resume.call(s)

## M14-24 固定四点，和永生之鞘的「最多四点」分别判断。
static func _can_share(s: GameState,hit: DamageResolver.Hit) -> bool:
	var u: UnitInstance = hit.target
	return not hit.self_used and hit.amount >= 4 and u.card_data.id == "M14-24" \
		and u in s.boards[u.owner_id].face_up_units() and not PrintDuel.FantasyDamage.non_keyword_suppressed(s,u)

static func _share(s: GameState,event: Dictionary) -> void:
	var hit: DamageResolver.Hit = event.hit
	if _can_share(s,hit):
		hit.assumed += 4
		hit.amount -= 4
	hit.self_used = true
	event.resume.call(s)
