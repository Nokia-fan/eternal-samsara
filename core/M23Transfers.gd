extends RefCounted
## 303.2、404.2–3、601.4–7、821。原特征可识别法力区中的卡牌。
## 声明时允许使用本效果前段将腾出的格位，响应后仍按实际空位和区域限制检查。
const A := preload("res://core/M23Actions.gd")
const S := preload("res://core/M23Spells.gd")
const Field := preload("res://core/M23Field.gd")
const Stones := preload("res://core/PrintStoneEntry.gd")
const IDS := ["M2-85","M2-89","M3-87","M3-92","M3-93"]

static func choices(s: GameState,p: int,c: CardData) -> Dictionary:
	var options := {}
	var id := A.Rules.sid(c)
	if id == "M3-87" and (s.deck[p].is_empty() or Stones.deck_immune_to_magic_and_stones(s,p)): return {}
	if id == "M2-89": return _pebbles(s,p,c)
	for e: Dictionary in Field.entries(s,p,c,[p]):
		if not _eligible(s,p,c,e): continue
		match id:
			"M2-85":
				if _red(s,p,c,e).is_empty(): continue
				options["移出 · "+e.label] = EffectChain.preselect(_red.bind(s,p,c,e))
			"M3-87","M3-92","M3-93":
				var name: String = " · "+e.card.card_name if e.kind == "stone" else ""
				var send := _return.bind(s,p,c,e)
				options["移回手牌 · "+e.label+name] = S._cast.bind(s,p,c,send)
	return options

static func _eligible(s: GameState,p: int,c: CardData,e: Dictionary) -> bool:
	if not Field._target(s,p,c,e,"field",-1,true,false): return false
	var id := A.Rules.sid(c)
	if id == "M2-85": return true
	var card: CardData = e.card
	if e.kind == "stone":
		if id == "M3-93": return false
		card = s.stones[p][s.stone_index(p,e.serial)]
	elif e.kind == "unit":
		var u: UnitInstance = e.unit.current_target()
		card = u.printed_traits_card if id == "M3-92" and u.printed_traits_card else u.card_data
	elif e.kind == "magic": card = e.item.card
	match id:
		"M3-87": return e.kind == "stone" and "虫人" in card.subtypes
		"M3-92": return "琥珀" in card.subtypes or "翡翠" in card.subtypes
		"M3-93": return "木灵" in card.subtypes or "精灵" in card.subtypes
	return false

static func _return(s: GameState,p: int,c: CardData,e: Dictionary) -> void:
	if not _eligible(s,p,c,e): return
	var moved := _depart(s,p,c,e,false)
	match A.Rules.sid(c):
		"M3-87":
			if moved and not s.deck[p].is_empty() and not Stones.deck_immune_to_magic_and_stones(s,p):
				s.add_stone(p,s.deck[p].pop_front(),false,false,"deck")
		"M3-92": A.draw(s,p)

## 600.3、802.4、828.2、924.3。实际去向决定「然后」是否满足。
static func _depart(s: GameState,p: int,c: CardData,e: Dictionary,banish: bool) -> bool:
	var piles := s.removed if banish else s.hand
	match e.kind:
		"unit":
			var u: UnitInstance = e.unit.current_target()
			var destination := piles[u.true_owner()]
			var card := u.printed_traits_card if u.printed_traits_card else u.card_data
			var n := destination.count(card)
			return A.Members.leave(s,u,piles[p],null,false,false,p) and destination.count(card) > n
		"arm":
			var recipient: int = e.arm.get("owner_id",p)
			var exile: bool = banish or e.card.is_extra_deck
			if not Field.remove_arm(s,e.unit.current_target(),e.arm,s.removed[p] if exile else s.hand[p]): return false
			if exile: s.queue_banish_trigger(recipient,e.card,"field")
			return banish == exile
		"magic":
			if banish: return A.Magic.banish(s,p,e.item)
			return A.Magic.return_to_hand(s,p,e.item,p,c) and not e.item.card.is_extra_deck
		"formation": return Field.Formations.move_by_effect(s,p,p) and banish
		"stone":
			var index := s.stone_index(p,e.serial)
			if index < 0: return false
			var destination := piles[s.stone_owner(p,index)]
			var n := destination.size()
			return s.move_stone_out(p,index,"removed" if banish else "hand") != null and destination.size() > n
	return false

## 303.2.b。不得先移出场上的嫣红，再把刚离场的同一张牌当作事先指定的移出区目标。
static func _red(s: GameState,p: int,c: CardData,e: Dictionary) -> Dictionary:
	var options := {}
	var b := s.boards[p]
	var leaving: UnitInstance = e.get("unit") if e.kind == "unit" else null
	var frees := leaving and leaving in b.face_up_units()
	for i in s.removed[p].size():
		var target: CardData = s.removed[p][i]
		if not A.spirit(target,"嫣红") or b.forbids_unit(target) or target.defense_power <= 0: continue
		if not b.allows_unit(target):
			# 601.6。消除唯一限制也可以由前半句完成，包括载具附带的同名乘员。
			if not target.is_unique_on_field or not leaving: continue
			var frees_name := leaving.card_data.card_name == target.card_name
			for rider: CardData in leaving.mounted_spirits:
				if rider.card_name == target.card_name: frees_name = true
			if not frees_name: continue
		for zone: Enums.ZoneType in [Enums.ZoneType.DEFENSE_ZONE,A.ATK]:
			for slot in 3:
				if not b.is_slot_empty(zone,slot) and not (frees and leaving.current_zone == zone and leaving.slot_index == slot): continue
				var label := PrintDuel.placement_label(target,zone,slot)+" · 移出区%d"%(i+1)
				options[label] = _kiss.bind(s,p,c,e,target,i,zone,slot)
	return S.cast_options(s,p,c,options)

static func _kiss(s: GameState,p: int,c: CardData,e: Dictionary,target: CardData,index: int,
		zone: Enums.ZoneType,slot: int) -> Dictionary:
	if not _eligible(s,p,c,e): return {}
	var i := A.Members.index_of(s.removed[p],target,index)
	if not _depart(s,p,c,e,true) or i < 0: return {}
	return PrintDuel._place_by_effect(s,p,target,s.removed[p],zone,slot,false,Callable(),-1,i)

static func _pebbles(s: GameState,p: int,c: CardData) -> Dictionary:
	var options := {}
	var targets := {}
	for target: CardData in s.graveyard[p]:
		if not A.spirit(target,"甲系") or target.total_cost > 3: continue
		targets.merge(PrintDuel.placement_options(s,p,target,s.graveyard[p]))
	if targets.is_empty(): return {}
	for i in s.stones[p].size():
		var serial := s.stone_id(p,i)
		if not s.can_target_stone(p,serial,p): continue
		var destroy := _break.bind(s,p,serial)
		options["破坏法力石%d · %s"%[i+1,s.stones[p][i].card_name]] = destroy
	return S.Removal._two(s,p,c,options,targets)

static func _break(s: GameState,p: int,serial: int) -> bool:
	return s.can_target_stone(p,serial,p) and preload("res://core/PrintStones.gd")._destroy(s,p,serial)
