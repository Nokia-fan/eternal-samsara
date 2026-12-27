extends "res://tests/test_feedback_ui.gd"

## 爆锤力士、空载鱼雷虎鲨、搭载深渊水手的鱼雷虎鲨。
const TYPES := ["M1-07","M1-23","载客"]

func actor(s: GameState, p: int, id: String, zone: Enums.ZoneType) -> UnitInstance:
	s.active_player_id = p
	var u := UnitInstance.new(card("M1-23" if id == "载客" else id),p,0,zone)
	u.entered_turn = 1
	assert(s.boards[p].place_unit(u,zone,0))
	if id == "载客":
		var rider := UnitInstance.new(card("M1-27"),p,2,ATK)
		assert(s.boards[p].place_unit(rider,ATK,2))
		var opts := PrintDuel.activation_options(s,u)
		for label: String in opts:
			if "搭载战魂" in label: PrintDuel.resolve(opts[label])
		assert(u.mounted_spirits == [card("M1-27")] and s.boards[p].attack_slots[2] == null)
		assert(not s.move_unit(rider,DEF,2))
	return u

func ready(p: int) -> GameState:
	var s := set_state()
	s.current_turn = 5+p
	s.active_player_id = p
	return s

func from_row(s: GameState,p: int,z: Enums.ZoneType) -> Array:
	return s.boards[p].attack_slots if z == ATK else s.boards[p].defense_slots

func run() -> void:
	GameSettings.set_val("auto_pass_empty", false, false)
	CardDatabase.initialize()
	arena = load("res://scenes/DuelArena.tscn").instantiate()
	root.add_child(arena)
	TurnSteps.keep_opening(arena)
	await frame()
	_rules()
	_movement_restrictions()
	await _trigger()
	var n := 0
	for p in 2:
		for id: String in TYPES:
			for z: Enums.ZoneType in [ATK,DEF]:
				var dest := DEF if z == ATK else ATK
				var s := ready(p)
				var u := actor(s,p,id,z)
				var a := u.current_ap
				var d := u.current_dp
				assert(not s.move_unit(u,z,1))
				assert(not s.move_unit(u,dest,3))
				var block := UnitInstance.new(card("M1-07"),p,1,dest)
				assert(s.boards[p].place_unit(block,dest,1))
				assert(not s.move_unit(u,dest,1))
				var k := actor(s,1-p,"M1-25",ATK)
				var opts := PrintDuel.activation_options(s,k)
				var label := "移动对方 %s · %s1 → %s3" % [u.card_data.card_name, "攻" if z==ATK else "防","防" if z==ATK else "攻"]
				assert(opts.has(label),str(opts.keys()))
				PrintDuel.resolve(opts[label])
				assert(from_row(s,p,z)[0] == null and from_row(s,p,dest)[2] == u and u.current_zone == dest and u.slot_index == 2)
				assert(u.current_ap == a and u.current_dp == d and u.entered_turn == 1 and from_row(s,p,dest)[1] == block)
				assert(id != "载客" or u.mounted_spirits == [card("M1-27")])
				assert(u.last_move_turn != s.current_turn)
				n += 1
	print("EFFECT success ",n,"/12 incl mounted passengers both directions + both players")
	for p in 2:
		for id: String in TYPES:
			for zone: Enums.ZoneType in [ATK,DEF]:
				for how: String in ["click","touch","mouse_drag","touch_drag"]:
					await _ui_move(p,id,zone,how)
	print("PASS 48 manual moves, both players and directions, mouse and touch")
	var s := ready(0)
	var t := actor(s,1,"载客",DEF)
	actor(s,0,"M1-25",ATK)
	arena._clear_attack_selection_for_effect()
	arena._hide_inspector()
	arena._refresh_ui()
	await frame()
	await press(arena.p0_atk_slots[0])
	await press(button(arena.activation_panel,"移动对方"),true)
	await both_pass()
	assert(t.current_zone == ATK and t.mounted_spirits == [card("M1-27")])
	print("PASS UI Kraken after both passes ",t.current_zone," ",t.mounted_spirits[0].card_name)
	arena.queue_free()
	await frame()
	quit()

func _rules() -> void:
	for p in 2:
		var s := ready(p)
		var u := actor(s,p,"M1-07",ATK)
		var fresh := UnitInstance.new(card("M1-23"),p,2,ATK)
		assert(s.boards[p].place_unit(fresh,ATK,2) and fresh.entered_turn == s.current_turn)
		assert(not s.move_voluntarily(p,fresh,DEF,1))
		assert(not s.move_voluntarily(1-p,u,DEF,1))
		assert(not s.move_voluntarily(p,u,ATK,1))
		assert(not s.move_voluntarily(p,u,DEF,3))
		assert(not s.move_voluntarily(p,u,Enums.ZoneType.MAGIC_ZONE,1))
		for phase: Enums.Phase in [Enums.Phase.TURN_START,Enums.Phase.COMBAT_SUB,Enums.Phase.END,Enums.Phase.HAND_ADJUST]:
			s.current_phase = phase
			assert(not s.move_voluntarily(p,u,DEF,1))
		s.current_phase = Enums.Phase.ACTION
		s.active_player_id = 1-p
		assert(not s.move_voluntarily(p,u,DEF,1))
		s.active_player_id = p
		assert(s.begin_priority_window(p))
		assert(not s.move_voluntarily(p,u,DEF,1))
		s.effect_chain.finish()
		s.response_player = -1
		u.face_down = true
		assert(not s.move_voluntarily(p,u,DEF,1))
		u.face_down = false
		var other := actor(s,p,"M1-23",DEF)
		assert(not s.move_voluntarily(p,u,DEF,0))
		u.current_dp -= 1
		var dp := u.current_dp
		assert(s.move_voluntarily(p,u,DEF,1))
		assert(u.current_dp == dp and not u.has_attacked_this_turn and u.entered_turn == 1)
		assert(not s.move_voluntarily(p,u,ATK,1))
		assert(s.move_voluntarily(p,other,ATK,0))
		assert(s.move_unit(u,ATK,1) and not s.move_voluntarily(p,u,DEF,0))
		s.current_turn += 2
		assert(s.move_voluntarily(p,u,DEF,0))
		assert(s.move_unit(fresh,DEF,2))
		assert(s.move_voluntarily(p,fresh,ATK,2))
		assert(s.pending_leave_triggers.is_empty() and not s.effect_chain.is_open and s.has_priority(p))
		s = ready(p)
		u = actor(s,p,"M1-07",ATK)
		u.temporary_max_attacks_per_turn = 2
		var report := CombatResolver.resolve_combat(s,u,Enums.TargetType.PLAYER,0)
		assert(report.success and u.can_attack() and not s.move_voluntarily(p,u,DEF,0))
		s = ready(p)
		# 603.2.d 攻击宣言成立后，即使被效果移至防守区而中止也不能主动移回。
		u = actor(s,p,"M1-04",ATK)
		assert(s.boards[1-p].place_magic(card("SP-119"),0))
		report = CombatResolver.resolve_combat(s,u,Enums.TargetType.PLAYER,0,null,true,true)
		assert(report.awaiting_response)
		assert(s.move_unit(u,DEF,1))
		assert(not s.pass_response_priority(p))
		s.pass_response_priority(1-p)
		assert(CombatResolver.resume_combat(s).battle_cancelled)
		assert(u.attacks_performed_this_turn == 1 and not s.move_voluntarily(p,u,ATK,0))
		s = ready(p)
		u = actor(s,p,"M11-14",ATK)
		assert(not s.move_voluntarily(p,u,DEF,1))
		u = actor(s,p,"M1-20",DEF)
		assert(s.move_voluntarily(p,u,ATK,1)) # 免疫对方战魂效果不妨碍主动换区。
	print("PASS movement timing, independent once per instance, effect movement and attack limits")

func _movement_restrictions() -> void:
	for p in 2:
		var s := ready(p)
		var baal := actor(s,1-p,"M12-44",ATK)
		var survivor := actor(s,p,"M1-07",ATK)
		var victim := actor(s,p,"M1-07",DEF)
		s.mana_zone[1-p] = [Enums.Element.DARK,Enums.Element.DARK]
		var choices := preload("res://core/FantasyEntry.gd").entry_options(s,baal)
		assert(choices.size() == 3) # 两个同名目标和「不发动」。
		for label: String in choices:
			if "防1" in label: PrintDuel.resolve(choices[label])
		var board := s.boards[p]
		assert(victim.card_data in s.graveyard[p] and not board.allows_unit(victim.card_data))
		assert(s.voluntary_move_error(p,survivor,DEF,0).is_empty())
		assert(s.move_voluntarily(p,survivor,DEF,0))
		assert(s.move_unit(survivor,ATK,1) and survivor.entered_turn == 1)
		assert(not board.place_unit(UnitInstance.new(victim.card_data,p,0,DEF),DEF,0))
		assert(board.attack_slots[1] == survivor and board.defense_slots[0] == null)

		s = ready(p)
		var bird := actor(s,1-p,"DF-12",ATK)
		var target := actor(s,p,"M1-07",ATK)
		var carrier := actor(s,p,"M1-23",DEF)
		var foe := s.boards[1-p]
		assert(foe.place_magic(card("DF-85"),0))
		assert(not s.voluntary_move_error(p,target,DEF,1).is_empty())
		assert(not s.move_voluntarily(p,target,DEF,1) and not s.move_unit(target,DEF,1))
		assert(s.blocks_effect_move(target,p) and s.blocks_effect_move(target,1-p))
		assert(s.move_voluntarily(p,carrier,ATK,1))
		bird.face_down = true
		assert(s.voluntary_move_error(p,target,DEF,1).is_empty())
		bird.face_down = false
		target.temporary_magic_resist = 1
		assert(s.voluntary_move_error(p,target,DEF,1).is_empty())
		target.temporary_magic_resist = 0
		foe.remove_magic(0)
		assert(s.move_voluntarily(p,target,DEF,1))
	print("PASS in-play movement under Baal and Wind Pressure for both sides")

func _trigger() -> void:
	var s := ready(0)
	var u := actor(s,0,"M1-59",DEF)
	var dp := u.current_dp
	arena._refresh_ui()
	await frame()
	await press(arena.p0_def_slots[0])
	await press(arena.p0_atk_slots[1])
	assert(u.current_zone == ATK and s.pending_leave_triggers.size() == 1)
	assert(not s.effect_chain.is_open and not arena.response_window_running)
	await press(button(arena,"迷途悍将本回合"))
	assert(u.current_dp == dp+3 and s.pending_leave_triggers.is_empty())
	await press(arena.p0_atk_slots[1])
	assert(arena.p0_def_slots[0].title_label.text != "可移动")
	await press(arena.p0_def_slots[0])
	assert(u.current_zone == ATK and u.current_dp == dp+3)
	print("PASS moving 乌云 immediately offers its zone trigger exactly once")

func _ui_move(p: int, id: String, z: Enums.ZoneType, how: String) -> void:
	var s := ready(p)
	var u := actor(s,p,id,z)
	arena._clear_attack_selection_for_effect()
	arena._refresh_ui()
	await frame()
	var attack: Array = arena.p0_atk_slots if p == 0 else arena.p1_atk_slots
	var defense: Array = arena.p0_def_slots if p == 0 else arena.p1_def_slots
	var src: BoardSlot = (attack if z==ATK else defense)[0]
	var dst: BoardSlot = (defense if z==ATK else attack)[1]
	assert(src.occupying_unit == u and dst.occupying_unit == null)
	if how in ["click","touch"]:
		await press(src,how=="touch")
		assert(arena.selected_attacker_slot == (src if p == 0 else null) and dst.title_label.text == "可移动",how+id)
		await press(dst,how=="touch")
	else:
		await drag_slot(src,dst,how=="touch_drag")
	assert(u.current_zone != z and dst.occupying_unit == u and src.occupying_unit == null,how+id)
	assert(u.slot_index == 1 and u.last_move_turn == s.current_turn and u.entered_turn == 1)
	assert(not s.spirit_used(p) and u.attacks_performed_this_turn == 0)
	assert(not s.effect_chain.is_open and not arena.response_window_running and s.has_priority(p))
	assert(id != "载客" or u.mounted_spirits == [card("M1-27")])

func drag_slot(src: BoardSlot,dst: BoardSlot,touch: bool) -> void:
	var origin := src.get_global_rect().get_center()
	var end := dst.get_global_rect().get_center()
	if touch:
		var down := InputEventScreenTouch.new()
		down.index = 1
		down.pressed = true
		down.position = origin
		root.push_input(down,true)
		await process_frame
		var step := InputEventScreenDrag.new()
		step.position = end
		step.index = 1
		root.push_input(step,true)
		await process_frame
		assert(arena.attack_drag_started)
		var up := InputEventScreenTouch.new()
		up.index = 1
		up.position = end
		root.push_input(up,true)
	else:
		var down := InputEventMouseButton.new()
		down.button_index = MOUSE_BUTTON_LEFT
		down.pressed = true
		down.position = origin
		root.push_input(down,true)
		await process_frame
		var step := InputEventMouseMotion.new()
		step.position = end
		step.button_mask = MOUSE_BUTTON_MASK_LEFT
		root.push_input(step,true)
		await process_frame
		assert(arena.attack_drag_started)
		var up := InputEventMouseButton.new()
		up.button_index = MOUSE_BUTTON_LEFT
		up.position = end
		root.push_input(up,true)
	await frame()
