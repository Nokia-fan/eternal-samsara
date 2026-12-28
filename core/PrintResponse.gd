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
		if s.hand[p].is_empty(): continue
		s.response_player = p
		var playable := not options(s,p).is_empty()
		s.response_player = -1
		if playable: return true
	return false

# The turn owner never changes while the other player responds.
static func options(s: GameState,p: int) -> Dictionary:
	var result := {}
	if not s.print_mode or s.response_player != p or not s.has_priority(p): return result
	for card: CardData in s.hand[p]:
		if not s.has_instant(p,card) or result.has(card): continue
		var actions := {}
		if card.card_type in [Enums.CardType.BATTLE_SPIRIT,Enums.CardType.VEHICLE]:
			actions = _deployment_options(s,p,card)
		elif Duel.Spells.legal(s,p,card):
			if card.is_round_unique and s.used.has("ru_%d_%s" % [p,card.card_name]): continue
			actions = Duel.player_choices(s,p,card,null)
			if card.id in Duel.SPELLS:
				for side: int in [1-p,p]:
					var b := s.boards[side]
					for unit: UnitInstance in b.face_up_units():
						if unit.card_data.card_type != Enums.CardType.BATTLE_SPIRIT: continue
						if not unit.allows_effect(p,card): continue
						if card.id in ["M1-112","M1-113","M1-118"] and s.blocks_effect_move(unit,p): continue
						if card.id=="M1-118" and side==p: continue
						if side != p and b.immune_to_opponent_magic_effects(unit,card): continue
						var label := "%s%s%d · %s" % ["己方" if side==p else "敌方","攻" if unit.current_zone==ATK else "防",unit.slot_index+1,unit.card_data.card_name]
						actions[label] = _cast.bind(s,p,card,unit)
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

## 区分立即结算的规则效果与进入连锁的起动效果。人和 AI 共用候选。
static func activated_effect_options(s:GameState,p:int) -> Array[Dictionary]:
	var result:Array[Dictionary] = []
	if not s.print_mode or s.response_player != p or not s.has_priority(p): return result
	for unit:UnitInstance in s.boards[p].face_up_units():
		if s.effect_chain.has_pending(unit.card_data,"",p,"field",unit): continue
		var choices := Duel.activation_options(s,unit)
		if choices.is_empty(): continue
		var source_label := "%s · %s区%d" % [unit.card_data.card_name,"攻" if unit.current_zone == ATK else "防",unit.slot_index+1]
		var kind := " · 规则替换" if unit.card_data.id == Duel.Exchange.ZUO else " · 起动效果"
		result.append({"card":unit.card_data,"source":"field","source_unit":unit,"label":source_label+kind,"options":choices,"source_label":source_label})
	var form := s.boards[p].formation_slot
	if form:
		var options := Duel.Formation.actions(s,p,form)
		if not options.is_empty():
			result.append({"card":form,"source":"formation","label":form.card_name+" · 起动阵型","options":options})
	for slot in s.boards[p].magic_slots.size():
		var card:CardData = s.boards[p].magic_slots[slot]
		if not card or s.effect_chain.has_pending(card,"",p,"magic"): continue
		var choices := Duel.EffectRuntime.magic_activation_options(s,p,slot,card)
		if not choices.is_empty():
			result.append({"card":card,"source":"magic","label":"%s · 魔法区%d" % [card.card_name,slot+1],"options":choices})
	for i in s.stones[p].size():
		var choices := Duel.stone_options(s,p,i)
		if choices.is_empty(): continue
		var stone: CardData = s.stones[p][i]
		var source_label := "%s · 法力石%d" % [stone.card_name,i+1]
		var kind := " · 灵石规则 · 立即结算" if EffectChain.is_immediate_rule(choices.values()[0]) else " · 起动灵石"
		result.append({"card":stone,"source":"mana","label":source_label+kind,"options":choices,"source_label":source_label})
	var offered := {}
	for card: CardData in s.extra_deck[p]:
		if offered.has(card) or (card.id not in Duel.Angels.IDS and card.id not in ["SP-97","M11-52","SP-77","M10-74","M14-70"] and not Duel.DoubleDestiny.handles(card)): continue
		var choices := Duel.zone_activation_options(s,p,card,"extra")
		if choices.is_empty(): continue
		offered[card] = true
		result.append({"card":card,"source":"extra","immediate":true,"label":card.card_name+" · 规则放置","options":choices})
	for card: CardData in s.removed[p]:
		if offered.has(card) or not Shift.can_shift_from_removed(card): continue
		var choices := Duel.zone_activation_options(s,p,card,"removed")
		if choices.is_empty(): continue
		offered[card] = true
		result.append({"card":card,"source":"removed","immediate":true,"label":card.card_name+" · 移出区变幻","options":choices})
	for zone:String in ["hand","graveyard"]:
		var cards:Array = s.hand[p] if zone == "hand" else s.graveyard[p]
		var seen := {}
		for card:CardData in cards:
			if seen.has(card) or s.effect_chain.has_pending(card,"",p,zone): continue
			seen[card] = true
			var choices := Duel.zone_activation_options(s,p,card,zone)
			if zone == "hand" and ActionValidator.is_m1_11_special_deploy(s,p,card):
				choices = _deployment_options(s,p,card)
			if not choices.is_empty():
				var label := card.card_name + (" · 手牌规则" if zone == "hand" else " · 墓地规则")
				result.append({"card":card,"source":zone,"label":label,"options":choices,"immediate":true,"entering":card.id in ["M1-11","S12-C01"]})
			if zone == "hand":
				var shifts := Shift.choices(s,p,card)
				if not shifts.is_empty():
					result.append({"card":card,"source":zone,"label":card.card_name+" · 变幻","options":shifts,"immediate":true,"entering":true})
	return result

static func _cast(s: GameState,p: int,c: CardData,u: UnitInstance) -> Dictionary:
	if c.id=="M1-118": return Duel.player_choices(s,p,c,u)
	Duel.cast(s,p,c,u)
	return {}

static func _deploy(s: GameState,p: int,c: CardData,z: Enums.ZoneType,i: int,face_down: bool = false) -> Dictionary:
	if not Duel.deploy(s,p,c,z,i,true,[],face_down) or face_down: return {}
	var u: UnitInstance = (s.boards[p].attack_slots if z==ATK else s.boards[p].defense_slots)[i]
	return Duel.entry_options(s,u)

## 只有在瞬间和规则菜单都没有合法选项时才查询。查询不执行效果。
static func unavailable_reason(s: GameState,p: int,card: CardData) -> String:
	if s.effect_chain.has_pending(card,"",p): return "此卡已在连锁中"
	if not s.has_instant(p,card): return "不是瞬间，当前也没有可发动的规则效果"
	if card.variable_cost: return "此卡的可变费用暂未接入"
	if not s.meets_mana(p,card): return "法力石数量或属性未达到门槛"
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
