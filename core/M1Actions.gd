extends RefCounted

## 209.3、303.2、303.4。入链时先指定公开的对象，展示哪张手牌在结算时再选。
const Units := preload("res://core/M1Units.gd")
const SPIRIT := Enums.CardType.BATTLE_SPIRIT
const MAGIC := [Enums.CardType.SPELL,Enums.CardType.CONTINUOUS_SPELL]

static func is_wuxia(c: CardData) -> bool:
	return c and c.card_type == SPIRIT and "武侠" in c.subtypes

static func can_show(s: GameState, p: int) -> bool:
	for c: CardData in s.hand[p]:
		if is_wuxia(c): return true
	return false

## 被展示的武侠共用目标条件，按实例而非名称列出同名战魂。
static func reveal(s: GameState, p: int, c: CardData) -> Dictionary:
	var names := {"M1-02":"授予突袭","M1-18":"保护移动","M1-49":"授予防守","M1-63":"防守区也能攻击"}
	var id := Units.key(c)
	var choices := {}
	if id not in names: return choices
	var i := 0
	for target: UnitInstance in Units.all_units(s.boards[p],id == "M1-02"):
		if not is_wuxia(target.card_data) or not Units.targetable(s,p,c,target): continue
		i += 1
		var label := "展示%s · %s · %s · %d" % [c.id,names[id],Units.label(p,target),i]
		choices[label] = _grant.bind(s,p,c,target)
	return choices

static func _grant(s: GameState, p: int, c: CardData, target: UnitInstance) -> void:
	target = target.current_target()
	if target not in Units.all_units(s.boards[p]) or not is_wuxia(target.card_data) or not Units.targetable(s,p,c,target): return
	match Units.key(c):
		"M1-02": target.temporary_piercing = true
		"M1-18": target.cannot_be_moved_by_card_effect_this_turn = true
		"M1-49": target.temporary_defense = true
		"M1-63": target.temporary_attack_from_defense = true

static func show(s: GameState, p: int, then: Callable) -> Dictionary:
	var choices := {}
	for c: CardData in s.hand[p]:
		if is_wuxia(c):
			choices["展示 · %s · %s" % [c.card_name,c.id]] = _shown.bind(s,p,c,then)
	return choices

static func _shown(s: GameState, p: int, c: CardData, then: Callable) -> Dictionary:
	if c not in s.hand[p] or not is_wuxia(c): return {}
	s.card_revealed.emit(p,c)
	then.call()
	return PrintDuel._shown_card_rules(s,p,c)

static func lion(s: GameState, u: UnitInstance) -> Dictionary:
	var p := u.owner_id
	if not can_show(s,p): return {}
	var choices := {}
	var enemies := Units.all_units(s.boards[1-p])
	enemies.sort_custom(func(a: UnitInstance,b: UnitInstance) -> bool: return a.current_ap > b.current_ap)
	var n := 0
	for target: UnitInstance in enemies:
		if target.card_data.card_type != SPIRIT or not Units.targetable(s,p,u.card_data,target): continue
		n += 1
		var label := "展示武侠 · 参考%s · 当前攻击力%d · %d" % [Units.label(p,target),maxi(0,target.current_ap),n]
		choices[label] = show.bind(s,p,_boost.bind(s,u,target))
	return choices

static func _boost(s: GameState, u: UnitInstance, target: UnitInstance) -> void:
	var p := u.owner_id
	var current := u.current_target()
	var model := target.current_target()
	if current not in Units.all_units(s.boards[p]) or not current.can_receive_stat_modifiers(): return
	if model not in Units.all_units(s.boards[1-p]) or model.card_data.card_type != SPIRIT: return
	if not Units.targetable(s,p,u.card_data,model): return
	var amount := maxi(0,model.current_ap)
	current.current_ap += amount
	current.temporary_ap_bonus += amount

static func turtle(s: GameState, u: UnitInstance) -> Dictionary:
	var p := u.owner_id
	if not can_show(s,p): return {}
	var choices := {}
	for q: int in [1-p,p]:
		if not DamageResolver.player_target(s,q,u): continue
		var label := "展示武侠 · %s受到 3 点冰霜伤害" % ("自己" if q == p else "对手")
		choices[label] = show.bind(s,p,DamageResolver.from_unit_to_player.bind(s,q,3,u))
	return Units.activation(s,u,"turtle",choices)

static func mouse(s: GameState, u: UnitInstance) -> Dictionary:
	var p := u.owner_id
	if p != s.active_player_id or not can_show(s,p): return {}
	var choices := {"展示武侠 · 此卡本回合最多攻击三次":show.bind(s,p,_extra_attacks.bind(s,u))}
	return Units.activation(s,u,"mouse",choices)

static func _extra_attacks(s: GameState, u: UnitInstance) -> void:
	var current := u.current_target()
	if current not in Units.all_units(s.boards[current.owner_id]): return
	current.temporary_max_attacks_per_turn = 3
	current.has_attacked_this_turn = current.attacks_performed_this_turn >= 3

## 斗龙可指定双方墓地，游龙仅限己墓，且仅限我方回合。
static func dragon(s: GameState, u: UnitInstance) -> Dictionary:
	var p := u.owner_id
	var bounce := Units.key(u.card_data) == "M1-15"
	if bounce and p != s.active_player_id: return {}
	var choices := {}
	for q: int in [p,1-p]:
		if (bounce and q != p) or not s.can_exile_grave(q,p): continue
		for i in s.graveyard[q].size():
			var c: CardData = s.graveyard[q][i]
			if c.card_type not in MAGIC: continue
			var text := "移出%s墓地魔法%d · %s" % ["己方" if q == p else "对方",i+1,c.card_name]
			var select := _dragon_targets.bind(s,u,q,c,i,text,bounce)
			if not _dragon_targets(s,u,q,c,i,text,bounce).is_empty():
				choices[text+" · 选择战魂"] = EffectChain.preselect(select)
	return Units.activation(s,u,"dragon",choices)

static func _dragon_targets(s: GameState, u: UnitInstance, q: int, c: CardData, index: int, text: String, bounce: bool) -> Dictionary:
	var choices := {}
	var p := u.owner_id
	if c not in s.graveyard[q] or not s.can_exile_grave(q,p) or not s.can_move_grave(q,c,"removed",p): return {}
	var n := 0
	for side: int in [1-p,p]:
		for target: UnitInstance in Units.all_units(s.boards[side]):
			if target.card_data.card_type != SPIRIT or not Units.targetable(s,p,u.card_data,target,bounce): continue
			n += 1
			var label := "%s → %s · %s · %d" % [text,Units.label(p,target),"移回手牌" if bounce else "3点火焰伤害",n]
			choices[label] = _dragon.bind(s,u,q,c,index,target,bounce)
	return choices

static func _dragon(s: GameState, u: UnitInstance, q: int, c: CardData, index: int, target: UnitInstance, bounce: bool) -> Dictionary:
	# 826.1。未能移出指定的魔法时，不进行后段。后段目标丢失不撤回前段。
	var p := u.owner_id
	index = Units.index_of(s.graveyard[q],c,index)
	if index < 0 or not s.can_exile_grave(q,p) or not s.can_move_grave(q,c,"removed",p) or not s.move_card_to_removed(q,c,"graveyard",index): return {}
	var victim := target.current_target()
	if victim not in Units.all_units(s.boards[victim.owner_id]) or victim.card_data.card_type != SPIRIT: return {}
	if not Units.targetable(s,p,u.card_data,victim,bounce): return {}
	if not bounce: return PrintDuel._hit(s,victim,3,true,u)
	Units.leave(s,victim,s.hand[victim.owner_id])
	return {}

static func flagship(s: GameState, u: UnitInstance) -> Dictionary:
	var p := u.owner_id
	if s.active_player_id != p: return {}
	var choices := {}
	for i in s.graveyard[p].size():
		var c: CardData = s.graveyard[p][i]
		if c.card_type == Enums.CardType.VEHICLE and c.defense_power <= 3 and s.can_move_grave(p,c):
			choices["回收载具 · %s · 墓地%d" % [c.card_name,i+1]] = Units.grave_to_hand.bind(s,p,c,i)
	return Units.activation(s,u,"flagship",choices)
