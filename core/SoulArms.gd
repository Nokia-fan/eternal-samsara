extends RefCounted

## 830.2 场上结界与解放作为起动1入链。手牌专用直装只共用次数，不能响应。
const ATK := Enums.ZoneType.ATTACK_ZONE
const DEF := Enums.ZoneType.DEFENSE_ZONE
const VERDANDI := "M12-32"
const BOARDING := -2
const Groups := preload("res://core/VehicleGroups.gd")
const Arthur := "M11-21"

## 919.3 搭载次数跟随这辆载具，换区不刷新。同名的另一辆载具独立计数。
static func _mount_key(vehicle: UnitInstance) -> String:
	return "mount_%d" % vehicle.get_instance_id()

static func timing(s: GameState, p: int) -> bool:
	return s.active_player_id == p and s.current_phase == Enums.Phase.ACTION and s.has_priority(p) and not s.effect_chain.is_open

static func _key(unit: UnitInstance, index: int) -> String:
	if index == BOARDING: return "verdandi_" + _mount_key(unit)
	# 804.4–6。已改写的解放跟随武装本身，不绑定承载它的战魂或位置。
	if index < 0: return "verdandi_unit_%d" % unit.get_instance_id()
	var info := unit.attached_arms[index]
	if not info.has("identity"): info.identity = RefCounted.new()
	return "verdandi_arm_%d" % info.identity.get_instance_id()

## 804.4。保留旧键供已经入链的起动使用。新载具继承已生效的改写。
static func inherit_boarding_rewrite(s: GameState, old: UnitInstance, replacement: UnitInstance) -> void:
	if replacement.card_data.card_type != Enums.CardType.VEHICLE or replacement.card_data.boarding_capacity <= 0: return
	var old_key := _key(old,BOARDING)
	if s.used.has(old_key):
		s.used[_key(replacement,BOARDING)] = s.used[old_key]

class Command extends RefCounted:
	var state: GameState
	var unit: UnitInstance
	var index: int
	var arm: CardData
	var turn: int
	var rewrite_key: String
	var use_key: String
	var validate: Callable
	var effect: Callable
	var declared := false
	var completed := false
	var controller := -1

	func declare(player: int, card: CardData, source: UnitInstance) -> bool:
		if declared or completed or turn != state.current_turn or state.used.has(use_key): return false
		if player != unit.owner_id or card != unit.card_data or (source and source != unit): return false
		if player != state.active_player_id or state.current_phase != Enums.Phase.ACTION or not state.has_priority(player): return false
		if not state.effect_chain.items.is_empty() or unit not in state.boards[player].face_up_units(): return false
		if index >= 0:
			if index >= unit.attached_arms.size() or unit.attached_arms[index].card != arm: return false
			if not PrintDuel.SoulArms._can_release(state,unit,arm) or PrintDuel.SoulArms._key(unit,index) != rewrite_key: return false
		if validate.is_valid() and not validate.call(): return false
		# 209.3.e / 305.8 起动入链即用掉次数。改写或丢失对象均不退还。
		state.used[use_key] = true
		declared = true
		controller = player
		return true

	func execute(_keep: RefCounted) -> void:
		if completed or state.is_game_over or turn != state.current_turn: return
		var p := unit.owner_id
		if not declared and (state.effect_chain.is_open or not declare(p,unit.card_data,unit)): return
		completed = true
		if state.used.has(rewrite_key):
			state.apply_damage_to_player(1-controller,1,false,controller,false,true)
		elif effect.is_valid():
			effect.call()

static func _command(s: GameState, u: UnitInstance, index: int, action: Callable = Callable(), validate: Callable = Callable()) -> Callable:
	var command := Command.new()
	command.state = s
	command.unit = u
	command.index = index
	command.arm = u.card_data if index < 0 else u.attached_arms[index].card
	command.turn = s.current_turn
	command.rewrite_key = _key(u,index)
	command.use_key = _mount_key(u) if index == BOARDING else "soul_arm_%d" % u.owner_id
	command.validate = validate
	command.effect = action
	return command.execute.bind(command)

static func _can_board(s: GameState, vehicle: UnitInstance, rider: UnitInstance, declaring: bool) -> bool:
	var p := vehicle.owner_id
	if rider.owner_id != p: return false
	var c := vehicle.card_data
	if declaring and (vehicle.effects_suppressed_this_turn or (c.id == "SP-95" and (s.mana_count(p) < 4 or not s.available_mana(p).has(Enums.Element.WATER)))): return false
	return Groups.can_attach(s,vehicle,rider.card_data,rider) and rider.allows_enchant(p,c)

static func boarding_options(s: GameState, vehicle: UnitInstance) -> Dictionary:
	var options := {}
	var p := vehicle.owner_id
	# 919.3。空的行动阶段优先权窗口仍可声明搭载。
	if s.active_player_id != p or s.current_phase != Enums.Phase.ACTION or not s.has_priority(p): return options
	if not s.effect_chain.items.is_empty() or s.used.has(_mount_key(vehicle)): return options
	if s.used.has(_key(vehicle,BOARDING)):
		options["起动1 · 搭载已改写 · 对对方玩家造成1点神圣伤害"] = _command(s,vehicle,BOARDING)
		return options
	for rider: UnitInstance in s.boards[p].face_up_units(true):
		if not _can_board(s,vehicle,rider,true): continue
		var label := "搭载战魂 · %s · %s%d (%d/%d)" % [rider.card_data.card_name,"攻" if rider.current_zone == ATK else "防",rider.slot_index+1,vehicle.mounted_spirits.size()+1,vehicle.card_data.boarding_capacity]
		options[label] = _command(s,vehicle,BOARDING,_board.bind(s,vehicle,rider),_can_board.bind(s,vehicle,rider,true))
	return options

static func _board(s: GameState, vehicle: UnitInstance, rider: UnitInstance) -> void:
	rider = rider.current_target()
	# 209.3.f、804.5。仅乘员是目标，载具离场后原搭载不能作用到新载具。
	if _can_board(s,vehicle,rider,false): Groups.attach(s,vehicle,rider.card_data,rider)

## 先检查武装自身的限制，再检查亚瑟王的组群限制。宣言与结算都要复核。
static func _can_release(s: GameState, host: UnitInstance, arm: CardData) -> bool:
	if arm.id in ["M10-59","DF-61"]: return false
	if host.card_data.id != Arthur or PrintDuel.FantasyDamage.non_keyword_suppressed(s,host): return true
	return not CardEffectRuntime._can_pay_cost(s,host.owner_id,host,host.card_data,{"mana":{"风":2}})

static func _arthur_ready(s: GameState, p: int, u: UnitInstance) -> bool:
	return u.owner_id == p and u in s.boards[p].face_up_units() and not u.effects_suppressed_this_turn \
		and not PrintDuel.FantasyDamage.non_keyword_suppressed(s,u) \
		and CardEffectRuntime._can_pay_cost(s,p,u,u.card_data,{"mana":{"风":2}})

static func _arthur_grave_target(s: GameState, p: int, u: UnitInstance, arm: CardData, copy: int) -> bool:
	return s.graveyard[p].count(arm) >= copy and s.can_move_grave(p,arm,"field",p) \
		and PrintDuel.Arms.can_equip(s,p,u.current_target(),arm)

static func _arthur_options(s: GameState, u: UnitInstance) -> Dictionary:
	var p := u.owner_id
	var out := {}
	var key := "arthur_arm:%d" % u.get_instance_id()
	var ready := _arthur_ready.bind(s,p,u)
	if int(s.used.get(key,0)) >= 2 or not s.has_priority(p) or not ready.call(): return out
	# 手牌只宣言来源区域，具体手牌在结算时选择。墓地为公开区域，入链前指定。
	if not _arthur_hand_choices(s,p,u).is_empty():
		var hand_ready := func() -> bool: return ready.call() and not _arthur_hand_choices(s,p,u).is_empty()
		out.merge(EffectChain.ActivatedModel.wrap(s,p,key,{"起动2 · 从手牌结界灵魂武装，然后抽一张":_arthur_hand_choices.bind(s,p,u)},2,hand_ready,Callable(),u))
	var copies := {}
	for i in s.graveyard[p].size():
		var arm: CardData = s.graveyard[p][i]
		var copy := int(copies.get(arm,0))+1
		copies[arm] = copy
		if not _arthur_grave_target(s,p,u,arm,copy): continue
		var title := "起动2 · 墓地%d · %s 结界，然后抽一张" % [i+1,arm.card_name]
		var grave_ready := func() -> bool: return ready.call() and _arthur_grave_target(s,p,u,arm,copy)
		out.merge(EffectChain.ActivatedModel.wrap(s,p,key,{title:_arthur_grave.bind(s,p,u,arm,copy)},2,grave_ready,Callable(),u))
	return out

static func _arthur_hand_choices(s: GameState, p: int, u: UnitInstance) -> Dictionary:
	var out := {}
	for i in s.hand[p].size():
		var arm: CardData = s.hand[p][i]
		if PrintDuel.Arms.can_equip(s,p,u.current_target(),arm):
			out["手牌%d · 结界 %s" % [i+1,arm.card_name]] = _arthur_equip.bind(s,p,u,arm,s.hand[p])
	return out

static func _arthur_grave(s: GameState, p: int, u: UnitInstance, arm: CardData, copy: int) -> void:
	if _arthur_grave_target(s,p,u,arm,copy):
		_arthur_equip(s,p,u,arm,s.graveyard[p])

static func _arthur_equip(s: GameState, p: int, u: UnitInstance, arm: CardData, pile: Array) -> void:
	var host := u.current_target()
	if arm not in pile or not PrintDuel.Arms.can_equip(s,p,host,arm): return
	pile.erase(arm)
	PrintDuel.attach_arm(host,arm,p,null,s)
	s.draw_batch(p,1)

static func field_options(s: GameState, u: UnitInstance) -> Dictionary:
	var options := _arthur_options(s,u) if u.card_data.id == Arthur else {}
	var p := u.owner_id
	if not timing(s,p) or s.used.has("soul_arm_%d" % p): return options
	var board := s.boards[p]
	if u.card_data.has_soul_arm and u.card_data.card_type == Enums.CardType.BATTLE_SPIRIT and u.attached_arms.is_empty():
		if s.used.has(_key(u,-1)):
			options["起动1 · 结界已改写 · 对对方玩家造成1点神圣伤害"] = _command(s,u,-1)
		else:
			for host: UnitInstance in board.face_up_units(true):
				if host == u or host.card_data.card_type != Enums.CardType.BATTLE_SPIRIT or host.attached_arms.size() >= 2: continue
				if not host.allows_enchant(p,u.card_data): continue
				var label := "灵魂武装结界 → %s区%d %s (%s)" % ["攻" if host.current_zone == ATK else "防",host.slot_index+1,host.card_data.card_name,u.card_data.arm_bonus_label()]
				options[label] = _command(s,u,-1,_equip.bind(s,u,host))
	for index in u.attached_arms.size():
		var arm: CardData = u.attached_arms[index].card
		if not _can_release(s,u,arm): continue
		if s.used.has(_key(u,index)):
			options["起动1 · %s 解放已改写 · 对对方玩家造成1点神圣伤害" % arm.card_name] = _command(s,u,index)
			continue
		if not board.allows_unit(arm,u.attached_arms[index]): continue
		for zone: Enums.ZoneType in [ATK,DEF]:
			for slot in 3:
				if board.is_slot_empty(zone,slot):
					var label := "解放武装 · %s → %s区%d" % [arm.card_name,"攻" if zone == ATK else "防",slot+1]
					options[label] = _command(s,u,index,_liberate.bind(s,u,index,u.attached_arms[index],zone,slot))
	return options

static func _equip(s: GameState, u: UnitInstance, host: UnitInstance) -> void:
	var b := s.boards[u.owner_id]
	host = host.current_target()
	if not u.attached_arms.is_empty() or u not in b.face_up_units() or host not in b.face_up_units(): return
	if host == u or host.card_data.card_type != Enums.CardType.BATTLE_SPIRIT or host.attached_arms.size() >= 2 or not host.allows_enchant(u.owner_id,u.card_data): return
	s.clear_attached_enchantments(u)
	b.remove_unit(u.current_zone,u.slot_index)
	PrintDuel.attach_arm(host,u.card_data,u.true_owner(),u,s)

static func _liberate(s: GameState, host: UnitInstance, index: int, info: Dictionary, zone: Enums.ZoneType, slot: int) -> void:
	host = host.current_target()
	var p := host.owner_id
	var b := s.boards[p]
	if host not in b.face_up_units() or index >= host.attached_arms.size(): return
	var arm: CardData = info.card
	if not _can_release(s,host,arm): return
	if not is_same(host.attached_arms[index],info) or not b.allows_unit(arm,info) or not b.is_slot_empty(zone,slot): return
	var u := UnitInstance.new(arm,p,slot,zone)
	if arm.id == PrintDuel.ArmorMagic.ID:
		u.set_meta("armor_magic_identity",PrintDuel.ArmorMagic.arm_identity(info))
	u.original_owner_id = info.get("owner_id",host.true_owner())
	u.entered_turn = info.get("entered_turn",host.entered_turn)
	var marks: Array[Dictionary] = []
	marks.assign(info.get("marks",[]))
	u.receive_counters(marks)
	host.attached_arms.remove_at(index)
	if not b.place_unit(u,zone,slot):
		host.attached_arms.insert(index,info)
		return
	host.current_ap -= int(info.ap)
	host.current_dp -= int(info.dp)
	host.max_dp -= int(info.dp)
	s.refresh_print_effects()
	if host.is_destroyed(): PrintDuel.M1Units.leave(s,host,s.graveyard[p],null,true)
	PrintDuel.queue_placement_entry(s,u)

## M12-32 可选已经入链的起动，或另一张本回合尚未起动的卡。
static func rewrite_options(s: GameState, p: int) -> Dictionary:
	var opts := {}
	var enemy := 1-p
	for link: Dictionary in s.effect_chain.items:
		var cmd := (link.effect as Callable).get_object() as Command
		if cmd and link.controller == enemy:
			_offer(opts,s,p,cmd.unit.current_target(),cmd.index,cmd.arm,cmd.rewrite_key)
	for u: UnitInstance in s.boards[enemy].face_up_units():
		if u.card_data.card_type == Enums.CardType.VEHICLE and u.card_data.boarding_capacity > 0:
			if not u.effects_suppressed_this_turn and not s.used.has(_mount_key(u)):
				_offer(opts,s,p,u,BOARDING,u.card_data)
		if s.used.has("soul_arm_%d" % enemy): continue
		if u.card_data.has_soul_arm and not u.effects_suppressed_this_turn:
			_offer(opts,s,p,u,-1,u.card_data)
		for i in u.attached_arms.size():
			if not _can_release(s,u,u.attached_arms[i].card): continue
			_offer(opts,s,p,u,i,u.attached_arms[i].card)
	if not opts.is_empty(): opts["不改写"] = func() -> void: pass
	return opts

static func _offer(opts: Dictionary, s: GameState, p: int, u: UnitInstance, index: int, arm: CardData, pending_key: String = "") -> void:
	if index < 0 and (u.immune_to_opponent_battle_spirit_effects() or not u.allows_effect(p,CardDatabase.get_card(VERDANDI))): return
	var key := _key(u,index) if pending_key.is_empty() else pending_key
	if s.used.has(key): return
	var ability := "搭载" if index == BOARDING else ("结界" if index < 0 else "解放")
	var label := "改写%s%s的%s · %s区%d · 造成1点神圣伤害" % ["已起动的" if not pending_key.is_empty() else "",arm.card_name,ability,"攻" if u.current_zone == ATK else "防",u.slot_index+1]
	opts[label] = _rewrite.bind(s,key)

static func _rewrite(s: GameState, key: String) -> void:
	s.used[key] = true
	for link: Dictionary in s.effect_chain.items:
		var cmd := (link.effect as Callable).get_object() as Command
		if cmd and cmd.rewrite_key == key:
			link.label = "现在女神改写 · 对对方玩家造成1点神圣伤害"
