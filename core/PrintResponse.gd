extends RefCounted

const Duel := preload("res://core/PrintDuel.gd")
const Shift := preload("res://core/PrintShift.gd")
const ATK := Enums.ZoneType.ATTACK_ZONE
const DEF := Enums.ZoneType.DEFENSE_ZONE

## 503.7.a 正式开窗前分别按双方的手牌查询瞬间选项。只设置同步查询时的
## 响应方，不开连锁、不替玩家让过。由 options 统一判断门槛、区域和目标。
static func has_combat_instant(s: GameState) -> bool:
	if s.current_phase != Enums.Phase.COMBAT_SUB or s.response_player != -1 or s.effect_chain.is_open: return false
	for p in 2:
		s.response_player = p
		# 自由时机二与实际优先权面板须允许相同的操作，包括手牌规则、变幻、场上起动。
		var playable := not options(s,p).is_empty() or not activated_effect_options(s,p).is_empty()

		s.response_player = -1
		if playable: return true
	return false

# The turn owner never changes while the other player responds.
static func options(s: GameState,p: int, ordinary: bool = false) -> Dictionary:
	var result := {}
	if not s.print_mode or not s.has_priority(p) or s.response_player != (-1 if ordinary else p): return result
	for card: CardData in s.hand[p]:
		if result.has(card) or (not ordinary and not s.has_instant(p,card)): continue
		if ordinary and ActionValidator.is_m1_11_special_deploy(s,p,card): continue
		var actions := {}
		if card.card_type in [Enums.CardType.BATTLE_SPIRIT,Enums.CardType.VEHICLE]:
			actions = _deployment_options(s,p,card)
		elif Duel.Spells.legal(s,p,card):
			if card.is_round_unique and s.used.has("ru_%d_%s" % [p,card.card_name]): continue
			actions = Duel.player_choices(s,p,card,null)
		if not actions.is_empty(): result[card] = actions
	return result

static func _deployment_options(s:GameState,p:int,card:CardData) -> Dictionary:
	var actions := {}
	for z: Enums.ZoneType in [DEF,ATK]:
		for i in 3:
			if ActionValidator.can_play_card(s,p,card,z,i) == Enums.ActionResult.SUCCESS:
				actions[("防守区 " if z==DEF else "攻击区 ")+str(i+1)] = _deploy.bind(s,p,card,z,i)
			if card.has_ambush and ActionValidator.can_play_card(s,p,card,z,i,true) == Enums.ActionResult.SUCCESS:
				actions["埋伏盖放 · " + ("防守区 " if z==DEF else "攻击区 ")+str(i+1)] = EffectChain.covered(_deploy.bind(s,p,card,z,i,true))
	return actions

## 已按实体、代次和效果计次的起动可独立入链。旧式命令仍沿用待结算保护。
static func _remaining(choices: Dictionary) -> Dictionary:
	var out := {}
	for label: String in choices:
		var activation := (choices[label] as Callable).get_object() as EffectChain.ActivatedModel
		if (activation and activation.legal()) or EffectChain.is_immediate_rule(choices[label]): out[label] = choices[label]
	return out

## 区分立即结算的规则效果与进入连锁的起动效果。人和 AI 共用候选。
static func activated_effect_options(s:GameState,p:int,ordinary:bool = false) -> Array[Dictionary]:
	var result:Array[Dictionary] = []
	if not s.print_mode or not s.has_priority(p) or s.response_player != (-1 if ordinary else p): return result
	var board := s.boards[p]
	var units := board.get_guard_units() + board.get_attack_units() if ordinary else board.face_up_units()
	for unit:UnitInstance in units:
		var choices := Duel.activation_options(s,unit)
		if unit.card_data.id not in ["S12-C01","M8-07"] and s.effect_chain.has_pending(unit.card_data,"",p,"field",unit): choices = _remaining(choices)

		if choices.is_empty(): continue
		var source_label := "%s · %s区%d" % [unit.card_data.card_name,"攻" if unit.current_zone == ATK else "防",unit.slot_index+1]
		var kind := " · 规则替换" if unit.card_data.id == Duel.Exchange.ZUO else " · 起动效果"
		result.append({"card":unit.card_data,"source":"field","source_unit":unit,"label":source_label+kind,"options":choices,"source_label":source_label})
	for slot in s.boards[p].magic_slots.size():
		var card:CardData = s.boards[p].magic_slots[slot]
		if not card: continue
		var choices := Duel.EffectRuntime.magic_activation_options(s,p,slot,card)
		if s.effect_chain.has_pending(card,"",p,"magic",null,slot): choices = _remaining(choices)
		if not choices.is_empty():
			result.append({"card":card,"source":"magic","slot":slot,"label":"%s · 魔法区%d" % [card.card_name,slot+1],"options":choices})
	for i in s.stones[p].size():
		var choices := Duel.stone_options(s,p,i)
		if choices.is_empty(): continue
		var stone: CardData = s.stones[p][i]
		var source_label := "%s · 法力石%d" % [stone.card_name,i+1]
		var kind := " · 灵石规则 · 立即结算" if EffectChain.is_immediate_rule(choices.values()[0]) else " · 起动灵石"
		result.append({"card":stone,"source":"mana","slot":i,"label":source_label+kind,"options":choices,"source_label":source_label})
	var formation := s.boards[p].formation_slot
	if formation:
		var abilities := Duel.zone_activation_options(s,p,formation,"formation")
		if not abilities.is_empty():
			result.append({"card":formation,"source":"formation","label":formation.card_name+" · 阵型起动","options":abilities})
	var offered := {}
	for card: CardData in s.extra_deck[p]:
		if Duel.Formations.handles(card):
			if offered.has(card): continue
			var use := Duel.Formations.choices(s,p,card)
			if not use.is_empty():
				offered[card] = true
				result.append({"card":card,"source":"extra","label":card.card_name+" · 瞬间阵型","options":use})
			continue
		if offered.has(card): continue
		if Duel.GalaxyExtra.can_use(s,p,card):
			var spells := Duel.GalaxyExtra.choices(s,p,card)
			offered[card] = true
			if not spells.is_empty():
				result.append({"card":card,"source":"extra_spell","label":card.card_name+" · 使用神键","options":spells})
			continue
		if not ordinary and not Duel.ExtraSpirits.handles(card) and not Duel.SanctuaryExtra.handles(card) and card.id not in Duel.ExtraMagic.IDS and card.id not in Duel.Angels.IDS and card.id not in ["SP-97","M11-52","SP-77","M10-74","M14-70","G2-40","G2-93","G2-94","G2-151","G2-172","G2-186","G2-232"] and not Duel.DoubleDestiny.handles(card): continue
		var choices := Duel.zone_activation_options(s,p,card,"extra")
		if choices.is_empty(): continue
		offered[card] = true
		if card.card_type == Enums.CardType.FORMATION:
			# 206.5.c。阵型从额外卡组使用，需入链并移交优先权。
			result.append({"card":card,"source":"extra_formation","label":card.card_name+" · 使用阵型","options":choices})
		else:
			result.append({"card":card,"source":"extra","immediate":true,"label":card.card_name+" · 规则放置","options":choices})
	for source: String in ["graveyard","removed"]:
		var pile: Array = s.graveyard[p] if source == "graveyard" else s.removed[p]
		for slot in pile.size():
			var origin: CardData = pile[slot]
			if not origin or origin.id != Duel.GraveActions.ZHAN: continue
			var skills := Duel.zone_activation_options(s,p,origin,source,slot)
			if skills.is_empty(): continue
			var name := "墓地" if source == "graveyard" else "移出区"
			result.append({"card":origin,"source":source,"slot":slot,"immediate":false,
				"label":"%s · %s起动 · 第%d张" % [origin.card_name,name,slot+1],"options":skills})
	for card: CardData in s.removed[p]:
		if card.id == Duel.GraveActions.ZHAN: continue
		if offered.has(card) or (not ordinary and not Shift.can_shift_from_removed(card)): continue
		var choices := Duel.zone_activation_options(s,p,card,"removed")
		if choices.is_empty(): continue
		offered[card] = true
		result.append({"card":card,"source":"removed","immediate":true,"label":card.card_name+" · 移出区变幻","options":choices})
	for zone:String in ["hand","graveyard"]:
		var cards:Array = s.hand[p] if zone == "hand" else s.graveyard[p]
		var seen := {}
		for card:CardData in cards:
			if seen.has(card): continue
			if zone == "graveyard" and card.id == Duel.GraveActions.ZHAN: continue
			if zone == "graveyard" and s.effect_chain.pending_count(card,p,zone) >= cards.count(card): continue
			seen[card] = true
			var choices := Duel.zone_activation_options(s,p,card,zone)
			if zone == "hand" and ActionValidator.is_m1_11_special_deploy(s,p,card):
				choices = _deployment_options(s,p,card)
			if not choices.is_empty():
				if Duel.GraveActions.handles(card,zone):
					result.append({"card":card,"source":zone,"immediate":false,"label":card.card_name+" · 墓地起动","options":choices})
					continue
				var label := card.card_name + (" · 手牌规则" if zone == "hand" else " · 墓地规则")
				result.append({"card":card,"source":zone,"label":label,"options":choices,"immediate":true,"entering":CardDatabase.canonical_id(card) in ["M1-11","S12-C01"]})
			if zone == "hand":
				var shifts := Shift.choices(s,p,card) if card.card_type in [Enums.CardType.BATTLE_SPIRIT,Enums.CardType.VEHICLE] else Duel.Spells.shift_choices(s,p,card)
				if not shifts.is_empty():
					result.append({"card":card,"source":zone,"label":card.card_name+" · 变幻","options":shifts,"immediate":true,"entering":true})
	return result

static func _deploy(s: GameState,p: int,c: CardData,z: Enums.ZoneType,i: int,face_down: bool = false) -> Dictionary:
	if not Duel.deploy(s,p,c,z,i,true,[],face_down) or face_down: return {}
	var u: UnitInstance = (s.boards[p].attack_slots if z==ATK else s.boards[p].defense_slots)[i]
	return Duel.entry_options(s,u)

## 只有在瞬间和规则菜单都没有合法选项时才查询。查询不执行效果。
static func unavailable_reason(s: GameState,p: int,card: CardData) -> String:
	if card not in s.hand[p] and s.effect_chain.has_pending(card,"",p): return "此卡已在连锁中"
	if not s.has_instant(p,card): return "不是瞬间，当前也没有可发动的规则效果"
	if card.variable_cost and not preload("res://core/HandCost.gd").supports_x(card): return "此卡的可变费用暂未接入"
	if not s.can_pay_hand(p,card): return "法力石数量或属性未达到门槛"
	if card.is_round_unique and s.used.has("ru_%d_%s" % [p,card.card_name]): return "本回合已使用同名牌"
	if card.card_type in [Enums.CardType.BATTLE_SPIRIT,Enums.CardType.VEHICLE]:
		match ActionValidator.can_play_card(s,p,card,DEF,0):
			Enums.ActionResult.FAIL_LIMIT_REACHED: return "本回合已达到此类卡的使用次数上限"
			Enums.ActionResult.FAIL_UNIQUE_RESTRICTION: return "不满足唯一限制"
			Enums.ActionResult.FAIL_ZONE_FULL: return "没有空战区"
	else:
		if s.used.has("silence%d" % p): return "本回合不能使用魔法"
		var reason := Duel.Spells.hint(s,p,card)
		if not reason.is_empty(): return reason
		if card.id == Duel.Spells.P3.KNIFE: return "需我方战区有盖放牌或策士，并选择对方翻开的战魂和另一张翻开的战魂"
		if card.id == Duel.Spells.P3.HAVOC: return "需我方场上有翻开的合计法力费用 6 以上的逆行者战魂"
		if card.id not in Duel.SPELLS and not Duel.has_menu(card): return "此卡的施放效果暂未接入"
	return "没有合法目标或未满足使用条件"
