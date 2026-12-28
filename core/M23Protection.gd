extends RefCounted

## 804.4、824、829。只保存本回合已结算的防止和转移。规则替换跟随新基础卡，离场后同名牌不继承。
const A := preload("res://core/M23Actions.gd")
const Act := preload("res://core/ActivatedEffect.gd")
const Spells := preload("res://core/M23Spells.gd")
const WATER := Enums.Element.WATER
const KEY := "m23_protections"

static func current(target: Variant) -> Variant:
	return target.current_target() if target is UnitInstance else target

static func add(s: GameState,kind: String,target: Variant,value: Variant) -> void:
	var entries: Array = s.used.get(KEY,[])
	entries.append({"kind":kind,"target":target,"value":value,"index":entries.size()})
	s.used[KEY] = entries

static func latest(s: GameState,kind: String,target: Variant) -> Dictionary:
	var entries: Array = s.used.get(KEY,[])
	for index in range(entries.size()-1,-1,-1):
		var item: Dictionary = entries[index]
		if item.kind == kind and is_same(current(item.target),target): return item
	return {}

## 829.2 对同一对象的下一次伤害，最后指定的代受者优先。更晚的全伤害转移也覆盖旧的特殊伤害转移。
static func new_transfer(s: GameState,target: Variant) -> void:
	if not s.used.has(KEY): return
	var special := latest(s,"special",target)
	if not special.is_empty(): special.value = null
	add(s,"next",target,true)

static func special_receiver(s: GameState,target: Variant) -> UnitInstance:
	var item := latest(s,"special",target)
	if item.is_empty() or not item.value: return null
	var receiver: UnitInstance = item.value.current_target()
	return receiver if A.face_up(s,receiver) else null

static func consume_special(s: GameState,target: Variant) -> void:
	var item := latest(s,"special",target)
	if item.is_empty(): return
	item.value = null
	s.damage_transfers.erase(target)
	if target is UnitInstance: target.redirect_next_to_owner = false

static func to_owner(s: GameState,source: UnitInstance,original: Variant) -> bool:
	if not source or not s.used.has(KEY): return false
	var redirect := latest(s,"return",source)
	if redirect.is_empty(): return false
	if s.damage_transfers.has(original) or (original is UnitInstance and original.redirect_next_to_owner):
		var later := latest(s,"next",original)
		if not later.is_empty() and later.index > redirect.index: return false
	return true

static func stops_player_hit(s: GameState,p: int,source: UnitInstance) -> bool:
	if not source: return false
	return not latest(s,"sea:%d"%p,source).is_empty()

## 824.2、824.4。同一战斗内用 spent 算预估，不从实际余额扣两次。
static func absorb(s: GameState,target: UnitInstance,amount: int,consume: bool,spent: Dictionary) -> int:
	for item: Dictionary in s.used.get(KEY,[]):
		if amount <= 0: break
		if item.kind != "absorb" or current(item.target) != target: continue
		var key := "m23_prevent:%d"%item.index
		var n := int(spent.get(key,item.value))
		if n <= 0: continue
		var block := mini(amount,n)
		amount -= block
		spent[key] = n-block
		if consume: item.value = n-block
	return amount

static func choices(s: GameState,p: int,c: CardData) -> Dictionary:
	match A.Rules.sid(c):
		"M2-110":
			var reflect := func(u: UnitInstance) -> void: add(s,"return",u,true)
			return Spells.one_unit(s,p,c,[1-p],"战斗伤害由其控制者承受",reflect)
		"M3-84":
			var guard := func(u: UnitInstance) -> void: add(s,"sea:%d"%p,u,true)
			return Spells.one_unit(s,p,c,[1-p],"防止对我方玩家的战斗伤害",guard)
		"M3-80":
			var choices_out := {}
			for side: int in [1-p,p]:
				for u: UnitInstance in A.Members.all_units(s.boards[side]):
					if not A.affects(s,p,c,u): continue
					choices_out["冰霜伤害2 · "+A.place_label(p,u,s)] = EffectChain.preselect(_shield_options.bind(s,p,c,u))
			return choices_out
	return {}

static func _shield_options(s: GameState,p: int,c: CardData,hit: UnitInstance) -> Dictionary:
	var result := {}
	for side: int in [p,1-p]:
		for u: UnitInstance in A.Members.all_units(s.boards[side]):
			if not A.affects(s,p,c,u): continue
			result["防止2点伤害 · "+A.place_label(p,u,s)] = _frost.bind(s,p,c,hit,u)
	return Spells.cast_options(s,p,c,result)

static func _frost(s: GameState,p: int,c: CardData,first: UnitInstance,second: UnitInstance) -> void:
	var victim := first.current_target()
	if not A.affects(s,p,c,victim): return
	# 826.1。首项被完全防止或转移，原战魂未承受注明伤害时不继续。
	var result := DamageResolver.hit(s,victim,2,null,false,true)
	if DamageResolver.apply_hit(s,victim,result): A.destroy(victim,s)
	if result.received_by(victim) < 2 or s.is_game_over: return
	var protected := second.current_target()
	if A.affects(s,p,c,protected): add(s,"absorb",protected,2)

static func kung_fu(s: GameState,u: UnitInstance) -> Dictionary:
	var p := u.owner_id
	var c := u.card_data
	if A.Members.all_units(s.boards[p]).is_empty() and A.Members.all_units(s.boards[1-p]).is_empty(): return {}
	var choices_out := {}
	if not s.player_immune_to(p,p):
		choices_out["王朗 · 保护我方玩家"] = EffectChain.preselect(_receivers.bind(s,p,c,p))
	for ally: UnitInstance in A.Members.all_units(s.boards[p]):
		if not A.affects(s,p,c,ally): continue
		if _receivers(s,p,c,ally).is_empty(): continue
		choices_out["王朗 · 保护"+A.place_label(p,ally,s)] = EffectChain.preselect(_receivers.bind(s,p,c,ally))
	return choices_out

static func _receivers(s: GameState,p: int,c: CardData,protected: Variant) -> Dictionary:
	var other := func(u: UnitInstance) -> bool: return not is_same(current(protected),u)
	var redirect := func(receiver: UnitInstance) -> void:
		var who: Variant = current(protected)
		if who is UnitInstance and (who.owner_id != p or not A.affects(s,p,c,who)): return
		if who is int and s.player_immune_to(who,p): return
		add(s,"special",who,receiver)
	return A.units(s,p,c,[1-p,p],"承受下一次特殊伤害",redirect,other)

## 点数取结算时的场上水属性牌。按当前属性逐张查，包含自身、乘员、武装与结界，排除法力石。
static func water_count(s: GameState,p: int) -> int:
	var b := s.boards[p]
	var n := 0
	for u: UnitInstance in A.Members.all_units(b):
		if u.has_element(WATER): n += 1
		for arm: Dictionary in u.attached_arms:
			if arm.card.has_element(WATER): n += 1
	for entry: Dictionary in A.Magic.entries(s,p,false):
		if entry.card.has_element(WATER): n += 1
	if b.formation_slot and b.formation_slot.has_element(WATER): n += 1
	return mini(3,n)

static func atlantis(s: GameState,p: int,slot: int,c: CardData) -> Dictionary:
	var board := s.boards[p]
	if slot not in range(board.magic_slots.size()) or board.magic_slots[slot] != c: return {}
	var serial := board.magic_generation[slot]
	var present := func() -> bool: return board.magic_slots[slot] == c and board.magic_generation[slot] == serial
	var label := "亚特兰蒂斯 · 防止我方玩家伤害 · 当前%d点"%water_count(s,p)
	var protect := func() -> void:
		# 与甲骨真经同为本回合可累计、未用完时继续生效的玩家防止量。
		var key := "M1-106:%d"%p
		s.used[key] = int(s.used.get(key,0))+water_count(s,p)
	return Act.wrap(s,p,"M3-85:%d:%d:%d"%[p,slot,serial],{label:protect},1,present)
