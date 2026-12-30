extends RefCounted

const R := preload("res://core/EarlyRules.gd")
const A := preload("res://core/M23Actions.gd")
const Magic := preload("res://core/FieldMagic.gd")
const Gate := "P1-98"
const Ride := "P1-90"
const Entries := ["P1-35","P1-73","P1-75"]
const Guards := ["P1-02","P1-03"]

static func ride_choices(s: GameState,p: int,c: CardData) -> Dictionary:
	if not PrintDuel.Spells.legal(s,p,c) or s.player_hp[p] > 10 or _guan_places(s,p,c).is_empty(): return {}
	return {"放置关羽，然后可破坏战魂或魔法":_ride.bind(s,p,c)}

static func _guan_places(s: GameState,p: int,c: CardData) -> Dictionary:
	var out := {}
	for candidate: CardData in s.hand[p]:
		if candidate.card_name != CardDatabase.get_card("P1-39").card_name: continue
		out.merge(PrintDuel.placement_options(s,p,candidate,s.hand[p],false,_ride_reward.bind(s,p,c)))
	return out

static func _ride(s: GameState,p: int,c: CardData) -> Dictionary:
	if not PrintDuel.Spells.legal(s,p,c): return {}
	s.consume_play_source(p,c)
	var follow := _guan_places(s,p,c) if s.player_hp[p] <= 10 else {}
	return PrintDuel.Spells.Draw._finish(s,p,c,follow)

static func _ride_reward(s: GameState,p: int,c: CardData) -> Dictionary:
	return R.optional(_destruction(s,p,c, false),"放弃破坏")

static func _destruction(s: GameState,p: int,c: CardData,limited: bool) -> Dictionary:
	var out := {}
	for u: UnitInstance in R.field_units(s,p,c,[1-p,p]):
		if limited and u.field_total_cost() > 4: continue
		out["破坏 · "+R.label(p,u)] = _destroy_unit.bind(s,p,c,u,limited)
	for q in [1-p,p]:
		for item: Dictionary in Magic.entries(s,q,true,c,q != p):
			if limited and item.card.total_cost > 4: continue
			var after := A.draw.bind(s,p,2) if limited else Callable()
			out["破坏 · "+Magic.target_label(p,q,item)] = Magic.destroy_target.bind(s,q,item,p,c,false,after)
	return out

static func _destroy_unit(s: GameState,p: int,c: CardData,old: UnitInstance,limited: bool) -> void:
	var u := old.current_target()
	if not R.target(s,p,c,u) or (limited and u.field_total_cost() > 4): return
	R.Members.leave(s,u,s.graveyard[u.owner_id],null,true,false,p,false,true,A.draw.bind(s,p,2) if limited else Callable())

static func entry(s: GameState,u: UnitInstance) -> Dictionary:
	var p := u.owner_id
	var out := {}
	match u.card_data.id:
		"P1-35": return _qiao_choices(s,p,null,-1)
		"P1-73":
			for ally: UnitInstance in R.field_units(s,p,u.card_data,[p],true):
				if ally == u or "武将" not in ally.card_data.subtypes: continue
				out["回手 · "+R.label(p,ally)] = _zhang.bind(s,p,u.card_data,ally)
		"P1-75":
			if s.deck_immune_to_effect(p,u.card_data,p): return {}
			for i in s.deck[p].size():
				var card: CardData = s.deck[p][i]
				if card.has_element(Enums.Element.DARK):
					var label := EffectChain.private_detail("检视 · 选择暗属性牌","第%d张 · %s" % [i+1,card.card_name])
					out[label+" · "+str(i)] = _yu.bind(s,p,i,card)
	return R.optional(out)

static func _qiao_choices(s: GameState,p: int,first: CardData,index: int) -> Dictionary:
	var out := {}
	var count := 0
	for i in s.hand[p].size():
		var card: CardData = s.hand[p][i]
		if card.card_type != R.SPIRIT or "三国" not in card.subtypes: continue
		count += 1
		if i == index: continue
		var label := EffectChain.private_detail("选择手牌 · 置底","手牌%d · %s" % [i+1,card.card_name])
		out[label] = _qiao_choices.bind(s,p,card,i) if not first else _qiao_finish.bind(s,p,first,index,card,i)
	return R.optional(out) if count >= 2 else {}

static func _qiao_finish(s: GameState,p: int,first: CardData,i: int,second: CardData,j: int) -> void:
	var hand := s.hand[p]
	if i == j or maxi(i,j) >= hand.size() or hand[i] != first or hand[j] != second: return
	for card: CardData in [first,second]:
		s.card_revealed.emit(p,card)
		A.revealed(s,p,card)
	hand.remove_at(maxi(i,j))
	hand.remove_at(mini(i,j))
	var returned := 0
	for card: CardData in [first,second]:
		if card.is_extra_deck:
			s.removed[p].append(card)
			s.queue_banish_trigger(p,card,"hand")
		else:
			s.deck[p].append(card)
			returned += 1
	if returned == 2: A.draw(s,p,3)

static func _zhang(s: GameState,p: int,c: CardData,old: UnitInstance) -> void:
	var u := old.current_target()
	if not u or u.owner_id != p or "武将" not in u.card_data.subtypes or not R.target(s,p,c,u,true): return
	var count := s.hand[p].size()
	R.move(s,p,c,u,s.hand[p])
	if s.hand[p].size() > count: s.draw_card(p)

static func _yu(s: GameState,p: int,index: int,card: CardData) -> void:
	var before := s.deck[p].size()
	if not s.discard_card(p,card,"deck",index) or s.deck[p].size() != before-1: return
	s.deck[p].shuffle()
	s.heal_by_magic(p,3)

static func rule_choices(s: GameState,p: int,c: CardData,zone: String,index: int) -> Dictionary:
	if not s.has_priority(p) or s.effect_chain.is_resolving: return {}
	if c.id == Gate:
		if zone != "graveyard" or not s.can_exile_grave(p,p) or not s.can_move_grave(p,c,"",p) or not s.boards[p].has_unit_named(CardDatabase.get_card("P1-63").card_name): return {}
		var targets := _destruction(s,p,c,true)
		for label: String in targets:
			targets[label] = R.instant(_gate.bind(s,p,c,index,targets[label]))
		return targets
	if zone != "hand" or s.mana_count(p,Enums.Element.FIRE) < 3 or s.mana_count(p) < 5: return {}
	var out := {}
	var name := CardDatabase.get_card("P1-01").card_name
	if not s.boards[p].allows_unit(c): return {}
	var places := PrintDuel.placement_options(s,p,c,s.hand[p])
	for u: UnitInstance in R.field_units(s,p,c,[p],true):
		if u.card_data.card_name == name and u.true_owner() == p:
			out["曹操回手 · "+R.label(p,u)] = R.instant(_guard.bind(s,p,c,u,-1))
	if not places.is_empty():
		for i in s.graveyard[p].size():
			var cao: CardData = s.graveyard[p][i]
			if cao.card_name == name and s.can_move_grave(p,cao,"hand",p):
				out["曹操回手 · 墓地%d" % (i+1)] = R.instant(_guard.bind(s,p,c,null,i))
	return out

static func _guard(s: GameState,p: int,c: CardData,cao: UnitInstance,index: int) -> Dictionary:
	var before := s.hand[p].size()
	if cao:
		R.move(s,p,c,cao,s.hand[p])
	elif index < s.graveyard[p].size():
		var card: CardData = s.graveyard[p][index]
		if card.card_name == CardDatabase.get_card("P1-01").card_name and s.can_move_grave(p,card,"hand",p):
			s.hand[p].append(s.take_grave_entry({"owner":p,"index":index,"card":card}))
	return PrintDuel.placement_options(s,p,c,s.hand[p]) if s.hand[p].size() > before else {}

static func _gate(s: GameState,p: int,c: CardData,index: int,action: Callable) -> Dictionary:
	if not s.move_card_to_removed(p,c,"graveyard",index): return {}
	return PrintDuel.resolve(action)
