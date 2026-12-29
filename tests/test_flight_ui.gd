extends "res://tests/test_feedback_ui.gd"

const Match := preload("res://tools/wheel/engine/Match.gd")

func run() -> void:
	CardDatabase.initialize()
	GameSettings.set_val("auto_pass_empty",true,false)
	arena = load("res://scenes/DuelArena.tscn").instantiate()
	root.add_child(arena)
	await frame()
	arena._close_opening_panel()
	for p in 2:
		_server(p)
		_ai(p)
	for flying: bool in [false,true]:
		var s := set_state()
		_field(s,0,flying)
		arena._refresh_ui()
		await frame()
		await press(arena.p0_atk_slots[0],true)
		arena._update_guard_highlights()
		assert(arena.btn_direct_attack.visible == flying)
		assert(arena._hero_target_btn.disabled != flying)
		assert(arena.p1_atk_slots[0].status_label.text == "护卫保护中")
		if flying:
			await press(arena._hero_target_btn,true)
			await frame()
			assert(s.pending_combat.get("stage") == "before")
			for i in 6: await pass_priority(s.response_player)
			assert(s.player_hp[1] == 28)
	arena.queue_free()
	await frame()
	print("PASS 飞翔越护卫直击玩家 · 双席裁判、AI 与触屏")
	quit()

func _field(s: GameState,p: int,flying: bool) -> void:
	s.current_turn = 3
	s.print_mode = true
	s.current_phase = Enums.Phase.ACTION
	s.active_player_id = p
	_put(s,p,"M1-44" if flying else "M4-52",ATK)
	_put(s,1-p,"M4-52",DEF)
	_put(s,1-p,"M1-01",ATK)

func _put(s: GameState,p: int,id: String,zone: Enums.ZoneType) -> void:
	assert(s.boards[p].place_unit(UnitInstance.new(card(id),p,0,zone),zone,0))

func _server(p: int) -> void:
	var duel := Match.new()
	_field(duel.s,p,true)
	duel.advance()
	var direct := -1
	for i in duel.actions.size():
		var action: Dictionary = duel.actions[i]
		if action.kind != "attack": continue
		assert("攻击攻击区" not in action.text)
		if action.text == "攻击对方玩家": direct = i
	assert(direct >= 0)
	assert(duel.play(p,duel.step,direct).is_empty())
	for i in 6:
		var pass_index := -1
		for j in duel.actions.size():
			if duel.actions[j].kind == "pass": pass_index = j
		assert(pass_index >= 0 and duel.play(duel.actor,duel.step,pass_index).is_empty())
	assert(duel.s.player_hp[1-p] == 28)
	duel.dispose()

func _ai(p: int) -> void:
	var s := GameState.new()
	_field(s,p,true)
	var move := BattleAI.choose_attack(s,p,0)
	assert(move.get("kind") == Enums.TargetType.PLAYER)
	var logs: Array[String] = []
	BattleAI._execute_ai_combat(s,p,1-p,logs)
	assert(s.player_hp[1-p] == 28)
