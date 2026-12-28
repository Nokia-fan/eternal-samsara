extends RefCounted

const Units := preload("res://core/M1Units.gd")
const Rules := preload("res://core/FantasyDamage.gd")
const SPIRIT := Enums.CardType.BATTLE_SPIRIT

## 仅在实伤落地后记录。攻击与突袭共用一次战伤，不额外起动第二次死亡。
static func dealt(s: GameState, source: UnitInstance, recipient: Variant, combat: bool, spent: Dictionary) -> void:
	if not s.print_mode or s.is_game_over or not source: return
	if combat: preload("res://core/PrintRunes.gd").combat_damage(s,source,spent)
	if Rules.non_keyword_suppressed(s,source): return
	if combat and recipient is UnitInstance and recipient.is_destroyed() and recipient.card_data.card_type == SPIRIT:
		preload("res://core/PrintArms.gd").battle_destroyed(s,source)
	var p := source.owner_id
	match source.card_data.id:
		"SP-47":
			if combat and recipient is UnitInstance and recipient.owner_id != p: _queue(s,source)
		"M9-26":
			if is_same(recipient,1-p) and Enums.Element.EARTH in s.available_mana(p):
				s.draw_card(p)
		"G2-135":
			if not combat or not preload("res://core/M23Effects.gd").meets(s,p,{Enums.Element.LIGHT:2}): return
			var key := "G2-135:%d" % source.get_instance_id()
			if spent.has(key): return
			spent[key] = true
			# 免疫判定使用本次触发的种类，不沿用造成伤害前的起动式或魔法。
			var menus := s.with_effect_scope("trigger",p,_death_choices.bind(s,source,[],5))
			if menus.size() > 1: _queue(s,source)

static func received(s: GameState, u: UnitInstance, source: UnitInstance, amount: int, combat: bool) -> void:
	if not s.print_mode or s.is_game_over or amount <= 0 or Rules.non_keyword_suppressed(s,u): return
	match u.card_data.id:
		"P1-04":
			if not PrintDuel.FantasyEvents.triggers_blocked(s,u):
				u.temporary_opponent_immunity = true
				PrintDuel._more_attacks(s,u,true)
		"SP-97":
			if source and source != u and _affected(s,u,source): _queue(s,u,source,amount)
		"M11-52":
			if combat and s.available_mana(u.owner_id).count(Enums.Element.DARK) >= 2: _queue(s,u)

static func _queue(s: GameState, u: UnitInstance, target: UnitInstance = null, amount: int = 0) -> void:
	s.pending_leave_triggers.append({"kind":"fantasy_hit","owner_id":u.owner_id,"card":u.card_data,
		"source":u,"target":target,"amount":amount})

static func _affected(s: GameState, source: UnitInstance, u: UnitInstance) -> bool:
	if not u or u not in s.boards[u.owner_id].face_up_units(): return false
	if not u.allows_effect(source.owner_id,source.card_data): return false
	return u.owner_id == source.owner_id or not u.immune_to_opponent_battle_spirit_effects()

static func _eligible(s: GameState, source: UnitInstance, u: UnitInstance) -> bool:
	return u.owner_id != source.owner_id and u.card_data.card_type == SPIRIT and not u.is_destroyed() \
		and u in Units.all_units(s.boards[u.owner_id]) and Units.targetable(s,source.owner_id,source.card_data,u)

static func _neutral(u: UnitInstance) -> int:
	# 104.2、818.2。X 取零，场上的无属性费用变化仍计入。
	var count := u.field_total_cost()
	for element: int in u.card_data.element_cost:
		if element != Enums.Element.NEUTRAL: count -= int(u.card_data.element_cost[element])
	return maxi(0,count)

static func choices(s: GameState, event: Dictionary) -> Dictionary:
	var source: UnitInstance = event.source
	var result := {}
	match event.card.id:
		"SP-47":
			for target: UnitInstance in s.boards[1-source.owner_id].face_up_units():
				if target.card_data.card_type != SPIRIT or not _affected(s,source,target): continue
				var label := "破坏对方%s%d · %s" % ["攻" if target.current_zone == Enums.ZoneType.ATTACK_ZONE else "防",target.slot_index+1,target.card_data.card_name]
				result[label] = _angel_destroy.bind(s,source,target)
		"G2-135": return _death_choices(s,source,[],5)
		"SP-97":
			if _affected(s,source,event.target):
				result["比斯特 · 对%s返还%d点物理伤害" % [event.target.card_data.card_name,event.amount]] = _special.bind(s,source,event.target,event.amount)
		"M11-52":
			result["鬼谷子·阴 · 对方玩家和全部战魂、载具各受5点黑暗伤害"] = _darkness.bind(s,source)
	result["不发动 · "+event.card.card_name] = func() -> void: pass
	return result

## 确认前不移动任何牌。每步保留已选实例与剩余额度，零无属性费用也允许选择。
static func _death_choices(s: GameState, source: UnitInstance, selected: Array, budget: int) -> Dictionary:
	var result := {}
	var candidates := Units.all_units(s.boards[1-source.owner_id])
	candidates.sort_custom(func(a: UnitInstance,b: UnitInstance) -> bool: return _neutral(a) < _neutral(b))
	for target: UnitInstance in candidates:
		if target in selected or not _eligible(s,source,target): continue
		var cost := _neutral(target)
		if cost > budget: continue
		var label := "死亡 · 选择%s（无%d，余%d）" % [
			Units.label(source.owner_id,target).replace("敌方","对方"),cost,budget-cost]
		result[label] = _death_choices.bind(s,source,selected+[target],budget-cost)
	if not selected.is_empty():
		result["确认破坏%d张战魂 · 无属性费用合计%d" % [selected.size(),5-budget]] = _destroy.bind(s,source,selected)
	result["不发动 · 天启四骑士—死亡"] = func() -> void: pass
	return preload("res://core/M23Actions.gd").once(result)

static func _angel_destroy(s: GameState, source: UnitInstance, target: UnitInstance) -> void:
	if _affected(s,source,target) and target.card_data.card_type == SPIRIT:
		s.leave_field(target,s.graveyard[target.owner_id],source,false,true)

static func _destroy(s: GameState, source: UnitInstance, selected: Array) -> void:
	for target: UnitInstance in selected:
		if not s.is_game_over and _eligible(s,source,target):
			Units.leave(s,target,s.graveyard[target.owner_id],source,true)

static func _special(s: GameState, source: UnitInstance, target: UnitInstance, amount: int) -> void:
	if not _affected(s,source,target) or s.boards[target.owner_id].prevents_special_damage(target): return
	if DamageResolver.deal(s,target,amount,source):
		s.leave_field(target,s.graveyard[target.owner_id],source,false,true)

static func _darkness(s: GameState, source: UnitInstance) -> void:
	var p := 1-source.owner_id
	var targets := s.boards[p].face_up_units()
	var hit := DamageResolver.hit(s,p,5,source,false,true)
	DamageResolver.apply_hit(s,p,hit,source)
	for target: UnitInstance in targets:
		if s.is_game_over: return
		_special(s,source,target,5)
