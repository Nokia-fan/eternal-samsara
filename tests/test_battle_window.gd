extends SceneTree

const Responses := preload("res://core/PrintResponse.gd")
const ATK := Enums.ZoneType.ATTACK_ZONE
const DEF := Enums.ZoneType.DEFENSE_ZONE
const PLAYER := Enums.TargetType.PLAYER
const GUARD := Enums.TargetType.DEFENSE_ZONE

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	GameSettings.set_val("auto_pass_empty", false, false)
	CardDatabase.initialize()
	_check_without_attack()
	_check_hand_magic()
	_check_lone_instant()
	_check_attacker_only()
	_check_removal()
	_check_survival()
	_check_bottle_prevention()
	_check_stone_interactions()
	_check_stage()
	_check_new_guard()
	_check_end_replacement()
	_check_multiple_targets()
	print("PASS combat timing, target identity, prevention, delayed destruction and retargeting")
	await _check_ui()
	print("PASS human and AI combat priority, cancellation and response UI")
	quit()

func _card(id: String) -> CardData:
	var card := CardDatabase.get_card(id)
	assert(card != null,id)
	return card

func _state() -> GameState:
	var s := GameState.new()
	s.print_mode = true
	s.current_turn = 3
	s.current_phase = Enums.Phase.ACTION
	for p in 2: s.deck[p] = [_card("M1-04")]
	return s

func _unit(s: GameState,p: int,id: String,slot: int = 0,zone: Enums.ZoneType = ATK) -> UnitInstance:
	var u := UnitInstance.new(_card(id),p,slot,zone)
	assert(s.boards[p].place_unit(u,zone,slot))
	return u

func _action(s: GameState,p: int,id: String) -> Dictionary:
	for action: Dictionary in Responses.activated_effect_options(s,p):
		if action.card.id == id: return action
	return {}

func _queue(s: GameState,p: int,id: String) -> void:
	var action := _action(s,p,id)
	assert(not action.is_empty(),id)
	var label: String = action.options.keys()[0]
	assert(s.queue_chain_effect(p,action.card,"magic",label,action.options[label],true))

func _resolve(s: GameState) -> Dictionary:
	assert(not s.pass_response_priority(s.response_player))
	assert(s.pass_response_priority(s.response_player))
	var follow := PrintDuel.resolve(s.pop_chain_effect().effect)
	assert(PrintDuel.complete_link_options(s).is_empty())
	s.finish_chain_resolution()
	return follow

func _pass_both(s: GameState) -> void:
	assert(s.effect_chain.items.is_empty())
	s.pass_response_priority(s.response_player)
	s.pass_response_priority(s.response_player)
	assert(not s.effect_chain.is_open)

func _check_without_attack() -> void:
	var s := _state()
	var unit := _unit(s,0,"M1-01")
	assert(s.boards[1].place_magic(_card("SP-119"),0))
	s.mana_zone[0] = [3,3,3]
	s.extra_deck[0] = [_card("M10-99"),_card("M10-91")]
	s.start_turn()
	PrintDuel.resolve(s.turn_start_options().values()[0])
	TurnSteps.pass_start(s)
	assert(s.boards[0].magic_slots[0] == _card("M10-91"))
	assert(s.begin_priority_window(0))
	assert(_action(s,0,"M10-91").is_empty())
	assert(not s.pass_response_priority(0))
	assert(_action(s,1,"SP-119").is_empty() and BattleAI.choose_response(s,1,2).is_empty())
	s.pass_response_priority(1)
	assert(s.begin_priority_window(1))
	assert(_action(s,1,"SP-119").is_empty() and unit.current_dp == 3)
	_pass_both(s)
	s.next_turn()
	assert(s.current_phase == Enums.Phase.END and s.has_priority(0))
	assert(not s.pass_response_priority(0))
	assert(_action(s,1,"SP-119").is_empty())
	assert(not s.pass_response_priority(1))
	assert(s.current_phase == Enums.Phase.TURN_START and s.has_priority(1))

func _check_hand_magic() -> void:
	var bottle := _card("SP-119")
	assert(bottle.card_type == Enums.CardType.CONTINUOUS_SPELL and bottle.is_instant)
	var s := _state()
	s.hand[0] = [bottle]
	s.mana_zone[0] = [2,2,6]
	var choices := PrintDuel.player_choices(s,0,bottle,null)
	assert(choices.size() == 1)
	var label: String = choices.keys()[0]
	assert(s.queue_chain_effect(0,bottle,"hand",label,choices[label]))
	assert(s.hand[0].is_empty() and s.boards[0].magic_count() == 0)
	s.mana_zone[0].clear() # 304.1.f 使用时已满足门槛
	_resolve(s)
	assert(s.boards[0].magic_slots[0] == bottle and s.graveyard[0].is_empty())
	assert(PrintDuel.zone_activation_options(s,0,bottle,"field").is_empty())
	for mode: String in ["mana","silence","sea","fourth","legal"]:
		s = _state()
		var attacker := _unit(s,0,"M1-04")
		s.hand[1] = [bottle,bottle]
		s.mana_zone[1] = [2,2,6] if mode != "mana" else [2,0,6]
		if mode == "silence": s.used["silence1"] = true
		if mode == "sea": s.boards[1].sea_replaces_magic = true
		if mode == "fourth":
			for i in 3: assert(s.boards[1].place_magic(_card("M4-92"),i))
			# 复活必须有合法对象，空墓地不能导致额外响应。
			s.response_player = 1
			assert(CardEffectRuntime._magic_abilities(s,1,1,_card("M4-92")).is_empty())
			s.graveyard[1].append(_card("G2-163"))
			assert(not CardEffectRuntime._magic_abilities(s,1,1,_card("M4-92")).is_empty())
			s.response_player = -1
			s.graveyard[1].clear()
		var report := CombatResolver.resolve_combat(s,attacker,PLAYER,0,null,true,true)
		if mode not in ["legal","fourth"]:
			assert(report.success and not report.has("awaiting_response") and s.hand[1].size() == 2)
			continue
		assert(report.awaiting_response and s.has_priority(0))
		s.pass_response_priority(0)
		choices = Responses.options(s,1)[bottle]
		var index := 3 if mode == "fourth" else 0
		assert(choices.size() == 1 and _action(s,1,"SP-119").is_empty())
		assert(s.queue_chain_effect(1,bottle,"hand",choices.keys()[0],choices.values()[0],true))
		assert(s.hand[1] == [bottle] and s.boards[1].magic_count() == index)
		assert(not s.pass_response_priority(0))
		assert(not Responses.options(s,1).has(bottle),"使用中的场上唯一魔法不能再用同名副本")
		assert(s.pass_response_priority(1))
		PrintDuel.resolve(s.pop_chain_effect().effect)
		s.finish_chain_resolution()
		assert(s.has_priority(0) and attacker.current_dp == 2 and s.boards[1].magic_slots[index] == bottle)
		s.pass_response_priority(0)
		_queue(s,1,"SP-119")
		assert(s.boards[1].remove_magic(index) == bottle)
		s.graveyard[1].append(bottle)
		_resolve(s)
		assert(CombatResolver.resume_combat(s).battle_cancelled and s.graveyard[0] == [attacker.card_data])
		assert(s.player_hp[1] == 30 and s.hand[1] == [bottle])

## 503.7.a。只留一种可用瞬间，不能依赖其他战斗专属卡替它打开窗口。
func _check_lone_instant() -> void:
	const L := Enums.Element.LIGHT
	const D := Enums.Element.DARK
	for id: String in ["M6-92","M3-96","S11-C00","S9-111","FH-104","S12-C04","S11-C03","S11-C07"]:
		for p in 2:
			for enough: bool in [false,true]:
				var s := _state()
				var attacker := _unit(s,0,"M1-04")
				var c := _card(id)
				if enough: s.mana_zone[p] = [D,D,D,L,L,L]
				s.hand[p] = [c]
				if id == "S9-111": s.hand[p].append_array([_card("S11-C07"),_card("M8-100")])
				if id == "FH-104":
					var angel := _unit(s,p,"M2-54",1)
					s.used["cruel:%d" % angel.get_instance_id()] = true
				var original := s.hand[p].duplicate()
				var report := CombatResolver.resolve_combat(s,attacker,PLAYER,0,null,false,true)
				var should_open := enough and id != "S11-C07"
				assert(report.success and report.get("awaiting_response",false) == should_open,"%s P%d mana=%s" % [id,p,enough])
				assert(s.hand[p] == original and s.effect_chain.items.is_empty())
				if should_open:
					assert(s.has_priority(0) and s.effect_chain.consecutive_passes == 0 and s.player_hp[1] == 30)
					if p == 1: s.pass_response_priority(0)
					assert(Responses.options(s,p).has(c),id)
					if p == 0: s.pass_response_priority(0)
					s.pass_response_priority(1)
					assert(CombatResolver.resume_combat(s).success)
				assert(s.pending_combat.is_empty() and not s.effect_chain.is_open and s.response_player == -1)
				assert(attacker.attacks_performed_this_turn == 1 and s.current_phase == Enums.Phase.ACTION)

	# 足额也可能没有合法选择。保留已有攻击、法力、对方手牌及交战后的正常优先权。
	for id: String in ["S9-111","FH-104","M6-92","M3-96","S12-C04"]:
		var s := _state()
		var attacker := _unit(s,0,"M1-04")
		s.mana_zone[1] = [L,L,L,D,D,D]
		s.hand[1] = [_card(id)]
		if id == "M6-92": s.boards[1].sea_replaces_magic = true
		if id in ["S9-111","M3-96"]: s.used["silence1"] = true
		if id == "S12-C04": s.used["spirit1"] = true
		var report := CombatResolver.resolve_combat(s,attacker,PLAYER,0,null,false,true)
		assert(report.success and not report.has("awaiting_response"),id)
		assert(s.hand[1] == [_card(id)] and s.mana_zone[1].size() == 6 and s.has_priority(0))
		assert(s.response_player == -1 and not s.effect_chain.is_open and s.pending_combat.is_empty())

func _check_attacker_only() -> void:
	var s := _state()
	var bystander := _unit(s,0,"M1-01")
	var attacker := _unit(s,0,"M1-04",1)
	var defender := _unit(s,1,"M1-04",0,DEF)
	assert(s.boards[1].place_magic(_card("SP-119"),0))
	assert(s.boards[0].place_magic(_card("SP-119"),0))
	assert(not CombatResolver.resolve_combat(s,attacker,PLAYER,0,null,true,true).success)
	assert(s.pending_combat.is_empty() and s.current_phase == Enums.Phase.ACTION)
	var report := CombatResolver.resolve_combat(s,attacker,GUARD,0,null,true,true)
	assert(report.awaiting_response and s.has_priority(0) and s.pending_combat.defender == defender)
	assert(_action(s,0,"SP-119").is_empty())
	assert(not s.pass_response_priority(0))
	var actions := _action(s,1,"SP-119")
	assert(actions.options.size() == 1 and attacker.card_data.card_name in actions.options.keys()[0])
	_queue(s,1,"SP-119")
	assert(not CombatResolver.resume_combat(s).success)
	assert(_resolve(s).is_empty())
	report = CombatResolver.resume_combat(s)
	assert(report.battle_cancelled and s.pending_combat.is_empty() and s.current_phase == Enums.Phase.ACTION)
	assert(attacker.attacks_performed_this_turn == 1 and not attacker.can_attack())
	assert(s.graveyard[0] == [attacker.card_data] and bystander.current_dp == 3 and defender.current_dp == 2)
	assert(not CombatResolver.resume_combat(s).success)
	# 本回合已起动过，第二次攻击不再弹出二气瓶。
	report = CombatResolver.resolve_combat(s,bystander,GUARD,0,null,true,true)
	assert(not report.has("awaiting_response") and report.success)
	for id: String in ["M1-28","SP-21"]:
		s = _state()
		var ineligible := _unit(s,0,id)
		assert(s.boards[1].place_magic(_card("SP-119"),0))
		report = CombatResolver.resolve_combat(s,ineligible,PLAYER,0,null,true,true)
		assert(report.success and s.pending_combat.is_empty(),"载具或免疫六费以下魔法的战魂不能成为二气瓶对象")
	# L294。迪亚波罗只免疫对方的魔法。二气瓶明示效果归属攻击方。
	s = _state()
	var demon := _unit(s,0,"S12-C09")
	assert(s.boards[1].place_magic(_card("SP-119"),0))
	assert(not demon.allows_effect(1,_card("M1-112")))
	assert(CombatResolver.resolve_combat(s,demon,PLAYER,0,null,true,true).awaiting_response)
	assert(not s.pass_response_priority(0))
	_queue(s,1,"SP-119")
	assert(_resolve(s).is_empty())
	assert(demon.current_dp == demon.max_dp-3 and demon.effects_suppressed_this_turn)
	assert(s.used.has("destroy_at_end_%d" % demon.get_instance_id()))
	_pass_both(s)
	assert(CombatResolver.resume_combat(s).success)

func _check_removal() -> void:
	var s := _state()
	var old := _unit(s,0,"M1-01")
	assert(s.boards[1].place_magic(_card("SP-119"),0))
	assert(CombatResolver.resolve_combat(s,old,PLAYER,0,null,true,true).awaiting_response)
	s.pass_response_priority(0)
	_queue(s,1,"SP-119")
	assert(s.leave_field(old,s.hand[0]))
	var replacement := _unit(s,0,"M1-01")
	_resolve(s)
	assert(CombatResolver.resume_combat(s).battle_cancelled)
	assert(replacement.current_dp == 3 and replacement.can_attack() and s.player_hp[1] == 30)
	assert(not s.used.has("destroy_at_end_%d" % old.get_instance_id()) and s.graveyard[0].is_empty())

func _check_bottle_prevention() -> void:
	for prevent: bool in [true,false]:
		var s := _state()
		var attacker := _unit(s,0,"M8-37")
		assert(s.boards[1].place_magic(_card("SP-119"),0))
		assert(CombatResolver.resolve_combat(s,attacker,PLAYER,0,null,true,true).awaiting_response)
		s.pass_response_priority(0)
		_queue(s,1,"SP-119")
		_resolve(s)
		var mark := "destroy_at_end_%d" % attacker.get_instance_id()
		assert(not attacker.effects_suppressed_this_turn and not s.used.has(mark))
		var options := PrintDuel.leave_trigger_options(s)
		assert(options.size() == 2)
		for label: String in options:
			if label.begins_with("程咬金" if prevent else "不发动"):
				PrintDuel.resolve(options[label])
				break
		assert(s.pending_leave_triggers.is_empty() and attacker.current_dp == (4 if prevent else 1))
		assert(attacker.effects_suppressed_this_turn != prevent and s.used.has(mark) != prevent)

func _check_survival() -> void:
	for id: String in ["M1-20","M1-45","M1-71"]:
		var s := _state()
		var attacker := _unit(s,0,id)
		var initial := attacker.current_dp
		assert(s.boards[1].place_magic(_card("SP-119"),0))
		assert(CombatResolver.resolve_combat(s,attacker,PLAYER,0,null,true,true).awaiting_response)
		s.pass_response_priority(0)
		_queue(s,1,"SP-119")
		_resolve(s)
		var received := id == "M1-20"
		assert(attacker.effects_suppressed_this_turn == received and s.used.has("destroy_at_end_%d" % attacker.get_instance_id()) == received)
		assert(attacker.current_dp == initial - (3 if received else 0))
		assert(s.has_priority(0))
		_pass_both(s)
		var report := CombatResolver.resume_combat(s)
		assert(report.success and s.player_hp[1] == 30 - attacker.current_ap and attacker.attacks_performed_this_turn == 1)
		TurnSteps.end_turn(s)
		assert(not s.used.has("destroy_at_end_%d" % attacker.get_instance_id()) and s.graveyard[0].has(attacker.card_data) == received)
		assert((s.boards[0].attack_slots[0] == null) == received)

func _check_stone_interactions() -> void:
	var s := _state()
	var attacker := _unit(s,0,"M1-01")
	assert(s.boards[1].place_magic(_card("SP-119"),0))
	s.add_stone(1,_card("FH-60"))
	assert(CombatResolver.resolve_combat(s,attacker,PLAYER,0,null,true,true).awaiting_response)
	s.pass_response_priority(0)
	var mine := _action(s,1,"FH-60")
	assert(not mine.is_empty() and not _action(s,1,"SP-119").is_empty())
	_queue(s,1,"SP-119")
	s.pass_response_priority(0)
	assert(s.queue_chain_effect(1,mine.card,"mana","地雷",mine.options.values()[0],true))
	assert(not s.pass_response_priority(0) and s.pass_response_priority(1))
	PrintDuel.resolve(s.pop_chain_effect().effect)
	assert(attacker.current_dp == 1 and s.removed[1] == [mine.card] and s.graveyard[1].is_empty())
	PrintDuel.resolve(s.pop_chain_effect().effect)
	s.finish_chain_resolution()
	assert(CombatResolver.resume_combat(s).battle_cancelled)
	assert(s.player_hp[1] == 30 and s.graveyard[0] == [attacker.card_data])
	assert(s.battle_attacker == null and s.battle_defender == null)

	# 精灵树转移伤害。原对象没有受伤，不能失去效果或在回合末被破坏。
	s = _state()
	attacker = _unit(s,0,"M1-44")
	var other := _unit(s,0,"M1-07",1)
	var before := attacker.current_dp
	s.add_stone(0,_card("KS-40"))
	var options := PrintDuel.stone_options(s,0,0)
	assert(not options.is_empty())
	PrintDuel.resolve(options.values()[0])
	assert(s.damage_transfers.get(attacker) == other)
	assert(s.boards[1].place_magic(_card("SP-119"),0))
	assert(CombatResolver.resolve_combat(s,attacker,PLAYER,0,null,true,true).awaiting_response)
	s.pass_response_priority(0)
	_queue(s,1,"SP-119")
	_resolve(s)
	assert(attacker.current_dp == before and not attacker.effects_suppressed_this_turn)
	assert(s.graveyard[0].has(other.card_data) and not s.damage_transfers.has(attacker))
	_pass_both(s)
	assert(CombatResolver.resume_combat(s).success)
	TurnSteps.end_turn(s)
	assert(s.boards[0].attack_slots[0] == attacker)

func _check_stage() -> void:
	for is_attacking in [false,true]:
		var s := _state()
		var p := 0 if is_attacking else 1
		s.mana_zone[p] = [3,3,6]
		var attacker := _unit(s,0,"M12-48" if is_attacking else "M1-04")
		var defender := _unit(s,1,"M1-04" if is_attacking else "M12-48",0,DEF)
		assert(s.boards[p].place_magic(_card("M10-91"),0))
		var report := CombatResolver.resolve_combat(s,attacker,GUARD,0,null,true,true)
		assert(report.awaiting_response)
		if p == 1: s.pass_response_priority(0)
		_queue(s,p,"M10-91")
		s.mana_zone[p].clear()
		_resolve(s)
		assert(s.graveyard[1-p] == [_card("M1-04")] and s.graveyard[p].is_empty())
		if is_attacking:
			assert(not s.effect_chain.is_open,"原目标离场后先重选，不向失效的交战继续响应")
			report = CombatResolver.resume_combat(s)
			assert(report.retarget.size() == 1 and report.retarget.has("对方玩家"))
			report = PrintDuel.resolve(report.retarget["对方玩家"])
			assert(report.success and s.player_hp[1] == 30-attacker.current_ap)
		else:
			assert(CombatResolver.resume_combat(s).battle_cancelled and not defender.is_destroyed())
		assert(attacker.attacks_performed_this_turn == 1 and s.current_phase == Enums.Phase.ACTION)

func _check_new_guard() -> void:
	var s := _state()
	var attacker := _unit(s,0,"FH-115")
	var initial := attacker.current_ap
	var flash := _card("M1-04")
	s.mana_zone[1] = [0,0,0]
	s.hand[1] = [flash]
	assert(s.boards[1].place_magic(_card("SP-119"),0))
	assert(CombatResolver.resolve_combat(s,attacker,PLAYER,0,null,true,true).awaiting_response)
	assert(attacker.current_ap == initial + 2)
	s.pass_response_priority(0)
	var label := "防守区 1"
	assert(s.queue_chain_effect(1,flash,"hand",label,Responses.options(s,1)[flash][label],true))
	_resolve(s)
	var report := CombatResolver.resume_combat(s)
	assert(report.retarget.size() == 1 and not report.retarget.has("对方玩家"))
	report = PrintDuel.resolve(report.retarget.values()[0])
	assert(report.awaiting_response and attacker.current_ap == initial + 2,"改选不重复触发攻击加成")
	_pass_both(s)
	report = CombatResolver.resume_combat(s)
	assert(report.success and attacker.attacks_performed_this_turn == 1)
	# 尘世巨蟒带突袭。攻击力 7 打到防御力 2 的护卫，只有 5 点溢出给玩家。
	assert(report.target_type == "UNIT" and report.defender.card_data == flash)
	assert(report.piercing_damage_dealt == 5 and s.player_hp[1] == 25 and s.graveyard[1] == [flash])

func _check_end_replacement() -> void:
	var s := _state()
	var attacker := _unit(s,0,"M1-20")
	assert(s.boards[1].place_magic(_card("SP-119"),0))
	assert(CombatResolver.resolve_combat(s,attacker,PLAYER,0,null,true,true).awaiting_response)
	s.pass_response_priority(0)
	_queue(s,1,"SP-119")
	_resolve(s)
	_pass_both(s)
	assert(CombatResolver.resume_combat(s).success and s.used.has("destroy_at_end_%d" % attacker.get_instance_id()))
	assert(s.leave_field(attacker,s.hand[0]))
	var replacement := _unit(s,0,"M1-20")
	TurnSteps.end_turn(s)
	assert(s.boards[0].attack_slots[0] == replacement and s.graveyard[0].is_empty())
	assert(not s.used.has("destroy_at_end_%d" % attacker.get_instance_id()))

func _check_multiple_targets() -> void:
	var s := _state()
	var a := _unit(s,0,"M1-01")
	var b := _unit(s,0,"M1-04",1)
	assert(s.boards[0].place_magic(_card("GT-125"),0))
	assert(s.begin_priority_window(0))
	_queue(s,0,"GT-125")
	var follow := _resolve(s)
	assert(follow.size() == 2)
	PrintDuel.resolve(follow.values()[1])
	assert(a.current_ap == 3 and b.current_ap == 4 and b.current_dp == 3)
	assert(_action(s,0,"GT-125").is_empty())

func _click(arena: DuelArena,text: String) -> void:
	await process_frame
	await process_frame
	for button: Button in arena.find_children("*","Button",true,false):
		if not button.is_visible_in_tree() or (text not in button.text and text != button.tooltip_text): continue
		for scroll: ScrollContainer in arena.find_children("*","ScrollContainer",true,false):
			if scroll.is_ancestor_of(button):
				scroll.ensure_control_visible(button)
				await process_frame
		var pos := button.get_global_rect().get_center()
		assert(root.get_visible_rect().has_point(pos),text)
		for pressed in [true,false]:
			var event := InputEventMouseButton.new()
			event.position = pos
			event.button_index = MOUSE_BUTTON_LEFT
			event.pressed = pressed
			root.push_input(event,true)
		await process_frame
		await process_frame
		return
	assert(false,"Missing button "+text)

func _check_ui() -> void:
	set_meta("auto_rival",true)
	set_meta("difficulty",1)
	var arena := load("res://scenes/DuelArena.tscn").instantiate() as DuelArena
	root.add_child(arena)
	TurnSteps.keep_opening(arena)
	arena._refresh_ui()
	await process_frame
	for mode: String in ["field","hand","ai_field","ai_hand"]:
		var ai := mode.begins_with("ai")
		arena.ai_opponent_toggle.button_pressed = ai
		var s := _state()
		arena.game_state = s
		var attacker := _unit(s,0,"M1-01")
		var bottle := _card("SP-119")
		if mode.ends_with("hand"):
			s.hand[1] = [bottle]
			s.mana_zone[1] = [2,2,6]
		else:
			assert(s.boards[1].place_magic(bottle,0))
		arena._refresh_ui()
		arena.selected_attacker_slot = arena.p0_atk_slots[0]
		arena._on_direct_attack_pressed()
		assert(arena.has_node("CombatBlocker") and s.pending_combat.get("stage") == "before")
		var cancelled_once := false
		for step in 24:
			if s.pending_combat.is_empty(): break
			var player := s.response_player
			assert(player >= 0)
			if player == 1 and not ai and s.pending_combat.get("stage") != "before" and Responses.options(s,1).has(bottle):
				await _click(arena,"阴阳二气瓶")
				await _click(arena,"部署阴阳二气瓶 · 魔法区")
			elif player == 1 and not ai and not _action(s,1,"SP-119").is_empty():
				if not cancelled_once:
					await _click(arena,"阴阳二气瓶")
					await _click(arena,"放弃")
					assert(s.has_priority(1) and s.effect_chain.items.is_empty())
					cancelled_once = true
				await _click(arena,"阴阳二气瓶")
				await _click(arena,"对方攻击中的战魂")
			else:
				await _click(arena,"让过优先权")
		assert(s.current_phase == Enums.Phase.ACTION and not arena.response_window_running)
		assert(attacker.is_destroyed() and s.player_hp[1] == 30 and not arena.has_node("CombatBlocker"))
	await _check_ai_attack(arena)
	arena.queue_free()
	await process_frame

func _check_ai_attack(arena: DuelArena) -> void:
	arena.ai_opponent_toggle.button_pressed = true
	var s := _state()
	s.active_player_id = 1
	arena.game_state = s
	var attacker := _unit(s,1,"M1-01")
	assert(s.boards[0].place_magic(_card("SP-119"),0))
	arena._run_ai_turn(1)
	var answered := false
	var checked_before := false
	for frame in 900:
		if not arena.ai_busy: break
		await process_frame
		var panel := arena.get_node_or_null("InstantResponse") as Control
		if not panel or not panel.visible or not s.has_priority(0): continue
		if s.pending_combat.get("stage") == "before":
			assert(_action(s,0,"SP-119").is_empty(),"AI 即将攻击时仍未宣言")
			checked_before = true
		if not answered and not _action(s,0,"SP-119").is_empty():
			assert(checked_before and s.pending_combat.attacker == attacker)
			await _click(arena,"阴阳二气瓶")
			await _click(arena,"对方攻击中的战魂")
			answered = true
		else:
			await _click(arena,"让过优先权")
	await process_frame
	assert(checked_before and answered and not arena.ai_busy and not arena.has_node("AITurnBlocker"))
	assert(s.active_player_id == 0 and s.current_phase == Enums.Phase.ACTION and s.player_hp[0] == 30)
	assert(s.graveyard[1] == [attacker.card_data] and not arena.has_node("CombatBlocker"))
