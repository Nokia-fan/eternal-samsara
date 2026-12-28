extends RefCounted

## 209.4、824.5。只在实际结算时暂停，沿用同一份伤害，不重算护盾或消耗第二次转移。
const EVENT := "before_damage"
const COVER := "ness_cover"

static func offer(s: GameState, hit: DamageResolver.Hit, controller: int, resume: Callable) -> bool:
	if hit.decided or not s.print_mode or s.is_game_over or hit.amount <= 0: return false
	var p: int = hit.target if hit.target is int else hit.target.owner_id
	if hit.target is int:
		if s.effect_chain.is_resolving and s.player_immune_to(p,s.effect_chain.current_controller): return false
		if not hit.unpreventable and (s.prevents_player_damage(p) or s.used.has("M13-27:next:%d" % p)): return false
	elif hit.target not in s.boards[p].face_up_units(): return false
	var event := {"kind":EVENT,"owner_id":p,"hit":hit,"resume":resume}
	if controller == 1-p and not hit.unpreventable:
		var sources := _guards(s,p,hit)
		if not sources.is_empty():
			event.card = sources[0].card_data
			event.sources = sources
	if not event.has("card"):
		hit.decided = true
		return false
	# 战斗受击翻开的效果在本次战斗伤害处理完之后才结算。
	if hit.combat: s.pending_leave_triggers.push_front(event)
	else: s.pending_leave_triggers.append(event)
	return true

static func _guards(s: GameState,p: int,hit: DamageResolver.Hit) -> Array[UnitInstance]:
	var result: Array[UnitInstance] = []
	if hit.target is UnitInstance and hit.target.card_data.card_type != Enums.CardType.BATTLE_SPIRIT: return result
	if s.mana_count(p,Enums.Element.WATER) < 1: return result
	var board := s.boards[p]
	for u: UnitInstance in board.get_attack_units() + board.get_guard_units():
		if u.face_down and u.card_data.id == "M14-18" and not is_same(u,hit.target) and not u.effects_suppressed_this_turn:
			result.append(u)
	return result

static func choices(s: GameState,event: Dictionary) -> Dictionary:
	var p: int = event.owner_id
	var options := {}
	if event.kind == COVER:
		if _can_cover(s,event.unit):
			options["重新盖放 · 洛克·内斯"] = _cover.bind(s,event.unit)
			options["不发动 · 保持翻开"] = _skip
		return options
	var hit: DamageResolver.Hit = event.hit
	var name: String = "我方玩家" if hit.target is int else hit.target.card_data.card_name
	var valid := _guards(s,p,hit)
	for u: UnitInstance in event.sources:
		if u not in valid: continue
		var zone := "攻击" if u.current_zone == Enums.ZoneType.ATTACK_ZONE else "防守"
		options["翻开%s区 %d · 防止%s的 %d 点伤害" % [zone,u.slot_index+1,name,hit.amount]] = _guard.bind(s,event,u)
	options["不发动 · %s将受到 %d 点伤害" % [name,hit.amount]] = _guard.bind(s,event,null)
	return options

static func _guard(s: GameState,event: Dictionary,u: UnitInstance) -> void:
	var hit: DamageResolver.Hit = event.hit
	hit.decided = true
	if u and u in _guards(s,event.owner_id,hit) and hit.amount > 0:
		PrintDuel.Ambush.reveal(s,u)
		hit.prevented += hit.amount
		hit.amount = 0
		if hit.target is UnitInstance and _can_cover(s,u):
			s.pending_leave_triggers.push_front({"kind":COVER,"owner_id":u.owner_id,"card":u.card_data,"unit":u})
	event.resume.call(s)

static func _can_cover(s: GameState,u: UnitInstance) -> bool:
	return s.active_player_id == u.owner_id and PrintDuel.Ambush._can_cover(s,u)

static func _cover(s: GameState,u: UnitInstance) -> void:
	if not _can_cover(s,u): return
	u.last_cover_turn = s.current_turn
	PrintDuel.Ambush._reset_and_cover(s,u)

static func _skip() -> void:
	pass
