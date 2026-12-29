extends RefCounted

## 207.2、803、830、903。单独站场的武装和结界后的武装都属于当前组群。
static func dedicated(host: UnitInstance,arm: CardData) -> bool:
	var name := arm.dedicated_target_name
	if name.is_empty(): return false
	if name in host.card_data.card_name: return true
	if host.effects_suppressed_this_turn: return false
	return ("规则 此卡视为名称叙述含有『%s』" % name) in host.card_data.effect_text

static func can_equip(s: GameState,p: int,host: UnitInstance,arm: CardData) -> bool:
	if host not in s.boards[p].face_up_units() or host.card_data.card_type != Enums.CardType.BATTLE_SPIRIT: return false
	if host.attached_arms.size() >= 2 or not arm.has_soul_arm or not host.allows_enchant(p,arm): return false
	if not s.boards[p].allows_unit(arm): return false
	if arm.is_unique_on_field:
		for u: UnitInstance in s.boards[p].face_up_units():
			for info: Dictionary in u.attached_arms:
				if info.card.card_name == arm.card_name: return false
	return true

static func axe(u: UnitInstance) -> CardData:
	if u.card_data.id == "QX-47": return u.card_data
	for entry: Dictionary in u.attached_arms:
		if entry.card.id == "QX-47": return entry.card
	return null

static func battle_destroyed(s: GameState, u: UnitInstance) -> void:
	var c := axe(u)
	if not c: return
	# 破坏时登记，即使攻击者与防守者一同离场，也在本回合结束时选择。
	var key := "axe_end:%d" % u.owner_id
	if not s.used.has(key): s.used[key] = []
	s.used[key].append(c)

static func end_turn(s: GameState, p: int) -> void:
	for c: CardData in s.used.get("axe_end:%d" % p,[]):
		var event := {"kind":"axe_end","owner_id":p,"card":c}
		if not choices(s,event).is_empty(): s.pending_leave_triggers.append(event)

static func leave(s: GameState, host: UnitInstance, arm: CardData, source: UnitInstance, owner: int = -1, destroyed: bool = false, zone: String = "grave", top: bool = false) -> void:
	# 600.3。夺取或转移装备不会更换武装卡的拥有者。
	var p := owner if owner >= 0 else host.true_owner()
	# 802.4、802.8、830.3。武装是结界卡。基底移动时跟随，进法力区时失去合格基底。
	if not destroyed:
		if arm.is_extra_deck and zone in ["hand","deck"]: zone = "removed"
		match zone:
			"hand":
				s.hand[p].append(arm)
				return
			"deck":
				if top: s.deck[p].push_front(arm)
				else: s.deck[p].append(arm)
				return
			"removed":
				s.removed[p].append(arm)
				s.queue_banish_trigger(p,arm,"arm")
				return
			"stone": destroyed = true
	var controller := source.owner_id if source else s.current_effect_controller
	if s.print_mode and arm.id == "QX-47" and controller != p and not host.effects_suppressed_this_turn \
			and dedicated(host,arm):
		# 只有成立专用并因我方效果以外离场的这一张可回手。
		arm = arm.duplicate() as CardData
		s.pending_leave_triggers.append({"kind":"axe_hand","owner_id":p,"card":arm})
	s.graveyard[p].append(arm)
	s.record_grave(p,arm,"arm",destroyed,source)

static func choices(s: GameState, event: Dictionary) -> Dictionary:
	var out := {}
	var p: int = event.owner_id
	if event.kind == "axe_hand":
		if event.card in s.graveyard[p]:
			out["狂暴之斧 · 移回手牌"] = _return.bind(s,p,event.card,true)
	else:
		for owner: int in [p,1-p]:
			for i in s.graveyard[owner].size():
				var c: CardData = s.graveyard[owner][i]
				if not c.has_soul_arm: continue
				var label := "%s墓地%d · %s 移回其卡组顶" % ["我方" if owner == p else "对方",i+1,c.card_name]
				out[label] = _return.bind(s,owner,c,false)
	if not out.is_empty(): out["不发动 · 狂暴之斧"] = func() -> void: pass
	return out

static func _return(s: GameState, owner: int, c: CardData, to_hand: bool) -> void:
	if c not in s.graveyard[owner]: return
	s.graveyard[owner].erase(c)
	if to_hand: s.hand[owner].append(c)
	else: s.deck[owner].push_front(c)

const RevisedRules := preload("res://core/EarlyRules.gd")
const RevisedActions := preload("res://core/M23Actions.gd")
const REVISED_ARMS := ["AS-22","AS-33"]

static func revised_activations(s: GameState,host: UnitInstance) -> Dictionary:
	var options := {}
	for u: UnitInstance in RevisedRules.Members.instances(host):
		if u.card_data.id in REVISED_ARMS: options.merge(_arm_abilities(s,u,u.card_data,{}))
		for item: Dictionary in u.attached_arms:
			if item.card.id in REVISED_ARMS: options.merge(_arm_abilities(s,u,item.card,item))
	return options

static func _arm_abilities(s: GameState,u: UnitInstance,c: CardData,item: Dictionary) -> Dictionary:
	var active := _arm_present.bind(s,u,c,item)
	if not active.call(): return {}
	var p := u.owner_id
	var source_id: int = u.get_instance_id() if item.is_empty() else item.identity.get_instance_id()
	var key := "%s:%d" % [c.id,source_id]
	var label := c.card_name+" · "+RevisedRules.label(p,u)
	var first := {}
	var second := {}
	if c.id == "AS-33":
		first[label+" · 治疗我方玩家 2 点"] = RevisedActions.heal.bind(s,p,2)
		for ally: UnitInstance in RevisedRules.field_units(s,p,c,[p]):
			first[label+" · 治疗 "+RevisedRules.label(p,ally)+" 2 点"] = _heal_ally.bind(s,p,c,ally)
	else:
		for enemy: UnitInstance in RevisedRules.field_units(s,p,c,[1-p]):
			var where := RevisedRules.label(p,enemy)
			first[label+" · 2 点火焰伤害 · "+where] = _shoot.bind(s,p,c,enemy,2)
			second[label+" · 破坏射日弓后造成 3 点火焰伤害 · "+where] = _break_bow.bind(s,u,c,item,enemy)
		if not s.player_immune_to(1-p,p):
			second[label+" · 破坏射日弓后对方玩家受 3 点火焰伤害"] = _break_bow.bind(s,u,c,item,1-p)
	var act := RevisedRules.Members.Act
	var options := act.wrap(s,p,key+":first",first,1,active,Callable(),u)
	if not item.is_empty() and dedicated(u,c):
		options.merge(act.wrap(s,p,key+":dedicated",second,1,active,Callable(),u))
	return options

static func _arm_present(s: GameState,old: UnitInstance,c: CardData,item: Dictionary) -> bool:
	var host := old.current_target()
	if not RevisedRules.Members.active(s,host) or preload("res://core/FantasyDamage.gd").non_keyword_suppressed(s,host): return false
	if item.is_empty(): return host.card_data == c
	return host.attached_arms.any(func(candidate: Dictionary) -> bool: return is_same(item,candidate))

static func _heal_ally(s: GameState,p: int,c: CardData,old: UnitInstance) -> void:
	var target := old.current_target()
	if target.owner_id == p and RevisedRules.target(s,p,c,target): RevisedActions.heal_unit(target,2)

static func _shot_target(s: GameState,p: int,c: CardData,target: Variant) -> bool:
	if target is UnitInstance:
		return target.owner_id == 1-p and RevisedRules.target(s,p,c,target)
	return target == 1-p and not s.player_immune_to(target,p)

static func _shoot(s: GameState,p: int,c: CardData,target: Variant,amount: int) -> void:
	if target is UnitInstance: target = target.current_target()
	if not _shot_target(s,p,c,target): return
	var source := UnitInstance.new(c,p)
	RevisedActions.hit(s,target,amount,source)

static func _break_bow(s: GameState,old: UnitInstance,c: CardData,item: Dictionary,target: Variant) -> void:
	var host := old.current_target()
	var p := host.owner_id
	if target is UnitInstance: target = target.current_target()
	if not _shot_target(s,p,c,target) or not _arm_present(s,host,c,item) or not dedicated(host,c): return
	if not preload("res://core/EarlyTargets.gd").separate(host,item): return
	leave(s,host,c,null,item.get("owner_id",host.true_owner()),true)
	if host.is_destroyed(): RevisedRules.Members.leave(s,host,s.graveyard[p],null,false,false,p)
	_shoot(s,p,c,target,3)
