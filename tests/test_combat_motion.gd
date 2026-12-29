extends "res://tests/test_feedback_ui.gd"

func run() -> void:
	CardDatabase.initialize()
	GameSettings.set_val("auto_pass_empty",false,false)
	GameSettings.set_val("reduce_motion",false,false)
	GameSettings.set_val("anim_speed",1.0,false)
	GameSettings.set_val("duel_full_cards",OS.get_environment("EW_MOTION_FULL_CARDS") == "1",false)
	arena = load("res://scenes/DuelArena.tscn").instantiate()
	root.add_child(arena)
	await frame()
	arena._close_opening_panel()
	await _exercise(false,false)
	await _exercise(true,false)
	await _exercise(true,true)
	arena.queue_free()
	await frame()
	print("PASS combat motion · unit target, direct damage, return and reduced motion")
	quit()

func _exercise(direct: bool,reduced: bool) -> void:
	var s := set_state()
	s.hand[1] = [card("M1-04")]
	s.mana_zone[1] = [Enums.Element.FIRE,Enums.Element.FIRE]
	GameSettings.set_val("reduce_motion",reduced,false)
	var u := UnitInstance.new(card("M1-07"),0,1,ATK)
	assert(s.boards[0].place_unit(u,ATK,1))
	var defender: UnitInstance
	if not direct:
		defender = UnitInstance.new(card("M1-18"),1,1,DEF)
		assert(s.boards[1].place_unit(defender,DEF,1))
	var defense_before := defender.current_dp if defender else 0
	arena._refresh_ui()
	await create_timer(0.55).timeout
	var source: BoardSlot = arena.p0_atk_slots[1]
	if not direct and bool(GameSettings.get_val("duel_full_cards",false)):
		assert(is_zero_approx(source.art.rotation) and is_equal_approx(arena.p1_def_slots[1].art.rotation,PI * 0.5))
	var base_rect := source.get_global_rect()
	arena._resolve_player_attack(source,Enums.TargetType.PLAYER if direct else Enums.TargetType.DEFENSE_ZONE,-1 if direct else 1)
	for stage: String in ["before","first","second"]:
		for p in 2:
			assert(not s.pending_combat.is_empty() and s.pending_combat.get("stage","second") == stage)
			assert(s.player_hp[1] == 30 and u.attacks_performed_this_turn == 0)
			var panel := arena.get_node("InstantResponse")
			assert(s.has_priority(p) and panel.is_visible_in_tree())
			var pass_button := button(panel,"让过优先权")
			if stage == "second" and p == 1:
				# 结算开启动画后，在渲染器占用的帧之前抓取真正的补间。
				pass_button.pressed.emit()
			else:
				await press(pass_button)
	assert(u.attacks_performed_this_turn == 1)
	assert(s.player_hp[1] == (26 if direct else 30))
	if defender: assert(defender.current_dp < defense_before)
	var motion := arena.find_child("CombatFeedback",false,false)
	assert(motion and motion.has_method("_sample"), "V2 motion unavailable")
	var label: Label = motion.get("_hit")
	var charge: Node2D = motion.get("attacker")
	var timeline: Tween = motion.get("timeline")
	assert(timeline != null and timeline.is_running())
	timeline.pause()
	if reduced:
		assert(charge == null and label.visible)
	elif DisplayServer.get_name() != "headless":
		assert(is_instance_valid(charge))
	var origin: Vector2 = motion.get("origin")
	if not reduced:
		# 命中闪光即将消失时要能绘制，不能提交退化的菱形。
		motion.set("_age",0.149999)
		motion.queue_redraw()
		await frame()
	var furthest := 0.0
	var saw_impact := label.visible
	var saw_return := false
	# 以固定间隔推进真实补间。软件渲染偶尔跨过整个冲刺，不应漏掉接触和归位。
	for _sample in 120:
		var running := timeline.custom_step(0.01)
		saw_impact = saw_impact or label.visible
		if is_instance_valid(charge):
			var distance := charge.position.distance_to(origin)
			furthest = maxf(furthest,distance)
			if saw_impact and distance < 12.0: saw_return = true
		if not running: break
	if is_instance_valid(charge):
		assert(furthest > 45.0 and saw_return,"%s · 冲刺最大距离 %.1f，归位 %s" % ["直击" if direct else "战位",furthest,saw_return])
	assert(saw_impact and motion.is_queued_for_deletion())
	await frame()
	assert(source.get_global_rect().is_equal_approx(base_rect))
	assert(source.art.self_modulate.a == 1.0)
	assert(not is_instance_valid(motion))
