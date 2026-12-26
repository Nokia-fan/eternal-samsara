extends RefCounted

const Duel := preload("res://core/PrintDuel.gd")
const ATK := Enums.ZoneType.ATTACK_ZONE
const DEF := Enums.ZoneType.DEFENSE_ZONE

# The turn owner never changes while the other player responds.
static func options(s: GameState,p: int) -> Dictionary:
	var result := {}
	if not s.print_mode or s.is_game_over or s.response_player != p: return result
	for card: CardData in s.hand[p]:
		if not s.has_instant(p,card) or result.has(card): continue
		var actions := {}
		if card.card_type in [Enums.CardType.BATTLE_SPIRIT,Enums.CardType.VEHICLE]:
			for z: Enums.ZoneType in [DEF,ATK]:
				for i in 3:
					if ActionValidator.can_play_card(s,p,card,z,i) == Enums.ActionResult.SUCCESS:
						actions[("防守区 " if z==DEF else "攻击区 ")+str(i+1)] = _deploy.bind(s,p,card,z,i)
					if card.has_ambush and ActionValidator.can_play_card(s,p,card,z,i,true) == Enums.ActionResult.SUCCESS:
						actions["埋伏盖放 · " + ("防守区 " if z==DEF else "攻击区 ")+str(i+1)] = EffectChain.covered(_deploy.bind(s,p,card,z,i,true))
		elif Duel.Spells.legal(s,p,card):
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

## Activated abilities and C01's hand/graveyard rule effect can be started while
## this player owns response priority. Timing restrictions remain in each
## card's activation_options implementation.
static func activated_effect_options(s:GameState,p:int) -> Array[Dictionary]:
	var result:Array[Dictionary] = []
	if not s.print_mode or s.is_game_over or s.response_player != p: return result
	for unit:UnitInstance in s.boards[p].face_up_units():
		if s.effect_chain.has_pending(unit.card_data,"",p,"field",unit): continue
		var choices := Duel.activation_options(s,unit)
		if choices.is_empty(): continue
		var source_label := "%s · %s区%d" % [unit.card_data.card_name,"攻" if unit.current_zone == ATK else "防",unit.slot_index+1]
		result.append({"card":unit.card_data,"source":"field","source_unit":unit,"label":source_label+" · 起动效果","options":choices,"source_label":source_label})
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
	for source: String in ["hand","extra"]:
		for card: CardData in (s.hand[p] if source == "hand" else s.extra_deck[p]):
			if offered.has(card) or (card.id not in ["M12-28","SP-97","M11-52","SP-77","M10-74","M12-32"] and not Duel.DoubleDestiny.handles(card)): continue
			var choices := Duel.zone_activation_options(s,p,card,source)
			if choices.is_empty(): continue
			offered[card] = true
			result.append({"card":card,"source":source,"immediate":true,"label":card.card_name+" · 规则放置","options":choices})
	for poet: CardData in s.hand[p]:
		if poet.id != "M13-04": continue
		var choices := Duel.zone_activation_options(s,p,poet,"hand")
		if not choices.is_empty():
			result.append({"card":poet,"source":"hand","immediate":true,"label":poet.card_name+" · 手牌替换","options":choices})
		break
	for card: CardData in s.removed[p]:
		if offered.has(card) or not preload("res://core/PrintShift.gd").can_shift_from_removed(card): continue
		var choices := Duel.zone_activation_options(s,p,card,"removed")
		if choices.is_empty(): continue
		offered[card] = true
		result.append({"card":card,"source":"removed","immediate":true,"label":card.card_name+" · 移出区变幻","options":choices})
	for zone:String in ["hand","graveyard"]:
		var cards:Array = s.hand[p] if zone == "hand" else s.graveyard[p]
		for card:CardData in cards:
			if card.id != "S12-C01": continue
			var choices := Duel.zone_activation_options(s,p,card,zone)
			if choices.is_empty(): continue
			result.append({"card":card,"source":zone,"immediate":true,"label":"魔蚀封印—迪亚波罗 · %s效果" % ("手牌变幻" if zone == "hand" else "墓地变幻"),"options":choices})
	return result

static func _cast(s: GameState,p: int,c: CardData,u: UnitInstance) -> Dictionary:
	if c.id=="M1-118": return Duel.player_choices(s,p,c,u)
	Duel.cast(s,p,c,u)
	return {}

static func _deploy(s: GameState,p: int,c: CardData,z: Enums.ZoneType,i: int,face_down: bool = false) -> Dictionary:
	if not Duel.deploy(s,p,c,z,i,true,[],face_down) or face_down: return {}
	var u: UnitInstance = (s.boards[p].attack_slots if z==ATK else s.boards[p].defense_slots)[i]
	return Duel.entry_options(s,u)
