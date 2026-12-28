extends RefCounted

## 209.5.d。先选齐要移出的实卡和目标战位，最后一步重新核对所有条件。
const Rules := preload("res://core/StoneRules.gd")
const DRAGONS := ["AS-53","GT-104"]
const GIANT := "FH-57"
const IDS := DRAGONS + [GIANT]

static func choices(s: GameState,p: int,c: CardData,zone: String) -> Dictionary:
	if zone not in ["hand","graveyard"] or not _ready(s,p,c,zone,[],s.current_turn): return {}
	var title := "移出两张手牌 · 从墓地放置法力石" if c.id == GIANT else "移出墓地三张亡灵或龙 · 放置魔骸巨龙"
	return {title:Rules.Command.new(Callable(),_pick.bind(s,p,c,zone,[],s.current_turn)).as_callable()}

static func _costs(s: GameState,p: int,c: CardData,zone: String,selected: Array) -> Array:
	var pool: Array = []
	if c.id == GIANT:
		pool = s.hand[p].duplicate()
	else:
		for card: CardData in s.graveyard[p]:
			if card.card_type == Enums.CardType.BATTLE_SPIRIT and ("亡灵" in card.subtypes or "龙" in card.subtypes):
				pool.append(card)
		# 同版副本共用 CardData。只预留要进场的这一张。
		if zone == "graveyard": pool.erase(c)
	for card: CardData in selected:
		if card not in pool: return []
		pool.erase(card)
	return pool

static func _ready(s: GameState,p: int,c: CardData,zone: String,selected: Array,turn: int) -> bool:
	if turn != s.current_turn or p != s.active_player_id or not s.has_priority(p): return false
	var source := s.hand[p] if zone == "hand" else s.graveyard[p]
	if c not in source: return false
	if c.id == GIANT:
		if zone != "graveyard" or not s.can_place_mana(p): return false
	else:
		if not s.can_exile_grave(p,p) or s.available_mana(p).count(Enums.Element.DARK) < 2: return false
		if PrintDuel.placement_options(s,p,c,source).is_empty(): return false
	var count := 2 if c.id == GIANT else 3
	var pool := _costs(s,p,c,zone,[])
	for card: CardData in selected:
		if card not in pool: return false
		pool.erase(card)
	return selected.size() <= count and pool.size()+selected.size() >= count

static func _pick(s: GameState,p: int,c: CardData,zone: String,selected: Array,turn: int) -> Dictionary:
	if not _ready(s,p,c,zone,selected,turn): return {}
	var count := 2 if c.id == GIANT else 3
	var opts := {}
	if selected.size() < count:
		for card: CardData in _costs(s,p,c,zone,selected):
			var label := "选择移出 %d/%d · %s · %s" % [selected.size()+1,count,card.card_name,card.id]
			var step := _pick.bind(s,p,c,zone,selected+[card],turn)
			opts[label] = Rules.Command.new(step).as_callable() if c.id == GIANT and selected.size() == 1 else Rules.Command.new(Callable(),step).as_callable()
		return opts
	if c.id == GIANT:
		for cost: CardData in selected: s.move_card_to_removed(p,cost,"hand")
		s.graveyard[p].erase(c)
		s.add_stone(p,c,true)
		s.has_placed_mana_this_turn = true
		s.rule_action_resolved(p)
		return {}
	var source := s.hand[p] if zone == "hand" else s.graveyard[p]
	for label: String in PrintDuel.placement_options(s,p,c,source):
		opts[label] = Rules.Command.new(_place.bind(s,p,c,zone,selected,turn,label)).as_callable()
	return opts

static func _place(s: GameState,p: int,c: CardData,zone: String,selected: Array,turn: int,label: String) -> Dictionary:
	if not _ready(s,p,c,zone,selected,turn): return {}
	var source := s.hand[p] if zone == "hand" else s.graveyard[p]
	var options := PrintDuel.placement_options(s,p,c,source)
	if not options.has(label): return {}
	for cost: CardData in selected: s.move_card_to_removed(p,cost,"graveyard")
	s.rule_action_resolved(p)
	return PrintDuel.resolve(options[label])

## GG-02。先选双方墓地的魔法并确认 X，取消或目标失效时不部分移出。
static func erika(s: GameState,p: int,c: CardData,u: UnitInstance) -> Dictionary:
	if not _erika_ready(s,p,c,u,s.current_turn): return {}
	if _spells(s,p,[]).is_empty(): return {}
	var pick := _choose_spells.bind(s,p,c,u,[],s.current_turn)
	return {"艾莉嘉 · 移出自身与双方墓地的魔法":Rules.Command.new(Callable(),pick).as_callable()}

static func _erika_ready(s: GameState,p: int,c: CardData,u: UnitInstance,turn: int) -> bool:
	if not s.has_priority(p) or s.current_turn != turn or s.active_player_id != p: return false
	if s.mana_count(p) < 8 or s.available_mana(p).count(Enums.Element.LIGHT) < 4: return false
	if u: return u in s.boards[p].face_up_units() and not u.effects_suppressed_this_turn and not s.blocks_effect_move(u,p)
	return c in s.graveyard[p] and s.can_exile_grave(p,p)

static func _spells(s: GameState,p: int,chosen: Array) -> Array:
	var pool := []
	for owner in 2:
		if not s.can_exile_grave(owner,p): continue
		for card: CardData in s.graveyard[owner]:
			if card.card_type in [Enums.CardType.SPELL,Enums.CardType.CONTINUOUS_SPELL]: pool.append([owner,card])
	for pair: Array in chosen:
		if pair not in pool: return []
		pool.erase(pair)
	return pool

static func _choose_spells(s: GameState,p: int,c: CardData,u: UnitInstance,chosen: Array,turn: int) -> Dictionary:
	if not _erika_ready(s,p,c,u,turn): return {}
	var opts := {}
	if not chosen.is_empty():
		var finish := _erika_damage.bind(s,p,c,u,chosen,turn)
		opts["确认移出 · X=%d · 各受%d点神圣伤害" % [chosen.size(),chosen.size()]] = Rules.Command.new(finish).as_callable()
	for pair: Array in _spells(s,p,chosen):
		var label := "选择第%d张 · %s墓地 · %s (%s)" % [chosen.size()+1,"我方" if pair[0] == p else "对方",pair[1].card_name,pair[1].id]
		var pick := _choose_spells.bind(s,p,c,u,chosen+[pair],turn)
		opts[label] = Rules.Command.new(Callable(),pick).as_callable()
	return opts

static func _erika_damage(s: GameState,p: int,c: CardData,u: UnitInstance,chosen: Array,turn: int) -> void:
	if not _erika_ready(s,p,c,u,turn): return
	var pool := _spells(s,p,[])
	for pair: Array in chosen:
		if pair not in pool: return
		pool.erase(pair)
	if u: s.leave_field(u,s.removed[p])
	elif not s.move_card_to_removed(p,c,"graveyard"): return
	for pair: Array in chosen: s.move_card_to_removed(pair[0],pair[1],"graveyard")
	s.rule_action_resolved(p)
	var q := 1-p
	var fallen: Array[UnitInstance] = []
	for target: UnitInstance in s.boards[q].face_up_units():
		if target.card_data.card_type != Enums.CardType.BATTLE_SPIRIT or not target.allows_effect(p,c) or target.immune_to_opponent_battle_spirit_effects(): continue
		if DamageResolver.deal(s,target,chosen.size(),u): fallen.append(target)
	if not s.player_immune_to(q,p): s.apply_damage_to_player(q,chosen.size(),false,p)
	for target: UnitInstance in fallen: s.leave_field(target,s.graveyard[q],u,false,true)
