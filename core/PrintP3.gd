extends RefCounted
## 需要同时检查使用条件、效果归属与明置状态的 P3 瞬间魔法。
const Damage := preload("res://core/DamageResolver.gd")
const KNIFE := "P3-S38"
const HAVOC := "P3-X35"
const IDS := [KNIFE,HAVOC]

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

static func _havoc(s: GameState,p: int,c: CardData) -> Dictionary:
	if not s.permits_card(p,c) or not s.has_spell_source(p,c): return {}
	s.consume_play_source(p,c)
	s.removed[p].append(c)
	s.queue_banish_trigger(p,c,"chain")
	# 303.3.b：“所有”在结算时确定，整批受伤后再处理破坏离场。
	var destroyed: Array[UnitInstance] = []
	for target: UnitInstance in _spirits(s,1-p):
		# 实际伤害包仍处理受伤触发，禁用防止与转移，不消耗替代承受次数。
		var hit := Damage.hit(s,target,12,null,false,true,true,{},false)
		if Damage.apply_hit(s,target,hit):
			destroyed.append(target)
	for target: UnitInstance in destroyed:
		s.leave_field(target,s.graveyard[1-p],null,false,true)
	return Damage.choices(s,0)
