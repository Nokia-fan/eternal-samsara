extends RefCounted

## 琉璃两张瞬间。公开对象在入链前指定，放哪张手牌及其战位按 303.4 在结算中选择。
const Units := preload("res://core/M1Units.gd")
const Field := preload("res://core/M23Field.gd")
const Magic := preload("res://core/FieldMagic.gd")
const ATK := Enums.ZoneType.ATTACK_ZONE
const DEF := Enums.ZoneType.DEFENSE_ZONE
const SPIRIT := Enums.CardType.BATTLE_SPIRIT
const IDS := ["M1-115","M1-116"]

static func choices(s: GameState,p: int,c: CardData) -> Dictionary:
	if Units.key(c) == "M1-115":
		var out := {}
		for x in range(s.mana_count(p),-1,-1):
			if not s.can_pay_hand(p,c,x) or not _available(s,p,x): continue
			if _returns(s,p,c,x).is_empty(): continue
			out["X=%d · 放置费用不高于%d的琉璃战魂" % [x,x]] = EffectChain.preselect(_returns.bind(s,p,c,x))
		return out
	if not _available(s,p,-1): return {}
	return _moves(s,p,c,[])

static func _fits(s: GameState,p: int,card: CardData,x: int) -> bool:
	if "琉璃" not in card.subtypes or not s.boards[p].allows_unit(card): return false
	if x >= 0 and (card.card_type != SPIRIT or s.hand_total(p,card) > x): return false
	return s.can_enter_from(p,card,"hand")

static func _available(s: GameState,p: int,x: int) -> bool:
	var b := s.boards[p]
	if null not in b.attack_slots and null not in b.defense_slots: return false
	for card: CardData in s.hand[p]:
		if _fits(s,p,card,x): return true
	return false

## 115 写「场上的一张卡牌」，包括石、阵型、武装、乘员和结界。回手不受单独限制回卡组的效果影响。
static func _returnable(s: GameState,p: int,c: CardData,entry: Dictionary) -> bool:
	if not Field._target(s,p,c,entry,"field",-1,false): return false
	if entry.kind != "unit": return true
	return not s.blocks_effect_move(entry.unit.current_target(),p,c)

static func _returns(s: GameState,p: int,c: CardData,x: int) -> Dictionary:
	var out := {}
	if not PrintDuel.Spells.legal(s,p,c) or not s.can_pay_hand(p,c,x) or not _available(s,p,x): return out
	for entry: Dictionary in Field.entries(s,p,c,[p]):
		if not _returnable(s,p,c,entry): continue
		var action := _placements.bind(s,p,x,_bounce.bind(s,p,c,entry),0)
		out["X=%d · 放置后回手 · %s" % [x,entry.label]] = EffectChain.with_x(x,PrintDuel.M1Spells.Summon.cast_x.bind(s,p,c,x,action))
	return out

static func _bounce(s: GameState,p: int,c: CardData,entry: Dictionary) -> void:
	if not _returnable(s,p,c,entry): return
	match entry.kind:
		"unit": Units.leave(s,entry.unit.current_target(),s.hand[p],null,false,false,p)
		"arm": Field.remove_arm(s,entry.unit.current_target(),entry.arm,s.hand[p])
		"magic": Magic.return_to_hand(s,p,entry.item,p,c)
		"formation": Field.Formations.move_by_effect(s,p,p)
		"stone": s.move_stone_out(p,s.stone_index(p,entry.serial),"hand")

## 一项只访问已经选定的分支。曾选对象不能再次选择，同一新战位不能发给两个战魂。
## 可接续使用先前换区腾出的空格，直接移动不能穿过仍被占据的战位。
static func _empty(s: GameState,side: int,z: Enums.ZoneType,slot: int,steps: Array) -> bool:
	var available := s.boards[side].is_slot_empty(z,slot)
	for step: Dictionary in steps:
		if step.side != side: continue
		if step.from_zone == z and step.from_slot == slot: available = true
		if step.zone == z and step.slot == slot: available = false
	return available

static func _moves(s: GameState,p: int,c: CardData,steps: Array) -> Dictionary:
	if not PrintDuel.Spells.legal(s,p,c) or not _available(s,p,-1): return {}
	var out := {}
	var names := PackedStringArray()
	var selected: Array[UnitInstance] = []
	for step: Dictionary in steps:
		names.append(step.summary)
		selected.append(step.unit)
	if not steps.is_empty():
		out["确认移动%d张 · %s" % [steps.size(),"、".join(names)]] = PrintDuel.M1Spells.cast.bind(s,p,c,_resolve_moves.bind(s,p,c,steps))
	for side: int in [1-p,p]:
		for u: UnitInstance in s.boards[side].face_up_units():
			if u in selected or u.card_data.card_type != SPIRIT or not Units.targetable(s,p,c,u,true): continue
			var z := DEF if u.current_zone == ATK else ATK
			for slot in 3:
				if not _empty(s,side,z,slot,steps): continue
				var suffix := "%s区%d" % ["攻击" if z==ATK else "防守",slot+1]
				var summary := "%s%s%d→%s%d" % ["敌" if side!=p else "己","攻" if z==DEF else "防",u.slot_index+1,"防" if z==DEF else "攻",slot+1]
				var next := steps.duplicate()
				next.append({"side":side,"from_zone":u.current_zone,"from_slot":u.slot_index,"unit":u,"zone":z,"slot":slot,"summary":summary})
				out["移动%d · %s → %s" % [next.size(),Units.label(p,u),suffix]] = EffectChain.preselect(_moves.bind(s,p,c,next))
	return out

static func _resolve_moves(s: GameState,p: int,c: CardData,steps: Array) -> Dictionary:
	for step: Dictionary in steps:
		var u: UnitInstance = step.unit.current_target()
		if not u or u.owner_id != step.side or u.current_zone != step.from_zone: continue
		Units.move_target(s,p,c,u,step.zone,step.slot,Callable())
	return _placements(s,p,-1,Callable(),0)

## 833.1「任意张」首次至少一张。之后可收手，已放的实体不再出现在手牌候选中。
static func _placements(s: GameState,p: int,x: int,after: Callable,count: int) -> Dictionary:
	var out := {}
	var done := preload("res://core/M1Effects.gd").skip
	if x < 0 and count > 0: out["结束放置 · 已放置%d张" % count] = done
	for index in s.hand[p].size():
		var card: CardData = s.hand[p][index]
		if not _fits(s,p,card,x): continue
		for zone: Enums.ZoneType in [ATK,DEF]:
			for slot in 3:
				if not s.boards[p].is_slot_empty(zone,slot): continue
				var follow := _placements.bind(s,p,x,after,count+1) if x < 0 else after
				var title := "放置手牌%d · %s → %s区%d" % [index+1,card.card_name,"攻击" if zone==ATK else "防守",slot+1]
				out[title] = PrintDuel._place_by_effect.bind(s,p,card,s.hand[p],zone,slot,false,follow,-1,index)
	if x < 0 and count > 0 and out.size()==1: return {}
	return out
