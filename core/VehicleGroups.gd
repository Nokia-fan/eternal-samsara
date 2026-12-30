extends RefCounted

## 白皮书 802、803、842、919。组群保留基础卡与每张乘员的实例。
## 卡图、牌表和旧存档继续用 mounted_spirits，攻击次数、伤害和结界另随实例保存。
const SPIRIT := Enums.CardType.BATTLE_SPIRIT
const VEHICLE := Enums.CardType.VEHICLE
const ATK := Enums.ZoneType.ATTACK_ZONE
const DEF := Enums.ZoneType.DEFENSE_ZONE

static func _key(card: CardData) -> String:
	if card.reprint_of.begins_with("M1-"): return card.reprint_of
	return card.id

static func members(host: UnitInstance) -> Array[CardData]:
	var cards: Array[CardData] = []
	if not host or not host.card_data: return cards
	cards.append(host.card_data)
	cards.append_array(host.mounted_spirits)
	return cards

## 兼容直接载入的旧局面。正常结界路径始终保存实例。
static func passenger(host: UnitInstance, index: int) -> UnitInstance:
	if index < 0 or index >= host.mounted_spirits.size(): return null
	var card := host.mounted_spirits[index]
	var rider: UnitInstance = host.mounted_units.get(index)
	if not rider or rider.card_data != card:
		rider = UnitInstance.new(card,host.owner_id,host.slot_index,host.current_zone)
		rider.entered_turn = host.entered_turn
		host.mounted_units[index] = rider
	rider.duel_ref = host.duel_ref
	return rider

static func _sync_position(host: UnitInstance, rider: UnitInstance) -> void:
	rider.duel_ref = host.duel_ref
	rider.current_zone = host.current_zone
	rider.slot_index = host.slot_index

static func matches(host: UnitInstance, card: CardData, replacing: bool = false) -> bool:
	if not host or not card or not host.card_data or host.face_down: return false
	if host.card_data.card_type != VEHICLE or card.card_type != SPIRIT: return false
	if not replacing and host.mounted_spirits.size() >= host.card_data.boarding_capacity: return false
	if host.card_data.id == "S3-06" and not host.effects_suppressed_this_turn and "圣灵" not in card.subtypes: return false
	var requirement := host.card_data.boarding_trait
	if host.card_data.id == "MR-18": requirement = "神"
	if host.card_data.id == "FH-22": requirement = "海盗"
	if requirement.is_empty(): return true
	for alternative: String in requirement.split("或",false):
		var valid := true
		for required: String in alternative.split("和",false):
			if required not in card.subtypes:
				valid = false
				break
		if valid: return true
	return false

static func can_attach(s: GameState, host: UnitInstance, card: CardData, from_field: UnitInstance = null) -> bool:
	if not s or s.is_game_over or not matches(host,card): return false
	var board := s.boards[host.owner_id]
	if host not in board.face_up_units(): return false
	if from_field:
		if from_field == host or from_field.card_data != card or from_field.face_down: return false
		if from_field not in s.boards[from_field.owner_id].face_up_units(): return false
		if s.blocks_effect_move(from_field,host.owner_id): return false
		if from_field.owner_id == host.owner_id: return true
	return board.allows_unit(card)

## from_field 非空时只挪走基础格。其余来源由调用方在返回 true 后扣掉对应的那张。
static func attach(s: GameState, host: UnitInstance, card: CardData, from_field: UnitInstance = null, owner: int = -1) -> bool:
	if not can_attach(s,host,card,from_field): return false
	var rider := from_field
	if rider:
		s.boards[rider.owner_id].remove_unit(rider.current_zone,rider.slot_index)
		if rider.owner_id != host.owner_id:
			rider.original_owner_id = rider.true_owner()
			rider.owner_id = host.owner_id
	else:
		rider = UnitInstance.new(card,host.owner_id,host.slot_index,host.current_zone)
		if owner >= 0 and owner != host.owner_id: rider.original_owner_id = owner
		rider.entered_turn = s.current_turn
	_sync_position(host,rider)
	host.mounted_units[host.mounted_spirits.size()] = rider
	host.mounted_spirits.append(card)
	refresh(s)
	preload("res://core/G2Fleet.gd").attached(s,host)
	return true

static func _take(host: UnitInstance, index: int, apply_bonus: bool = true) -> UnitInstance:
	var rider := passenger(host,index)
	if not rider: return null
	rider.formation_enemy_spirit_immunity = false
	var bonus := int(host.rider_bonuses.get(index,0))
	if apply_bonus and bonus > 0 and rider.can_receive_stat_modifiers():
		rider.current_ap += bonus
		rider.current_dp += bonus
		rider.max_dp += bonus
		rider.temporary_ap_bonus += bonus
		rider.temporary_dp_bonus += bonus
	for table: Dictionary in [host.rider_bonuses,host.mounted_units]:
		table.erase(index)
		for i in range(index+1,host.mounted_spirits.size()):
			if table.has(i):
				table[i-1] = table[i]
				table.erase(i)
	host.mounted_spirits.remove_at(index)
	return rider

static func release(s: GameState, host: UnitInstance, index: int, zone: Enums.ZoneType, slot: int) -> bool:
	if not host or host not in s.boards[host.owner_id].face_up_units() or zone not in [ATK,DEF]: return false
	var rider := passenger(host,index)
	if not rider or s.blocks_effect_move(rider,host.owner_id): return false
	var board := s.boards[rider.owner_id]
	if not board.is_slot_empty(zone,slot) or board.forbids_unit(rider.card_data): return false
	_take(host,index)
	board.place_unit(rider,zone,slot)
	refresh(s)
	return true

static func _enabled(host: UnitInstance, i: int) -> bool:
	var rider: UnitInstance = host.mounted_units.get(i)
	return not rider or (not rider.face_down and not rider.effects_suppressed_this_turn)

## 903/905/906/920 指组群。只读取成员的相应特殊能力，不合并印刷攻防。
static func rider_keyword(host: UnitInstance, property: StringName) -> bool:
	for i in host.mounted_spirits.size():
		if not _enabled(host,i): continue
		if property == &"has_advance":
			if passenger(host,i).has_advance_keyword(): return true
			continue
		if property == &"has_flying":
			if passenger(host,i).flies(): return true
			continue
		if property == &"first_strike":
			if passenger(host,i).strikes_first(): return true
			continue
		if property == &"has_piercing":
			var rider := passenger(host,i)
			if preload("res://core/RevisedContinuous.gd").loses_flight_and_piercing(rider): continue
			if rider.temporary_lost_piercing or preload("res://core/ValkyrieGuna.gd").blocks_piercing(host.duel_state(),rider): continue
		if bool(host.mounted_spirits[i].get(property)): return true
		var rider: UnitInstance = host.mounted_units.get(i)
		if not rider: continue
		match property:
			&"has_piercing":
				if rider.temporary_piercing: return true
			&"has_defense":
				if rider.temporary_defense: return true
	return false

static func movement_protected(u: UnitInstance, controller: int) -> bool:
	return u.owner_id != controller and (u.group_movement_protection or u.group_protected_this_turn or u.petrify_bonus() > 0)

static func _apply_static(u: UnitInstance, bonus: Vector2i, protected: bool) -> void:
	u.group_movement_protection = protected
	if u.pi_seals > 0: return
	if u.effects_suppressed_this_turn or not u.can_receive_stat_modifiers(): bonus = Vector2i.ZERO
	var delta := bonus - u.group_bonus
	if delta == Vector2i.ZERO: return
	u.group_bonus = bonus
	u.current_ap += delta.x
	u.max_dp += delta.y
	u.current_dp += delta.y

static func refresh_board(board: BoardState) -> void:
	var hosts := board.face_up_units()
	var admirals := 0
	for host: UnitInstance in hosts:
		if not host.effects_suppressed_this_turn and _key(host.card_data) == "M1-33": admirals += 1
		for i in host.mounted_spirits.size():
			if _enabled(host,i) and _key(host.mounted_spirits[i]) == "M1-33": admirals += 1
	for host: UnitInstance in hosts:
		var same_group := Vector2i.ZERO
		var host_only := Vector2i.ZERO
		var protected := false
		if not host.effects_suppressed_this_turn:
			match _key(host.card_data):
				"M1-31":
					same_group.y += 2
					protected = true
				"M1-32":
					same_group.x += 2
		if host.card_data.card_type == VEHICLE and "海底人" in host.card_data.subtypes:
			host_only += Vector2i.ONE * admirals
		for i in host.mounted_spirits.size():
			if not _enabled(host,i): continue
			match _key(host.mounted_spirits[i]):
				"M1-21": host_only.x += 2
				"M1-27": host_only += Vector2i.ONE
				"M1-31":
					same_group.y += 2
					protected = true
				"M1-32": same_group.x += 2
		_apply_static(host,same_group+host_only,protected)
		for i in host.mounted_spirits.size():
			var rider := passenger(host,i)
			_sync_position(host,rider)
			_apply_static(rider,same_group,protected)
	preload("res://core/M23Formation.gd").update_riders(board)

static func refresh(s: GameState) -> void:
	s.refresh_print_effects()
	for board: BoardState in s.boards:
		refresh_board(board)
		for host: UnitInstance in board.attack_slots + board.defense_slots:
			if host and host.is_destroyed() and not host.face_down:
				s.leave_field(host,s.graveyard[host.owner_id],null,false,true)

static func end_turn(s: GameState) -> void:
	for board: BoardState in s.boards:
		for member: UnitInstance in preload("res://core/M1Units.gd").all_units(board):
			member.untargetable_magic = false
			for entry: Dictionary in member.attached_arms + member.attached_enchantments:
				entry.erase("untargetable_magic")
		for host: UnitInstance in board.face_up_units():
			host.group_protected_this_turn = false
			for i in host.mounted_spirits.size():
				var rider := passenger(host,i)
				rider.current_ap -= rider.temporary_ap_bonus
				rider.max_dp -= rider.temporary_dp_bonus
				rider.current_dp = rider.max_dp
				rider.temporary_ap_bonus = 0
				rider.temporary_dp_bonus = 0
				rider.temporary_defense = false
				rider.temporary_first_strike = false
				rider.temporary_piercing = false
				rider.temporary_attack_from_defense = false
				rider.no_attack_this_turn = false
				rider.redirect_next_to_owner = false
				rider.group_protected_this_turn = false
				rider.cannot_be_moved_by_card_effect_this_turn = false
				rider.effects_suppressed_this_turn = false
				rider.clear_stone_effects()
				rider.restore_printed_traits()
				host.mounted_spirits[i] = rider.card_data
				rider.stats_suppressed_this_turn = false
				rider.reset_turn_flags()
		refresh_board(board)

## 802.4、600.3。基础卡回手、回卡组、移出时，乘员回各自拥有者的对应区域。
## 蓝海豚和电鳗司令只在载具破坏时询问，单纯离场不会发出选择和抽牌。
static func leave(s: GameState, host: UnitInstance, destination: Array, top: bool, destroyed: bool, banished: bool, combat_destroyed: bool = false, source: UnitInstance = null, controller: int = -1) -> void:
	var p := host.owner_id
	while not host.mounted_spirits.is_empty():
		var rider := _take(host,0)
		var q := rider.owner_id
		var card := rider.card_data
		var can_trigger := destroyed and not preload("res://core/FantasyEvents.gd").triggers_blocked(s,rider)
		if can_trigger and rider.has_skill("M2-16"):
			s.queue_card_event(q,card,_draw_choices)
		var dolphin := destroyed and _key(host.card_data) == "M1-28" and not host.effects_suppressed_this_turn
		var eel := can_trigger and rider.has_skill("M3-25")
		if (dolphin or eel) and not s.is_game_over:
			s.queue_card_event(p if dolphin else q,host.card_data if dolphin else card,_rescue_choices,
				{"rider":rider,"dolphin":dolphin,"eel":eel,"combat_destroyed":combat_destroyed})
			continue
		var target: Array = s.graveyard[q]
		if not destroyed:
			if banished or is_same(destination,s.removed[p]): target = s.removed[q]
			elif is_same(destination,s.hand[p]): target = s.hand[q]
			elif is_same(destination,s.deck[p]): target = s.deck[q]
		depart_passenger(s,host,rider,target,top,destroyed,source,controller,combat_destroyed)
	host.rider_bonuses.clear()
	host.mounted_units.clear()

## 艨艟战舰的乘员先完成破坏和离场。仅能把这次送墓的牌选择回手。
static func depart_passenger(s: GameState,host: UnitInstance,rider: UnitInstance,destination: Array,top: bool,
		destroyed: bool,source: UnitInstance,controller: int,combat_destroyed: bool) -> void:
	if controller < 0: controller = source.owner_id if source else s.current_effect_controller
	var eligible := s.print_mode and host.card_data.id == "P1-32" and (destroyed or combat_destroyed or rider.is_destroyed()) \
		and (combat_destroyed or controller != host.owner_id) and s.quiet_departure != host \
		and not preload("res://core/FantasyEvents.gd").triggers_blocked(s,host)
	var owner := rider.true_owner()
	var grave_count := s.graveyard[owner].size()
	_move_detached(s,rider,destination,top,destroyed,source,controller,combat_destroyed)
	if eligible and s.graveyard[owner].size() == grave_count+1:
		var index := 0 if top else grave_count
		if s.graveyard[owner][index] == rider.card_data:
			s.queue_card_event(host.owner_id,host.card_data,_warship_rescue_options,
				{"grave_entry":{"card":rider.card_data,"owner":owner,"index":index}})

static func _warship_rescue_options(s: GameState,event: Dictionary) -> Dictionary:
	var entry: Dictionary = event.grave_entry
	if not s.matches_grave_entry(entry): return {}
	var owner: int = entry.owner
	var c: CardData = entry.card
	if c.is_extra_deck or not s.can_move_grave(owner,c,"hand",event.owner_id): return {}
	return {"离场 · 战魂回手 · "+c.card_name:_warship_rescue.bind(s,event),"不发动 · 艨艟战舰":func() -> void: pass}

static func _warship_rescue(s: GameState,event: Dictionary) -> void:
	if not _warship_rescue_options(s,event).is_empty():
		var entry: Dictionary = event.grave_entry
		s.hand[entry.owner].append(s.take_grave_entry(entry))

static func _move_detached(s: GameState, rider: UnitInstance, destination: Array, top: bool, destroyed: bool, source: UnitInstance = null, controller: int = -1, combat_destroyed: bool = false) -> void:
	var p := rider.owner_id
	const BullReturn := preload("res://core/BullReturn.gd")
	var bull_return := BullReturn.field_snapshot(s,rider,source,destroyed,combat_destroyed)
	rider.restore_printed_traits()
	var card := rider.card_data
	s.clear_damage_transfer(rider)
	# 旧槽位方式结界的魔法也跟随乘员，复用同一离场清理。
	for owner in 2:
		var board := s.boards[owner]
		for slot: int in board.shield_targets.keys():
			if board.shield_targets[slot] == rider:
				var magic := board.remove_magic(slot,-1,false)
				if magic: rider.attached_enchantments.append({"card":magic,"owner_id":owner})
	var magic_actor := controller if controller >= 0 else (source.owner_id if source else -1)
	preload("res://core/PackEvents.gd").detach(s,rider,destination,destroyed,top,magic_actor,not combat_destroyed and s.quiet_departure != rider)
	var arms := rider.attached_arms.duplicate()
	rider.attached_arms.clear()
	var zone := "removed" if s.exile_on_leave.has(rider) else GameState.Packs.destination(s,p,destination)
	for arm: Dictionary in arms:
		preload("res://core/PrintArms.gd").leave(s,rider,arm.card,source,arm.get("owner_id",-1),destroyed,zone,top)
	if card.id.begins_with("TOKEN-"): return
	if card.is_extra_deck and (is_same(destination,s.deck[p]) or is_same(destination,s.hand[p])): destination = s.removed[p]
	if s.exile_on_leave.has(rider) or (destroyed and not combat_destroyed and rider.has_skill("M1-96")): destination = s.removed[p]
	if destroyed and GameState.Packs.M23.exiles_destroyed(s,source,rider): destination = s.removed[p]
	var landing := s.destination_for_owner(rider,destination)
	var owner := rider.true_owner()
	bull_return = bull_return and is_same(landing,s.graveyard[owner])
	if bull_return:
		card = card.duplicate() as CardData
		rider.card_data = card
	if top: landing.push_front(card)
	else: landing.append(card)
	if is_same(landing,s.removed[rider.true_owner()]): s.queue_banish_trigger(rider.true_owner(),card,"field")
	if s.quiet_departure == rider: return
	preload("res://core/PackEvents.gd").leave(s,rider,destination,destroyed,source,controller,combat_destroyed)
	if bull_return: BullReturn.sent(s,p,owner,card,rider.current_zone)
	if not rider.effects_suppressed_this_turn and not (is_same(destination,s.graveyard[p]) and GameState.Packs.M23.grave_muted(s)) and _key(card) in ["M1-34","M1-35","M1-36","M1-37"]:
		s.pending_leave_triggers.append({"kind":"unit","owner_id":p,"card":card})

static func _draw_choices(s: GameState, event: Dictionary) -> Dictionary:
	return {"蓝斯 · 载具破坏，抽一张牌":s.draw_card.bind(event.owner_id)}

static func _rescue_choices(s: GameState, event: Dictionary) -> Dictionary:
	var options := {}
	var rider: UnitInstance = event.rider
	var name := rider.card_data.card_name
	if event.dolphin:
		options["蓝海豚 · 把%s移回手牌，抽一张牌" % name] = _rescue.bind(s,event,true,true)
	if event.eel:
		options["电鳗司令 · 把%s移回手牌" % name] = _rescue.bind(s,event,true,false)
	options["不发动 · %s送往墓地" % name] = _rescue.bind(s,event,false,false)
	return options

static func _rescue(s: GameState, event: Dictionary, bounce: bool, draw: bool) -> void:
	var rider: UnitInstance = event.rider
	var p := rider.owner_id
	_move_detached(s,rider,s.hand[p] if bounce else s.graveyard[p],false,not bounce,null,-1,event.get("combat_destroyed",false))
	if draw and not s.is_game_over: s.draw_card(event.owner_id)

## 906.1–3。防守次数跟随每一份能力，乘员解放后仍保留其使用记录。
static func own_defenses(u: UnitInstance) -> int:
	if not u or not u.card_data or u.face_down or u.effects_suppressed_this_turn or u.temporary_keyword_loss or u.get_meta("m23_suppressed_keywords",false): return 0
	var count := 0
	if u.card_data.has_defense:
		count = maxi(1,u.card_data.effect_text.get_slice("\n",0).replace("防守区","").count("防守"))
	if "G1-05" in u.copied_kings: count += 1
	for model: CardData in u.acquired_effects:
		if model.has_defense:
			count += maxi(1,model.effect_text.get_slice("\n",0).replace("防守区","").count("防守"))
	if u.temporary_defense: count += 1
	if u.rock_defense: count += 1
	if "S12-C03" in u.s12_copied_effects: count += 1
	return count

static func defense_count(s: GameState,u: UnitInstance) -> int:
	if not u or u.face_down or u.effects_suppressed_this_turn or u.get_meta("m23_suppressed_keywords",false): return 0
	var count := own_defenses(u)
	if preload("res://core/FantasyDamage.gd").hannibal_applies(s,u): count += 1
	var own := s.boards[u.owner_id]
	for index: int in own.shield_targets:
		if own.shield_targets[index] == u and own.magic_slots[index] and own.magic_slots[index].has_defense and preload("res://core/EarlyRules.gd").magic_active(s,own.magic_slots[index]):
			count += 1
	for entry: Dictionary in u.attached_enchantments:
		if entry.card.has_defense and preload("res://core/EarlyRules.gd").magic_active(s,entry.card): count += 1
	return count

static func _defense_source(s: GameState, u: UnitInstance) -> UnitInstance:
	if not u or u.face_down: return null
	for i in range(-1,u.mounted_spirits.size()):
		var item := u if i < 0 else passenger(u,i)
		if defense_count(s,item) > maxi(1 if item.has_defended_this_turn else 0,item.defenses_this_turn): return item
	return null

static func can_defend(s: GameState, u: UnitInstance) -> bool:
	return _defense_source(s,u) != null

static func record_defense(s: GameState, u: UnitInstance) -> void:
	var member := _defense_source(s,u)
	if not member: return
	member.defenses_this_turn = maxi(1 if member.has_defended_this_turn else 0,member.defenses_this_turn)+1
	member.has_defended_this_turn = true

## 804.4/6。旧基础卡自身的静态修正不转移，保留临时效果、乘员和已受伤害。
static func take_for_shift(old: UnitInstance) -> Dictionary:
	var state := {"members":old.mounted_spirits,"units":old.mounted_units,"bonuses":old.rider_bonuses}
	old.mounted_spirits = []
	old.mounted_units = {}
	old.rider_bonuses = {}
	return state

static func restore_shift(unit: UnitInstance, state: Dictionary) -> void:
	unit.mounted_spirits = state.members
	unit.mounted_units = state.units
	unit.rider_bonuses = state.bonuses

static func complete_shift(s: GameState, old: UnitInstance, unit: UnitInstance, state: Dictionary) -> void:
	unit.defenses_this_turn = old.defenses_this_turn
	unit.group_protected_this_turn = old.group_protected_this_turn
	restore_shift(old,state)
	while not old.mounted_spirits.is_empty():
		var bonus: int = old.rider_bonuses.get(0,0)
		var rider := _take(old,0,false)
		if matches(unit,rider.card_data):
			_sync_position(unit,rider)
			# 804.6。乘员仍然结界，解放时才应用的修正换序号后保留。
			if bonus > 0: unit.rider_bonuses[unit.mounted_spirits.size()] = bonus
			unit.mounted_units[unit.mounted_spirits.size()] = rider
			unit.mounted_spirits.append(rider.card_data)
		else:
			_move_detached(s,rider,s.graveyard[rider.owner_id],false,true)
	refresh_board(s.boards[unit.owner_id])
