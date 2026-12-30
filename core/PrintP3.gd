extends RefCounted
## P3 与 SP 瞬间魔法。检查使用条件、效果归属与明置状态。
const GraveChoice := preload("res://core/GraveReferences.gd").GraveChoice
const Declaration := preload("res://core/ActivatedEffect.gd").Declaration
const Damage := preload("res://core/DamageResolver.gd")
const BORROW := "P3-S44"
const KNIFE := "P3-S38"
const HAVOC := "P3-X35"
const IDS := [KNIFE,HAVOC]
const SPELLS := IDS + [BORROW,"SP-141","SP-150","SP-124"]

static func _spirits(s: GameState,p: int) -> Array[UnitInstance]:
	var result: Array[UnitInstance] = []
	for u: UnitInstance in s.boards[p].face_up_units(true):
		if u.card_data.card_type == Enums.CardType.BATTLE_SPIRIT:
			result.append(u)
	return result

static func _knife_condition(s: GameState,p: int) -> bool:
	# 盖放牌只证明使用条件成立，不读取它的牌名、类型、特征或攻击力。
	var board := s.boards[p]
	for u: UnitInstance in board.get_attack_units()+board.get_guard_units():
		if u.face_down: return true
		if u.card_data.card_type == Enums.CardType.BATTLE_SPIRIT and "策士" in u.card_data.subtypes:
			return true
	return false

static func _label(u: UnitInstance,p: int) -> String:
	return "%s%s%d·%s" % ["我方" if u.owner_id == p else "对方","攻" if u.current_zone == Enums.ZoneType.ATTACK_ZONE else "防",u.slot_index+1,u.card_data.card_name]

static func choices(s: GameState,p: int,c: CardData,preferred: UnitInstance = null) -> Dictionary:
	var options := {}
	if not s.permits_card(p,c) or not s.has_spell_source(p,c): return options
	if c.id == BORROW: return _borrow_targets(s,p,c)
	if c.id == "SP-124":
		if _knife_condition(s,p): options["火烧藤甲兵 · 对方所有翻开战魂"] = _havoc.bind(s,p,c)
		return options
	if c.id in ["SP-141","SP-150"]:
		if c.id == "SP-150" and CardDatabase.get_card("M14-36") not in s.removed[p]: return {}
		for side in [p,1-p]:
			for u: UnitInstance in s.boards[side].face_up_units():
				if preferred and preferred != u: continue
				if _legal_target(s,p,c,u): options[_label(u,p)] = _strike.bind(s,p,c,u)
		return options
	if c.id == HAVOC:
		for u: UnitInstance in _spirits(s,p):
			if "逆行者" in u.card_data.subtypes and u.card_data.total_cost >= 6:
				options["移出此卡 · 对方所有翻开战魂各受 12 点物理伤害"] = _havoc.bind(s,p,c)
				break
		return options
	if c.id != KNIFE or not _knife_condition(s,p): return options
	var enemies := _spirits(s,1-p)
	var references := _spirits(s,p) + enemies
	for target: UnitInstance in enemies:
		if preferred and target != preferred: continue
		# 835：目标方向按施法者，效果按对方自己的效果判定，故不受魔抗或免疫对方效果阻挡。
		if not target.allows_effect(1-p,c): continue
		for reference: UnitInstance in references:
			if reference == target: continue
			var label := "%s 受伤 · 取%s攻击力 (X=%d)" % [_label(target,p),_label(reference,p),maxi(0,reference.current_ap)]
			options[label] = _knife.bind(s,p,c,target,reference)
	return options

static func _borrow_targets(s: GameState,p: int,c: CardData) -> Dictionary:
	var out := {}
	if not s.can_exile_grave(p,p) or _borrow_choices(s,p).is_empty(): return out
	for index in s.graveyard[p].size():
		var card: CardData = s.graveyard[p][index]
		if card.card_type != Enums.CardType.BATTLE_SPIRIT or "策士" not in card.subtypes or not s.can_move_grave(p,card,"",p): continue
		var target := GraveChoice.new()
		target.owner = p
		target.index = index
		target.card = card
		var declaration := Declaration.new()
		declaration.validate = target.present.bind(s)
		declaration.prepare = target.declare.bind(s)
		declaration.action = _borrow.bind(s,p,c,target)
		out["移出墓地%d · %s" % [index+1,card.card_name]] = declaration.perform.bind(declaration)
	return out

static func _borrow_choices(s: GameState,p: int) -> Dictionary:
	var out := {}
	var pile := s.graveyard[1-p]
	for index in pile.size():
		var card: CardData = pile[index]
		if card.card_type != Enums.CardType.BATTLE_SPIRIT: continue
		var placements := PrintDuel.placement_options(s,p,card,pile,false,Callable(),index)
		for label: String in placements:
			out["对方墓地%d · %s" % [index+1,label]] = placements[label]
	return out

static func _borrow(s: GameState,p: int,c: CardData,target: GraveChoice) -> Dictionary:
	if not s.permits_card(p,c) or not s.has_spell_source(p,c): return {}
	s.consume_play_source(p,c)
	var card := target.reference if target.reference else target.card
	var index := s.graveyard[p].find(card) if target.reference else (target.index if target.present(s) else -1)
	var out := {}
	if index >= 0 and s.move_card_to_removed(p,card,"graveyard",index):
		out = _borrow_choices(s,p)
	return PrintDuel.Spells.Draw._finish(s,p,c,out)

static func _knife(s: GameState,p: int,c: CardData,target: UnitInstance,reference: UnitInstance) -> Dictionary:
	if not s.permits_card(p,c) or not s.has_spell_source(p,c): return {}
	# 锁定宣告时的两张牌。结算时不能改取同格的新牌，也不能读取重新盖放的牌。
	if target not in _spirits(s,1-p) or not target.allows_effect(1-p,c): return {}
	if reference == target or reference not in _spirits(s,reference.owner_id): return {}
	s.consume_play_source(p,c)
	s.send_magic_to_grave(p,c)
	if s.boards[1-p].prevents_special_damage(target): return {}
	if Damage.deal(s,target,maxi(0,reference.current_ap)):
		s.leave_field(target,s.graveyard[1-p],null,false,true)
	return Damage.choices(s,0)

static func _legal_target(s: GameState,p: int,c: CardData,u: UnitInstance) -> bool:
	if u not in s.boards[u.owner_id].face_up_units() or not s.boards[u.owner_id].accepts_effect(u,p,c): return false
	if c.id == "SP-141": return u.card_data.card_type == Enums.CardType.BATTLE_SPIRIT and u.current_dp < u.max_dp
	return u.owner_id != p and u.card_data.card_type in [Enums.CardType.BATTLE_SPIRIT,Enums.CardType.VEHICLE]

static func _strike(s: GameState,p: int,c: CardData,u: UnitInstance) -> Dictionary:
	if not s.permits_card(p,c) or not s.has_spell_source(p,c): return {}
	s.consume_play_source(p,c)
	s.send_magic_to_grave(p,c)
	if c.id == "SP-150":
		var star := CardDatabase.get_card("M14-36")
		if star not in s.removed[p]: return {}
		s.removed[p].erase(star)
		s.hand[p].append(star)
	if not _legal_target(s,p,c,u): return {}
	if c.id == "SP-141" or Damage.deal(s,u,10):
		s.leave_field(u,s.graveyard[u.owner_id],null,false,true,p)
	return Damage.choices(s,0)

static func _havoc(s: GameState,p: int,c: CardData) -> Dictionary:
	if not s.permits_card(p,c) or not s.has_spell_source(p,c): return {}
	s.consume_play_source(p,c)
	if c.id == HAVOC:
		s.removed[p].append(c)
		s.queue_banish_trigger(p,c,"chain")
	else:
		s.send_magic_to_grave(p,c)
	# 303.3.b：“所有”在结算时确定，整批受伤后再处理破坏离场。
	var destroyed: Array[UnitInstance] = []
	for target: UnitInstance in _spirits(s,1-p):
		# 只有大闹天宫禁用防止和转移。火烧藤甲兵无视免疫，仍允许防止。
		var modified := target.current_ap != target.card_data.attack_power or target.max_dp != target.card_data.defense_power
		var attached := not target.attached_arms.is_empty() or not target.attached_enchantments.is_empty()
		for board: BoardState in s.boards:
			if target in board.shield_targets.values(): attached = true
		var amount := 12 if c.id == HAVOC else (13 if modified or attached else 3)
		var hit := Damage.hit(s,target,amount,null,false,true,c.id == HAVOC,{},c.id != HAVOC)
		if Damage.apply_hit(s,target,hit):
			destroyed.append(target)
	for target: UnitInstance in destroyed:
		s.leave_field(target,s.graveyard[1-p],null,false,true)
	return Damage.choices(s,0)
