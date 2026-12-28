extends RefCounted
## 区分双方、同名副本、搭载、武装和魔法。选择和结算必须指同一个对象。
const R := preload("res://core/EarlyRules.gd")
const Magic := preload("res://core/FieldMagic.gd")

static func return_cards(s: GameState,p: int,c: CardData,sides: Array,legion: CardData = null) -> Dictionary:
	var out := {}
	for owner: int in sides:
		for u: UnitInstance in R.field_units(s,p,c,[owner],true):
			out["回手 · "+R.label(p,u)] = _bounce.bind(s,p,c,owner,u,{},legion)
		for item: Dictionary in Magic.entries(s,owner,true,c,owner != p):
			if owner != p and item.card.is_sanctuary: continue
			if not Magic.can_move(s,owner,item,p): continue
			out["回手 · "+Magic.target_label(p,owner,item,"己方")] = _bounce.bind(s,p,c,owner,null,item,legion)
	return out

static func _bounce(s: GameState,p: int,c: CardData,owner: int,u: UnitInstance,item: Dictionary,legion: CardData) -> void:
	if legion and not s.move_card_to_removed(p,legion,"graveyard"): return
	if u:
		R.move(s,p,c,u,s.hand[owner])
	else:
		Magic.return_to_hand(s,owner,item,p,c)

static func units_and_arms(s: GameState,p: int,c: CardData,break_card: bool) -> Dictionary:
	var out := {}
	var verb := "破坏" if break_card else "回手"
	var sides := [1-p,p] if break_card else [1-p]
	for owner: int in sides:
		for u: UnitInstance in R.Members.all_units(s.boards[owner],true):
			if u.field_total_cost() <= 3 and R.target(s,p,c,u,not break_card):
				out[verb+" · "+R.label(p,u)] = _one_unit.bind(s,p,c,u,break_card)
			for i in u.attached_arms.size():
				var arm := u.attached_arms[i]
				# “对方场上”看所在组群，由谁持有只决定回到哪一方手牌。
				if arm.card.total_cost > 3: continue
				var label := "%s武装 · %s · 第%d件 · %s" % [verb,R.label(p,u),i+1,arm.card.card_name]
				out[label] = _one_arm.bind(s,p,u,arm,break_card)
	return out

static func _one_unit(s: GameState,p: int,c: CardData,old: UnitInstance,destroyed: bool) -> void:
	var u := old.current_target()
	if not R.target(s,p,c,u,not destroyed) or u.field_total_cost() > 3: return
	if not destroyed and u.owner_id == p: return
	var target := s.graveyard[u.owner_id] if destroyed else s.hand[u.owner_id]
	R.Members.leave(s,u,target,null,destroyed,false,p)

static func separate(u: UnitInstance,arm: Dictionary) -> bool:
	for i in u.attached_arms.size():
		if not is_same(u.attached_arms[i],arm): continue
		u.attached_arms.remove_at(i)
		u.current_ap -= int(arm.get("ap",0))
		u.current_dp -= int(arm.get("dp",0))
		u.max_dp -= int(arm.get("dp",0))
		return true
	return false

static func _one_arm(s: GameState,p: int,host: UnitInstance,arm: Dictionary,destroyed: bool) -> void:
	host = host.current_target()
	if (not destroyed and host.owner_id == p) or not R.active(s,host) or not separate(host,arm): return
	var owner: int = arm.get("owner_id",host.owner_id)
	if destroyed:
		s.graveyard[owner].append(arm.card)
		s.record_grave(owner,arm.card,"arm",true)
	elif arm.card.is_extra_deck:
		s.removed[owner].append(arm.card)
		s.queue_banish_trigger(owner,arm.card,"arm")
	else: s.hand[owner].append(arm.card)
	s.refresh_print_effects()
	if host.is_destroyed(): R.Members.leave(s,host,s.graveyard[host.owner_id],null,true)

static func magnet(s: GameState,host: UnitInstance) -> Dictionary:
	var p := host.owner_id
	var out := {}
	if host.attached_arms.size() >= 2: return out
	for side: int in [p,1-p]:
		for u: UnitInstance in s.boards[side].face_up_units(true):
			if u == host: continue
			if u.card_data.has_soul_arm and R.target(s,p,host.card_data,u,true):
				out["灵魂武装 · "+R.label(p,u)] = _attract.bind(s,host,u,{})
			for i in u.attached_arms.size():
				var arm := u.attached_arms[i]
				if arm.card.has_soul_arm:
					out["转移武装 · %s · 第%d件 · %s" % [R.label(p,u),i+1,arm.card.card_name]] = _attract.bind(s,host,u,arm)
	return R.optional(out,"不结界")

static func _attract(s: GameState,host: UnitInstance,u: UnitInstance,arm: Dictionary) -> void:
	if not R.active(s,host) or not R.active(s,u) or host.attached_arms.size() >= 2: return
	var owner: int = arm.get("owner_id",u.true_owner())
	var card: CardData = arm.get("card",u.card_data)
	if arm.is_empty():
		if not R.target(s,host.owner_id,host.card_data,u,true): return
		s.boards[u.owner_id].remove_unit(u.current_zone,u.slot_index)
		s.clear_attached_enchantments(u)
	else:
		if not separate(u,arm): return
		if u.is_destroyed(): s.leave_field(u,s.graveyard[u.owner_id])
	PrintDuel.attach_arm(host,card,owner,u if arm.is_empty() else null)
	if not arm.is_empty():
		# 827.2、828.2。同一武装在场上换宿主，保留其入场回合和独立指示物。
		var moved: Dictionary = host.attached_arms.back()
		moved.entered_turn = arm.get("entered_turn",u.entered_turn)
		moved.marks = arm.get("marks",[])
	s.refresh_print_effects()

static func movement(s: GameState,p: int,c: CardData,selected: Array = []) -> Dictionary:
	var out := {}
	for u: UnitInstance in R.field_units(s,p,c,[p] if c.id == "G1-20" else [p,1-p],true):
		if u in selected: continue
		var dest := R.ATK if u.current_zone == R.DEF else R.DEF
		for i in 3:
			if s.boards[u.owner_id].is_slot_empty(dest,i):
				out["移动%s → %s" % [R.label(p,u),R.place_label(dest,i)]] = _move.bind(s,p,c,u,dest,i,selected)
	if not selected.is_empty() and not out.is_empty(): out["结束移动"] = R.skip
	return out

static func _move(s: GameState,p: int,c: CardData,u: UnitInstance,z: Enums.ZoneType,i: int,selected: Array) -> Dictionary:
	if not R.target(s,p,c,u,true) or u in selected or not s.move_unit(u,z,i): return {}
	if c.id == "G1-36": return movement(s,p,c,selected+[u])
	return {}

static func destroy_magic(s: GameState,p: int,c: CardData) -> Dictionary:
	var out := {}
	for owner: int in [1-p,p]:
		for item: Dictionary in Magic.entries(s,owner,true,c,owner != p):
			if owner != p and item.card.is_sanctuary: continue
			out["破坏"+Magic.target_label(p,owner,item,"己方")] = Magic.destroy_target.bind(s,owner,item,p,c)
	return R.optional(out,"保留魔法")
