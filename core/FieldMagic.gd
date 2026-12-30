extends RefCounted

## 305.3–4、405.2、802。场上的魔法既有魔法区里的卡，也有战魂下方的结界。
## 同一编号的副本共用 CardData，用入场序号或附着记录区分实际目标。
static func is_spell(c: CardData) -> bool:
	return c and c.card_type in [Enums.CardType.CONTINUOUS_SPELL,Enums.CardType.SPELL]

## 831.1。检查来源时与结算时共用，枚举全场卡牌和离场清理无需传入攻击方。
static func _blocked(s: GameState,entry: Dictionary, source: CardData, opposing: bool) -> bool:
	if source and source.card_type == Enums.CardType.BATTLE_SPIRIT and entry.get("m6_spirit_ward_turn",-1) == s.current_turn: return true
	if not opposing: return false
	if entry.card.is_sanctuary: return true
	if not source: return false
	if is_spell(source) and entry.get("untargetable_magic",false): return true
	return source.card_type == Enums.CardType.BATTLE_SPIRIT and CardDatabase.canonical_id(entry.card) == "M1-106"

static func entries(s: GameState, p: int, targetable: bool = true, source: CardData = null, opposing: bool = false) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if targetable and opposing and s.east_wind_blocks(p,1-p,source): return out
	var board := s.boards[p]
	for i in board.magic_slots.size():
		var c: CardData = board.magic_effect_target(i,source,opposing) if targetable else board.magic_slots[i]
		if is_spell(c):
			out.append({"zone":"magic","index":i,"card":c,"generation":board.magic_generation[i],
				"label":"魔法区%d · %s" % [i+1,c.card_name]})
	out.append_array(_enchantments(s,p,targetable,source,opposing))
	return out

static func _enchantments(s: GameState, p: int, targetable: bool = false, source: CardData = null, opposing: bool = false) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for side: int in [p,1-p]:
		for host: UnitInstance in preload("res://core/M1Units.gd").all_units(s.boards[side],true):
			for i in host.attached_enchantments.size():
				var entry := host.attached_enchantments[i]
				if entry.owner_id != p or not is_spell(entry.card): continue
				if targetable and _blocked(s,entry,source,opposing): continue
				if targetable and (source or opposing) and preload("res://core/G2Silo.gd").attachment_protected(s,entry): continue
				var seat := _position(host)
				var place := "%s · 结界%d · %s" % [seat,i+1,entry.card.card_name]
				var label := ("我方" if side == p else "对方") + place
				out.append({"zone":"enchant","attachment":entry,"host":host,"card":entry.card,"label":label,
					"location":place,"side":side})
	return out

## 同一战位含载具和各乘员。字典用标签作键，不能让同名结界覆盖其他乘员的候选。
static func _position(host: UnitInstance) -> String:
	var zone := "攻" if host.current_zone == Enums.ZoneType.ATTACK_ZONE else "防"
	var title := zone + str(host.slot_index+1)
	var s := host.duel_state()
	if s and host.slot_index in [0,1,2]:
		var board := s.boards[host.owner_id]
		var base: UnitInstance = (board.attack_slots if zone == "攻" else board.defense_slots)[host.slot_index]
		if base and host != base:
			var seat := preload("res://core/M1Units.gd").instances(base).find(host)
			if seat > 0: title += " · 乘员%d" % seat
	return title

## 归属是结界控制方，位置按当前选择者视角标注。结界可挂在另一方战位。
static func target_label(viewer: int, owner: int, item: Dictionary, own: String = "我方", other: String = "对方") -> String:
	var side := own if viewer == owner else other
	if item.zone != "enchant": return side + str(item.label)
	if item.side != owner: side += "结界于" + (own if viewer == item.side else other)
	return side + str(item.location)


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
	return "%s%s · %s" % ["己方" if host.owner_id == p else "对方",_position(host),host.card_data.card_name]

static func has_named(s: GameState, p: int, name: String) -> bool:
	for entry: Dictionary in entries(s,p,false):
		if entry.card.card_name == name: return true
	return false

static func present(s: GameState, p: int, item: Dictionary, source: CardData = null, opposing: bool = false) -> bool:
	if opposing and s.east_wind_blocks(p,1-p,source): return false
	if item.zone == "magic":
		var b := s.boards[p]
		return b.magic_effect_target(item.index,source,opposing) == item.card and b.magic_generation[item.index] == item.generation
	var host: UnitInstance = item.host.current_target()
	if host not in preload("res://core/M1Units.gd").all_units(s.boards[host.owner_id]): return false
	for entry: Dictionary in host.attached_enchantments:
		if is_same(entry,item.attachment) and entry.owner_id == p and entry.get("shifted",false):
			# 804.5 已经指定的这份结界随原位变幻更新，不能误取其他同名副本。
			item.card = entry.card
		if is_same(entry,item.attachment) and entry.owner_id == p and entry.card == item.card:
			if (source or opposing) and preload("res://core/G2Silo.gd").attachment_protected(s,entry): return false
			return not _blocked(s,entry,source,opposing)
	return false

static func destroy_target(s: GameState, p: int, item: Dictionary, actor: int, source: CardData, by_activation: bool = false,after_destroy: Callable = Callable()) -> bool:
	if not present(s,p,item,source,actor != p): return false
	return destroy(s,p,item,by_activation,actor,true,after_destroy)

static func destroy(s: GameState, p: int, item: Dictionary, by_activation: bool = false,controller: int = -1,allow_save: bool = true,after_destroy: Callable = Callable()) -> bool:
	if allow_save and s.print_mode and present(s,p,item) and preload("res://core/PrintDestruction.gd").offer_magic(s,p,item,by_activation,controller,after_destroy): return false
	if not _detach(s,p,item,controller): return false
	s.send_magic_to_grave(p,item.card,by_activation)
	if s.print_mode and item.card.id != "S11-A03" and not GameState.Packs.M23.handles(item.card) and not preload("res://core/EarlyRules.gd").handles(item.card) and item.card.art_source == "archive" and CardEffectRuntime.has_trigger(item.card,"ON_LEAVE"):
		s.pending_leave_triggers.append({"kind":"magic_leave","owner_id":p,"card":item.card})
	if after_destroy.is_valid(): after_destroy.call()
	return true

static func banish(s: GameState, p: int, item: Dictionary) -> bool:
	if not _detach(s,p,item): return false
	s.removed[p].append(item.card)
	s.queue_banish_trigger(p,item.card,"field")
	return true

static func move_key(side: int,item: Dictionary) -> String:
	return "protect_magic:%d:%d:%d"%[side,item.index,item.generation]

static func can_move(s: GameState,side: int,item: Dictionary,actor: int) -> bool:
	if actor == side: return true
	if item.zone == "enchant": return item.attachment.get("enemy_move_block_turn",-1) != s.current_turn
	return not s.used.has(move_key(side,item))

static func return_to_hand(s: GameState, p: int, item: Dictionary, actor: int, source: CardData, to_top: bool = false, to_bottom: bool = false) -> bool:
	if not can_move(s,p,item,actor) or not present(s,p,item,source,actor != p) or not _detach(s,p,item,actor): return false
	if item.card.is_extra_deck or preload("res://core/GalaxyExtra.gd").was_in_extra(s,p,item.card):
		s.removed[p].append(item.card)
		s.queue_banish_trigger(p,item.card,"magic")
	elif to_top: s.deck[p].push_front(item.card)
	elif to_bottom: s.deck[p].push_back(item.card)
	else: s.hand[p].append(item.card)
	return true

static func _detach(s: GameState, p: int, item: Dictionary, actor: int = -1) -> bool:
	if not present(s,p,item): return false
	var host: UnitInstance
	if item.zone == "magic":
		host = s.boards[p].shield_targets.get(item.index)
		s.boards[p].remove_magic(item.index,actor)
	else:
		host = item.host.current_target()
		for i in host.attached_enchantments.size():
			if is_same(host.attached_enchantments[i],item.attachment):
				preload("res://core/JianxiaAdjustments.gd").magic_leaving(s,p,item.card,actor)
				host.attached_enchantments.remove_at(i)
				var bonus: Vector2i = item.attachment.get("applied_bonus",Vector2i.ZERO)
				host.current_ap -= bonus.x
				host.current_dp -= bonus.y
				host.max_dp -= bonus.y
				break
	# 802.5。结界离场不直接带走宿主，但撤下防御修正后必须检查已有伤害。
	s.refresh_print_effects()
	if host and host.is_destroyed():
		preload("res://core/M1Units.gd").leave(s,host,s.graveyard[host.owner_id],null,true)
	return true
