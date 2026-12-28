extends RefCounted

const Runes := preload("res://core/PrintRunes.gd")
const ORBS := ["S11-C21","S8-112","S9-109","SA-106"]
const HATCH := ["FH-98","G1-26","GT-134"]
const PLACED := ORBS + HATCH + ["KS-99","MR-80","M12-78","P3-X29","M4-74","ST3-54","M8-78","GT-153"]

static func _ready(s: GameState,p: int,i: int,c: CardData,serial: int) -> bool:
	if not s.boards[p].matches_magic(i,c,serial) or not CardEffectRuntime.permits_timing(s,p,c,"ACTIVATE"): return false
	if c.id == "M12-78":
		return s.active_player_id != p and s.available_mana(p).count(Enums.Element.DARK) >= 4 and s.hand[p].any(_ellen)
	if c.id in HATCH: return p == s.active_player_id and not s.deck[p].is_empty()
	if c.id in ORBS: return not s.deck[p].is_empty()
	if c.id in ["M4-74","ST3-54"]: return not s.deck[p].is_empty()
	if c.id == "P3-X29": return s.mana_count(p,Enums.Element.EARTH) >= 2 and not _ambush(s,p).is_empty()
	if c.id == "MR-80": return p == s.active_player_id and s.curse_counters[p] >= 2
	return true

static func choices(s: GameState,p: int,i: int,c: CardData) -> Dictionary:
	var b := s.boards[p]
	if not s.has_priority(p) or i < 0 or i >= b.magic_slots.size(): return {}
	var serial := b.magic_generation[i]
	var key := "timed_magic:%d:%d" % [p,serial]
	var ready := _ready.bind(s,p,i,c,serial)
	if s.used.has(key) or not ready.call(): return {}
	var choices := {}
	if c.id == "GT-153":
		for target: UnitInstance in PrintDuel.M1Units.all_units(b):
			if not _elf_target(s,p,c,target): continue
			var label := "破坏精灵并抽一张 · "+preload("res://core/EarlyRules.gd").label(p,target)
			var valid := func() -> bool: return ready.call() and _elf_target(s,p,c,target)
			choices[label] = Runes.Activation.new(s,p,c,key,valid,_elf_draw.bind(s,p,c,target)).command()
		return choices
	if c.id == "M12-78":
		for owner in 2:
			var side := "我方" if owner == p else "对方"
			if not s.player_immune_to(owner,p):
				choices["黑暗伤害 · "+side+"玩家"] = _show_ellen.bind(s,p,c,owner,null,[])
			for target: UnitInstance in s.boards[owner].face_up_units():
				if Runes._spell_target(s,p,c,target):
					choices["黑暗伤害 · "+side+PrintDuel.TurnUnits.name_at(target)] = _show_ellen.bind(s,p,c,owner,target,[])
	if c.id in HATCH:
		# 303.2、303.4、826.3。场上目标在起动时指定，卡组内个别卡在结算时选。
		for target: UnitInstance in b.face_up_units():
			for kind: String in ["龙","鸟"]:
				if not _can_return(s,p,c,target,kind): continue
				var label := "宣言%s · 回卡组底 · %s" % [kind,PrintDuel.TurnUnits.name_at(target)]
				choices[label] = Runes.Activation.new(s,p,c,key,
					_hatch_ready.bind(s,p,i,c,serial,target,kind),_hatch.bind(s,p,c,target,kind)).command()
		return choices
	if c.id in ORBS: choices["检视卡组顶一张"] = _inspect.bind(s,p)
	if c.id == "P3-X29": choices["从手牌盖放一张西游埋伏战魂"] = _ambush.bind(s,p)
	if c.id in ["M4-74","ST3-54"]: choices["展示卡组底一张 · 龙战魂加入手牌，其余回顶"] = _dragon.bind(s,p)
	if c.id == "M8-78": choices["对对方所有战魂各造成3点自然伤害"] = _wind.bind(s,p,c)
	if c.id == "KS-99": choices["对方本回合不能使用魔法"] = _silence.bind(s,1-p)
	if c.id == "MR-80":
		for target: CardData in s.graveyard[p]:
			if target.card_type == Enums.CardType.BATTLE_SPIRIT and "妖怪道士" in target.card_name:
				choices["移除两个诅咒指示物 · 回手 "+target.card_name] = _recover.bind(s,p,target)
	for label: String in choices:
		choices[label] = Runes.Activation.new(s,p,c,key,ready,choices[label]).command()
	return choices

static func _elf_target(s: GameState,p: int,c: CardData,u: UnitInstance) -> bool:
	return u.owner_id == p and "精灵" in u.card_data.subtypes and preload("res://core/EarlyRules.gd").target(s,p,c,u)

static func _elf_draw(s: GameState,p: int,c: CardData,chosen: UnitInstance) -> void:
	var target := chosen.current_target()
	if _elf_target(s,p,c,target):
		PrintDuel.M1Units.leave(s,target,s.graveyard[p],null,true,false,p,false,true,s.draw_card.bind(p))

static func _ambush(s: GameState,p: int) -> Dictionary:
	var out := {}
	for spirit: CardData in s.hand[p]:
		if spirit.has_ambush and "西游" in spirit.subtypes:
			out.merge(PrintDuel.placement_options(s,p,spirit,s.hand[p],true))
	return out

static func _dragon(s: GameState,p: int) -> Dictionary:
	if s.deck[p].is_empty(): return {}
	var card: CardData = s.deck[p].back()
	var take := card.card_type == Enums.CardType.BATTLE_SPIRIT and "龙" in card.subtypes
	var title := "展示 · "+card.card_name+("加入手牌" if take else "放回卡组顶")
	return {title:_return_dragon.bind(s,p,card,take)}

static func _return_dragon(s: GameState,p: int,card: CardData,take: bool) -> void:
	if s.deck[p].is_empty() or s.deck[p].back() != card: return
	s.deck[p].pop_back()
	if take: s.hand[p].append(card)
	else: s.deck[p].push_front(card)

static func _wind(s: GameState,p: int,c: CardData) -> void:
	for unit: UnitInstance in s.boards[1-p].face_up_units():
		if not Runes._spell_target(s,p,c,unit): continue
		var hit := DamageResolver.hit(s,unit,3,null,false,true)
		var destroyed := DamageResolver.apply_hit(s,unit,hit,null,true)
		if hit.received_by(unit) > 0:
			s.used["east_wind"] = true
			s.used["east_wind:%d:%d" % [p,unit.get_instance_id()]] = true
		if destroyed: s.leave_field(unit,s.graveyard[1-p],null,false,true)

static func _silence(s: GameState,p: int) -> void:
	s.used["silence%d" % p] = true

static func _inspect(s: GameState,p: int) -> Dictionary:
	if s.deck[p].is_empty(): return {}
	var card: CardData = s.deck[p].front()
	var title := "检视 · %s · " % card.card_name
	return {title+"放回卡组顶":_return_top.bind(s,p,card,false),title+"放到卡组底":_return_top.bind(s,p,card,true)}

static func _return_top(s: GameState,p: int,card: CardData,bottom: bool) -> void:
	if bottom and not s.deck[p].is_empty() and s.deck[p].front() == card:
		s.deck[p].append(s.deck[p].pop_front())

static func _recover(s: GameState,p: int,target: CardData) -> void:
	if p != s.active_player_id or s.curse_counters[p] < 2 or target not in s.graveyard[p]: return
	s.curse_counters[p] -= 2
	s.graveyard[p].erase(target)
	s.hand[p].append(target)

static func _can_return(s: GameState,p: int,c: CardData,u: UnitInstance,kind: String) -> bool:
	return u in s.boards[p].face_up_units() and u.card_data.card_type == Enums.CardType.BATTLE_SPIRIT \
		and kind in u.card_data.subtypes and not u.blocks_effect_move() and u.allows_effect(p,c)

static func _hatch_ready(s: GameState,p: int,i: int,c: CardData,serial: int,u: UnitInstance,kind: String) -> bool:
	return _ready(s,p,i,c,serial) and _can_return(s,p,c,u,kind)

static func _hatch(s: GameState,p: int,c: CardData,u: UnitInstance,kind: String) -> Dictionary:
	var deck := s.deck[p]
	var names := PackedStringArray()
	for i in mini(5,deck.size()): names.append(deck[i].card_name)
	var shown := "展示 · " + "、".join(names) + " · "
	var out := {}
	for i in names.size():
		var card: CardData = deck[i]
		if card.card_type != Enums.CardType.BATTLE_SPIRIT or kind not in card.subtypes: continue
		var after := _return_hatched.bind(s,p,c,u,kind)
		var slots := PrintDuel.placement_options(s,p,card,deck,false,after,i)
		if not slots.is_empty():
			out[shown+"选第%d张 %s" % [i+1,card.card_name]] = PrintDuel.placement_options.bind(s,p,card,deck,false,after,i)
	if out.is_empty(): out[shown+"无可放置的"+kind] = func() -> void: pass
	return out

static func _return_hatched(s: GameState,p: int,c: CardData,u: UnitInstance,kind: String) -> void:
	var target := u.current_target()
	if _can_return(s,p,c,target,kind): s.leave_field(target,s.deck[p])

static func _ellen(card: CardData) -> bool:
	return card.card_type == Enums.CardType.BATTLE_SPIRIT and "艾伦" in card.card_name

# 303.4、304.1.g。结算才选个别手牌。已入链的起动不再检查四暗。
static func _show_ellen(s: GameState,p: int,c: CardData,owner: int,u: UnitInstance,shown: Array) -> Dictionary:
	var options := {}
	if shown.size() < 5:
		for card: CardData in s.hand[p]:
			if not _ellen(card) or shown.count(card) >= s.hand[p].count(card): continue
			var label := "展示第%d张 · %s" % [shown.size()+1,card.card_name]
			options[label] = _show_ellen.bind(s,p,c,owner,u,shown+[card])
	if not shown.is_empty():
		var amount := shown.size()*2
		options["结束展示 · %d点黑暗伤害" % amount] = _theater_damage.bind(s,p,c,owner,u,shown)
	return options

static func _theater_damage(s: GameState,p: int,c: CardData,owner: int,u: UnitInstance,shown: Array) -> void:
	for card: CardData in shown:
		if shown.count(card) > s.hand[p].count(card): return
	var amount := shown.size()*2
	if not u:
		if not s.player_immune_to(owner,p): s.apply_damage_to_player(owner,amount,false,p)
		return
	var target := u.current_target()
	if not Runes._spell_target(s,p,c,target) or s.boards[target.owner_id].prevents_special_damage(target): return
	if DamageResolver.deal(s,target,amount):
		s.leave_field(target,s.graveyard[target.owner_id],null,false,true)
