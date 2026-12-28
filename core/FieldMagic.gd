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
	out.append_array(_enchantments(s,p))
	return out

static func _enchantments(s: GameState, p: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for side: int in [p,1-p]:
		var board := s.boards[side]
		for host: UnitInstance in board.units_with_mounted(board.face_up_units(true)):
			for i in host.attached_enchantments.size():
				var entry := host.attached_enchantments[i]
				if entry.owner_id != p or not is_spell(entry.card): continue
				var label := "%s%s%d · 结界%d · %s" % ["我方" if side == p else "对方",
					"攻" if host.current_zone == Enums.ZoneType.ATTACK_ZONE else "防",host.slot_index+1,i+1,entry.card.card_name]
				out.append({"zone":"enchant","attachment":entry,"host":host,"card":entry.card,"label":label})
	return out

static func public_sea_count(s: GameState, p: int) -> int:
	if s.boards[p].sea_replaces_magic or s.destiny_sea_active[p] or not s.destiny_sea[p].is_empty():
		return s.destiny_sea[p].size()
	return -1

## 公开清单和可选目标分开。免疫的牌照常展示，结界列在所属玩家名下，海中暗牌不进入快照。
static func overview(s: GameState, p: int, viewer: int = 0) -> Dictionary:
	var spells: Array[Dictionary] = []
	var attached: Array[Dictionary] = []
	var b := s.boards[p]
	var result := {"spells":spells,"attached":attached,"sea":public_sea_count(s,p),"board_id":b.get_instance_id()}
	if result.sea >= 0: return result
	for i in b.magic_slots.size():
		var c: CardData = b.magic_slots[i]
		if not c: continue
		var entry := {"zone":"magic","index":i,"card":c,"generation":b.magic_generation[i]}
		if b.shield_targets.has(i):
			entry.binding = _host_label(viewer,b.shield_targets[i])
		elif b.shield_stones.has(i):
			var pos := s.stone_index(p,b.shield_stones[i])
			entry.binding = "法力石 %d" % (pos+1) if pos >= 0 else "法力石"
		if entry.has("binding"): attached.append(entry)
		else: spells.append(entry)
	spells.sort_custom(_newest_first)
	attached.sort_custom(_newest_first)
	for entry: Dictionary in _enchantments(s,p):
		attached.append({"zone":"enchant","index":-1,"card":entry.card,"binding":_host_label(viewer,entry.host)})
	return result

static func _newest_first(a: Dictionary,b: Dictionary) -> bool:
	if a.generation == b.generation: return a.index > b.index
	return a.generation > b.generation

static func _host_label(p: int,host: UnitInstance) -> String:
	if not host or host.face_down: return "盖放单位"
	return "%s%s%d · %s" % ["己方" if host.owner_id == p else "对方",
		"攻" if host.current_zone == Enums.ZoneType.ATTACK_ZONE else "防",host.slot_index+1,host.card_data.card_name]

static func has_named(s: GameState, p: int, name: String) -> bool:
	for entry: Dictionary in entries(s,p,false):
		if entry.card.card_name == name: return true
	return false

static func present(s: GameState, p: int, item: Dictionary) -> bool:
	if item.zone == "magic":
		var b := s.boards[p]
		return b.magic_effect_target(item.index) == item.card and b.magic_generation[item.index] == item.generation
	var host: UnitInstance = item.host.current_target()
	var board := s.boards[host.owner_id]
	if host not in board.units_with_mounted(board.face_up_units()): return false
	for entry: Dictionary in host.attached_enchantments:
		if is_same(entry,item.attachment) and entry.owner_id == p and entry.card == item.card: return true
	return false

static func destroy(s: GameState, p: int, item: Dictionary, by_activation: bool = false,controller: int = -1,allow_save: bool = true,after_destroy: Callable = Callable()) -> bool:
	if allow_save and s.print_mode and present(s,p,item) and preload("res://core/PrintDestruction.gd").offer_magic(s,p,item,by_activation,controller,after_destroy): return false
	if not _detach(s,p,item): return false
	s.send_magic_to_grave(p,item.card,by_activation)
	if s.print_mode and item.card.art_source == "archive" and CardEffectRuntime.has_trigger(item.card,"ON_LEAVE"):
		s.pending_leave_triggers.append({"kind":"magic_leave","owner_id":p,"card":item.card})
	if after_destroy.is_valid(): after_destroy.call()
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
