extends RefCounted

const Duel := preload("res://core/PrintDuel.gd")
const Shift := preload("res://core/PrintShift.gd")
const ATK := Enums.ZoneType.ATTACK_ZONE
const DEF := Enums.ZoneType.DEFENSE_ZONE

# The turn owner never changes while the other player responds.
static func options(s: GameState,p: int) -> Dictionary:
	var result := {}
	if not s.print_mode or s.response_player != p or not s.has_priority(p): return result
	for card: CardData in s.hand[p]:
		if not s.has_instant(p,card) or result.has(card): continue
		if s.effect_chain and s.effect_chain.has_pending(card,"",p): continue
		var actions := {}
		if card.card_type in [Enums.CardType.BATTLE_SPIRIT,Enums.CardType.VEHICLE]:
			actions = _deployment_options(s,p,card)
		elif Duel.Spells.legal(s,p,card):
			if card.is_round_unique and s.used.has("ru_%d_%s" % [p,card.card_name]): continue
			actions = Duel.player_choices(s,p,card,null)
			if card.id in Duel.SPELLS:
				for side: int in [1-p,p]:
					var b := s.boards[side]
					for unit: UnitInstance in b.get_guard_units()+b.get_attack_units():
						if unit.card_data.card_type != Enums.CardType.BATTLE_SPIRIT: continue
						if side != p and b.immune_to_opponent_magic_effects(unit): continue
						if card.id=="M1-118" and side==p: continue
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
	return actions

## 区分立即结算的规则效果与进入连锁的起动效果。人和 AI 共用候选。
static func activated_effect_options(s:GameState,p:int) -> Array[Dictionary]:
	var result:Array[Dictionary] = []
	if not s.print_mode or s.response_player != p or not s.has_priority(p): return result
	for unit:UnitInstance in s.boards[p].get_guard_units()+s.boards[p].get_attack_units():
		if s.effect_chain.has_pending(unit.card_data,"",p): continue
		var choices := Duel.activation_options(s,unit)
		if choices.is_empty(): continue
		var source_label := "%s · %s区%d" % [unit.card_data.card_name,"攻" if unit.current_zone == ATK else "防",unit.slot_index+1]
		result.append({"card":unit.card_data,"unit":unit,"source":"field","label":source_label+" · 起动效果","options":choices,"source_label":source_label})
	for slot in s.boards[p].magic_slots.size():
		var card:CardData = s.boards[p].magic_slots[slot]
		if not card or s.effect_chain.has_pending(card,"",p): continue
		var choices := Duel.EffectRuntime.magic_activation_options(s,p,slot,card)
		if not choices.is_empty():
			result.append({"card":card,"source":"magic","label":"%s · 魔法区%d" % [card.card_name,slot+1],"options":choices})
	for i in s.stones[p].size():
		var card:CardData = s.stones[p][i]
		if s.effect_chain.has_pending(card,"",p): continue
		var choices := Duel.stone_options(s,p,i)
		if not choices.is_empty():
			result.append({"card":card,"source":"mana","label":"%s · 灵石%d" % [card.card_name,i+1],"options":choices})
	for zone:String in ["hand","graveyard"]:
		var cards:Array = s.hand[p] if zone == "hand" else s.graveyard[p]
		var seen := {}
		for card:CardData in cards:
			if seen.has(card) or s.effect_chain.has_pending(card,"",p): continue
			seen[card] = true
			var choices := Duel.zone_activation_options(s,p,card,zone)
			if zone == "hand" and ActionValidator.is_m1_11_special_deploy(s,p,card):
				choices = _deployment_options(s,p,card)
			if not choices.is_empty():
				var label := card.card_name + (" · 手牌规则" if zone == "hand" else " · 墓地规则")
				result.append({"card":card,"source":zone,"label":label,"options":choices,"immediate":true,"entering":card.id in ["M1-11","S12-C01"]})
			if zone == "hand":
				var shifts := Shift.choices(s,p,card) if card.card_type == Enums.CardType.BATTLE_SPIRIT else Duel.Spells.shift_choices(s,p,card)
				if not shifts.is_empty():
					result.append({"card":card,"source":zone,"label":card.card_name+" · 变幻","options":shifts,"immediate":true,"entering":true})
	return result

static func _cast(s: GameState,p: int,c: CardData,u: UnitInstance) -> Dictionary:
	if c.id=="M1-118": return Duel.player_choices(s,p,c,u)
	Duel.cast(s,p,c,u)
	return {}

static func _deploy(s: GameState,p: int,c: CardData,z: Enums.ZoneType,i: int) -> Dictionary:
	if not Duel.deploy(s,p,c,z,i,true): return {}
	var u: UnitInstance = (s.boards[p].attack_slots if z==ATK else s.boards[p].defense_slots)[i]
	return Duel.entry_options(s,u)
