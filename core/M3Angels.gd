extends RefCounted

## 真理太阳与极光之扉。303.3 全体对象在结算时取，305.6 已登记的回合末效果不依靠原卡留场。
const A := preload("res://core/M23Actions.gd")
const R := preload("res://core/M23Effects.gd")
const Field := preload("res://core/M23Field.gd")
const Start := preload("res://core/TurnStartEffects.gd")
const Events := preload("res://core/FantasyEvents.gd")

static func collect(s: GameState,p: int,events: Array[Dictionary]) -> void:
	for u: UnitInstance in A.Members.all_units(s.boards[p]):
		if R.sid(u.card_data) != "M3-115" or Events.triggers_blocked(s,u): continue
		events.append({"card":u.card_data,"owner_id":p,"sun":u,"origin":A.place_label(p,u,s)})

static func sunlight(s: GameState,event: Dictionary) -> void:
	if not Start._current(s,event): return
	var p: int = event.owner_id
	var source: UnitInstance = event.sun
	var recipients := []
	if not s.player_immune_to(1-p,p): recipients.append(1-p)
	for target: UnitInstance in A.Members.all_units(s.boards[1-p]):
		if A.affects(s,p,event.card,target,-1,true): recipients.append(target)
	# 同一批伤害共用一次触发标记，先结算全体，再处理击破与造成伤害后的失效。
	var spent := {}
	var killed: Array[UnitInstance] = []
	for target: Variant in recipients:
		var hit := DamageResolver.hit(s,target,7,source,false,true,false,spent,true,true)
		if DamageResolver.apply_hit(s,target,hit,source) and target is UnitInstance:
			killed.append(target)
	for target: UnitInstance in killed:
		A.Members.leave(s,target,s.graveyard[target.owner_id],source,true)
	s.complete_start_effect(event)

static func lose(s: GameState,source: UnitInstance) -> void:
	var u := source.current_target()
	if A.face_up(s,u): u.suppress_effects_this_turn()

static func gate(s: GameState,p: int,c: CardData) -> void:
	# 802.4。基础卡离场时已带走的乘员、结界与武装不用重复结算。
	var entries := Field.entries(s,p,c,[p])
	var valid: Array[Dictionary] = []
	for entry: Dictionary in entries:
		if Field._target(s,p,c,entry,"field",-1,false): valid.append(entry)
	if valid.is_empty(): return
	var complete := true
	for entry: Dictionary in valid:
		match entry.kind:
			"unit":
				var u: UnitInstance = entry.unit
				if not A.face_up(s,u): continue
				if not A.movable(s,p,c,u) or not A.Members.leave(s,u,s.removed[p],null,false,false,p):
					complete = false
			"magic":
				if Field.Magic.present(s,p,entry.item,c,false):
					if not Field.Magic.banish(s,p,entry.item): complete = false
			"arm":
				var host: UnitInstance = entry.unit
				if A.face_up(s,host) and Field.remove_arm(s,host,entry.arm,s.removed[p]):
					s.queue_banish_trigger(entry.arm.get("owner_id",p),entry.card,"arm")
			"formation":
				if not Field.Formations.move_by_effect(s,p,p): complete = false
			"stone":
				var i := s.stone_index(p,entry.serial)
				if i >= 0 and not s.move_stone_out(p,i,"removed"): complete = false
	if complete and not s.is_game_over:
		var key := "m3_gate_%d"%p
		var waits: Array = s.used.get(key,[])
		waits.append(c)
		s.used[key] = waits

static func at_end(s: GameState,p: int) -> void:
	var key := "m3_gate_%d"%p
	var waits: Array = s.used.get(key,[])
	s.used.erase(key)
	for card: CardData in waits:
		s.queue_card_event(p,card,_return)

static func _return(s: GameState,event: Dictionary) -> Dictionary:
	return _next(s,event.owner_id,false)

static func _next(s: GameState,p: int,optional: bool) -> Dictionary:
	var choices := A.place_from(s,p,[s.removed[p]],A.spirit.bind("虚华"),_next.bind(s,p,true))
	if optional and not choices.is_empty():
		choices["结束放置"] = func() -> void: pass
	return A.once(choices)
