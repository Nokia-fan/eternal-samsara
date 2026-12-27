extends RefCounted

## 305.3–4、405.2、802。场上的魔法既有魔法区里的卡，也有战魂下方的结界。
## 同一编号的副本共用 CardData，用入场序号或附着记录区分实际目标。
static func is_spell(c: CardData) -> bool:
	return c and c.card_type in [Enums.CardType.CONTINUOUS_SPELL,Enums.CardType.SPELL]

static func entries(s: GameState, p: int, targetable: bool = true) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var board := s.boards[p]
	for i in board.magic_slots.size():
		var c: CardData = board.magic_effect_target(i) if targetable else board.magic_slots[i]
		if is_spell(c):
			out.append({"zone":"magic","index":i,"card":c,"generation":board.magic_generation[i],
				"label":"魔法区%d · %s" % [i+1,c.card_name]})
	for side: int in [p,1-p]:
		for host: UnitInstance in s.boards[side].face_up_units(true):
			for i in host.attached_enchantments.size():
				var entry := host.attached_enchantments[i]
				if entry.owner_id != p or not is_spell(entry.card): continue
				var label := "%s%s%d · 结界%d · %s" % ["我方" if side == p else "对方",
					"攻" if host.current_zone == Enums.ZoneType.ATTACK_ZONE else "防",host.slot_index+1,i+1,entry.card.card_name]
				out.append({"zone":"enchant","attachment":entry,"host":host,"card":entry.card,"label":label})
	return out

static func has_named(s: GameState, p: int, name: String) -> bool:
	for entry: Dictionary in entries(s,p,false):
		if entry.card.card_name == name: return true
	return false

static func present(s: GameState, p: int, item: Dictionary) -> bool:
	if item.zone == "magic":
		var b := s.boards[p]
		return b.magic_effect_target(item.index) == item.card and b.magic_generation[item.index] == item.generation
	var host: UnitInstance = item.host.current_target()
	if host not in s.boards[p].face_up_units() and host not in s.boards[1-p].face_up_units(): return false
	for entry: Dictionary in host.attached_enchantments:
		if is_same(entry,item.attachment) and entry.owner_id == p and entry.card == item.card: return true
	return false

static func destroy(s: GameState, p: int, item: Dictionary, by_activation: bool = false) -> bool:
	if not _detach(s,p,item): return false
	s.send_magic_to_grave(p,item.card,by_activation)
	if s.print_mode and item.card.art_source == "archive" and CardEffectRuntime.has_trigger(item.card,"ON_LEAVE"):
		s.pending_leave_triggers.append({"kind":"magic_leave","owner_id":p,"card":item.card})
	return true

static func banish(s: GameState, p: int, item: Dictionary) -> bool:
	if not _detach(s,p,item): return false
	s.removed[p].append(item.card)
	s.queue_banish_trigger(p,item.card,"field")
	return true

static func _detach(s: GameState, p: int, item: Dictionary) -> bool:
	if not present(s,p,item): return false
	if item.zone == "magic":
		s.boards[p].remove_magic(item.index)
	else:
		var host: UnitInstance = item.host.current_target()
		for i in host.attached_enchantments.size():
			if is_same(host.attached_enchantments[i],item.attachment):
				host.attached_enchantments.remove_at(i)
				var bonus: Vector2i = item.attachment.get("applied_bonus",Vector2i.ZERO)
				host.current_ap -= bonus.x
				host.current_dp -= bonus.y
				host.max_dp -= bonus.y
				break
	return true
