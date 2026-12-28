extends RefCounted

## “梦”牌使用成功后登记同一时点的两种可选放置，不能由搭载、替换、送墓或单纯进场重复领取。
const Units := preload("res://core/M1Units.gd")
const Magic := preload("res://core/FieldMagic.gd")
const M23 := preload("res://core/M23Effects.gd")
const ATK := Enums.ZoneType.ATTACK_ZONE
const DEF := Enums.ZoneType.DEFENSE_ZONE
const SPIRIT := Enums.CardType.BATTLE_SPIRIT

static func _eligible(s: GameState, p: int, c: CardData, grave: bool) -> bool:
	if not s.boards[p].allows_unit(c): return false
	if not grave: return Units.key(c)=="M1-97" and s.can_enter_from(p,c,"hand")
	if Units.key(c)!="M1-96" or M23.grave_muted(s) or not s.can_move_grave(p,c,"field",p): return false
	return M23.meets(s,p,{Enums.Element.DARK:2,Enums.Element.NEUTRAL:1})

static func completed(s: GameState, p: int, c: CardData) -> Dictionary:
	if s.is_game_over or p not in [0,1] or not c or "梦" not in c.card_name: return {}
	var candidates := {}
	for grave: bool in [true,false]:
		var pile: Array = s.graveyard[p] if grave else s.hand[p]
		for card: CardData in pile:
			if Units.key(card)!=("M1-96" if grave else "M1-97") or not _eligible(s,p,card,grave): continue
			if not candidates.has(grave): candidates[grave] = []
			if card not in candidates[grave]: candidates[grave].append(card)
	return _places(s,p,candidates,{"step":0})

static func _places(s: GameState, p: int, candidates: Dictionary, state: Dictionary) -> Dictionary:
	var out := {}
	for grave: bool in candidates:
		var pile: Array = s.graveyard[p] if grave else s.hand[p]
		for card: CardData in candidates[grave]:
			if card not in pile or not _eligible(s,p,card,grave): continue
			var action := "暗2无1 · 复活" if grave else "手牌 · 放置"
			for zone: Enums.ZoneType in [ATK,DEF]:
				for slot in 3:
					if not s.boards[p].is_slot_empty(zone,slot): continue
					var label := "规则触发 · %s%s至%s区 %d" % [action,card.card_name,"攻击" if zone==ATK else "防守",slot+1]
					if candidates[grave].size()>1: label += " · "+card.id
					out[label] = _place.bind(s,p,candidates,state,state.step,grave,card,zone,slot)
	if not out.is_empty(): out["不发动 · 不再放置梦战魂"] = _stop.bind(state)
	return out

static func _stop(state: Dictionary) -> void:
	state.step = -1

static func _place(s: GameState, p: int, candidates: Dictionary, state: Dictionary, step: int, grave: bool, c: CardData, zone: Enums.ZoneType, slot: int) -> Dictionary:
	if state.step!=step or s.is_game_over: return {}
	state.step += 1
	candidates.erase(grave)
	var pile: Array = s.graveyard[p] if grave else s.hand[p]
	if c in pile and _eligible(s,p,c,grave):
		PrintDuel._place_by_effect(s,p,c,pile,zone,slot,false,Callable())
	return _places(s,p,candidates,state)

## 503.6、802.5/7、830.3。交战时选结界卡和战魂，先将前者移回拥有者手牌，再给予后一张战魂修正。
static func begin(s: GameState, attacker: UnitInstance, defender: UnitInstance) -> bool:
	if attacker.face_down or defender.face_down: return false
	if attacker.card_data.card_type!=SPIRIT or defender.card_data.card_type!=SPIRIT: return false
	var before := s.pending_leave_triggers.size()
	for u: UnitInstance in [attacker,defender]:
		if Units.key(u.card_data)!="M1-96" or not Units.active(s,u) or s.used.has(_key(u)): continue
		if _attached(s,u).is_empty() or _victims(s,u).is_empty(): continue
		s.queue_card_event(u.owner_id,u.card_data,_offer,{"unit":u,"in_battle":true})
	return s.pending_leave_triggers.size()>before

static func _key(u: UnitInstance) -> String:
	return "M1-96:fight:%d" % u.get_instance_id()

static func _attached(s: GameState, u: UnitInstance) -> Array[Dictionary]:
	var items: Array[Dictionary] = []
	for i in u.attached_arms.size():
		var arm := u.attached_arms[i]
		var text := "武装%d · %s" % [i+1,arm.card.card_name]
		items.append({"arm":arm,"label":text})
	for side: int in [u.owner_id,1-u.owner_id]:
		for item: Dictionary in Magic.entries(s,side,true,u.card_data,side!=u.owner_id):
			var host: UnitInstance = item.host if item.zone=="enchant" else s.boards[side].shield_targets.get(item.index)
			if host==u:
				items.append({"owner_id":side,"magic":item,"label":Magic.target_label(u.owner_id,side,item)})
	return items

static func _victims(s: GameState, u: UnitInstance) -> Array[UnitInstance]:
	var targets: Array[UnitInstance] = []
	for p: int in [1-u.owner_id,u.owner_id]:
		for target: UnitInstance in Units.all_units(s.boards[p]):
			if target.card_data.card_type==SPIRIT and Units.targetable(s,u.owner_id,u.card_data,target):
				targets.append(target)
	return targets

static func _offer(s: GameState, e: Dictionary) -> Dictionary:
	var u: UnitInstance = e.unit.current_target()
	if u not in Units.all_units(s.boards[e.owner_id]) or s.used.has(_key(u)) or _victims(s,u).is_empty(): return {}
	var choices := {}
	for item: Dictionary in _attached(s,u):
		choices["恶梦骑士 · 回手"+item.label] = _targets.bind(s,u,item)
	if not choices.is_empty(): choices["不发动 · 保留结界卡"] = preload("res://core/M1Effects.gd").skip
	return choices

static func _targets(s: GameState, u: UnitInstance, item: Dictionary) -> Dictionary:
	var choices := {}
	for target: UnitInstance in _victims(s,u):
		choices["本回合+0/-2 · "+Units.label(u.owner_id,target)] = _shrink.bind(s,u,item,target)
	return choices

static func _return_arm(s: GameState, u: UnitInstance, item: Dictionary) -> bool:
	for i in u.attached_arms.size():
		var arm := u.attached_arms[i]
		if not is_same(arm,item.arm): continue
		u.attached_arms.remove_at(i)
		u.current_ap -= int(arm.get("ap",0))
		u.current_dp -= int(arm.get("dp",0))
		u.max_dp -= int(arm.get("dp",0))
		preload("res://core/PrintArms.gd").leave(s,u,arm.card,u,arm.get("owner_id",u.true_owner()),false,"hand")
		s.refresh_print_effects()
		if u.is_destroyed(): Units.leave(s,u,s.graveyard[u.owner_id],u,true)
		return true
	return false

static func _shrink(s: GameState, u: UnitInstance, item: Dictionary, target: UnitInstance) -> void:
	if s.used.has(_key(u)) or u not in Units.all_units(s.boards[u.owner_id]): return
	if target not in _victims(s,u): return
	s.used[_key(u)] = true
	if item.has("arm"):
		if not _return_arm(s,u,item): return
	elif not Magic.return_to_hand(s,item.owner_id,item.magic,u.owner_id,u.card_data): return
	if target in _victims(s,u): PrintDuel._m1_apply_temp_stats(s,target,0,-2)
