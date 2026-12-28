extends RefCounted

const ID := "M11-46"
const HERO := "复仇战侠—辛菲特利"
const SPIRIT := Enums.CardType.BATTLE_SPIRIT
const Mana := preload("res://core/M23Effects.gd")
const Command := preload("res://core/StoneRules.gd").Command

static func _eligible(s: GameState,p: int,c: CardData) -> bool:
	return s.has_priority(p) and c in s.extra_deck[p] and s.can_exile_grave(p,p) and s.can_enter_from(p,c,"extra") and Mana.meets(s,p,{Enums.Element.LIGHT:4})

static func extra_options(s: GameState,p: int,c: CardData) -> Dictionary:
	var out := {}
	if not _eligible(s,p,c): return out
	var placement := PrintDuel.placement_options(s,p,c,s.extra_deck[p])
	var grave := s.graveyard[p]
	for first in grave.size():
		for second in grave.size():
			if not _pair(s,p,first,second): continue
			for label: String in placement:
				var title := "墓地%d 复仇战侠、墓地%d %s · %s" % [first+1,second+1,grave[second].card_name,label]
				out[title] = Command.new(_place.bind(s,p,c,first,second,grave[first],grave[second],label,s.current_turn)).as_callable()
	return out

static func _pair(s: GameState,p: int,first: int,second: int) -> bool:
	var grave := s.graveyard[p]
	if first == second or maxi(first,second) >= grave.size(): return false
	var hero: CardData = grave[first]
	var ally: CardData = grave[second]
	if hero.card_type != SPIRIT or hero.card_name != HERO or ally.card_type != SPIRIT: return false
	return ("英灵" in ally.subtypes or "精灵" in ally.subtypes or "战士" in ally.subtypes) \
		and s.can_move_grave(p,hero,"removed",p) and s.can_move_grave(p,ally,"removed",p)

static func _place(s: GameState,p: int,c: CardData,first: int,second: int,hero: CardData,ally: CardData,label: String,turn: int) -> void:
	if turn != s.current_turn or not _eligible(s,p,c) or not _pair(s,p,first,second): return
	if s.graveyard[p][first] != hero or s.graveyard[p][second] != ally: return
	var placement: Callable = PrintDuel.placement_options(s,p,c,s.extra_deck[p]).get(label,Callable())
	if not placement.is_valid(): return
	# 先移出索引较大的牌，保留另一张牌的位置。
	var selected := [first,second]
	selected.sort()
	selected.reverse()
	for index: int in selected:
		if not s.move_card_to_removed(p,s.graveyard[p][index],"graveyard",index): return
	PrintDuel.resolve(placement)
	s.rule_action_resolved(p)

static func options(s: GameState,u: UnitInstance) -> Dictionary:
	if u.card_data.id != ID: return {}
	var p := u.owner_id
	var choices := {}
	for i in s.removed[p].size():
		var card: CardData = s.removed[p][i]
		if card.card_type != SPIRIT or card.is_extra_deck: continue
		choices["移出区%d · %s 回卡组底 · 本回合+3/+3及魔抗8" % [i+1,card.card_name]] = _boost.bind(s,u,p,u.card_data,card,i)
	return EffectChain.ActivatedModel.wrap(s,p,"sinfi:%d" % u.get_instance_id(),choices,3,Callable(),Callable(),u)

static func _boost(s: GameState,u: UnitInstance,p: int,source: CardData,card: CardData,i: int) -> void:
	if i >= s.removed[p].size() or s.removed[p][i] != card: return
	s.removed[p].remove_at(i)
	s.deck[p].append(card)
	var host := u.current_target()
	if host.owner_id != p or host.card_data != source or host not in s.boards[p].face_up_units(): return
	PrintDuel._m1_apply_temp_stats(s,host,3,3,source)
	host.temporary_magic_resist = maxi(host.temporary_magic_resist,8)
