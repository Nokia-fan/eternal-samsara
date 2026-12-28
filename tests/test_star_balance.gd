extends SceneTree
## 同种种子对照五套预组。只验证开局和通关路径，不能代替玩家难度测试。
const Campaign := preload("res://core/StarCampaign.gd")
const Battle := preload("res://core/StarBattle.gd")
const DEF := Enums.ZoneType.DEFENSE_ZONE
var games := 0

func _init() -> void:
	CardDatabase.initialize()
	var presets := DeckManager.get_preset_decks()
	var samples := maxi(4,OS.get_environment("STAR_SAMPLES").to_int())
	for stage: Campaign.Stage in Campaign.STAGES:
		for key: String in Campaign.OFFER:
			var setup := Campaign.prepare(stage,"试玩",{"id":key,"label":key,"deck":presets[key]})
			for choice: String in (["baize","kunpeng"] if stage.key == "pages" else [""]):
				var wins := 0
				var turns := 0
				var gifts := 0
				for i in samples:
					seed(7381+i)
					var run := _play(setup,choice)
					wins += int(run.state.winner_id == 0)
					turns += run.round_no
					gifts += int(run.aid_spent)
					games += 1
				print("%s  %s  %s   win %d/%d   aid %d   rounds %.2f" % [stage.key,key,choice,wins,samples,gifts,float(turns)/samples])
				if samples >= 32:
					assert(wins > 0,"没有观察到通关路径 %s %s %s" % [stage.key,key,choice])
					assert(gifts > 0,"没有观察到援助使用 %s %s %s" % [stage.key,key,choice])
	print("PASS star balance runs ",games)
	quit()

func _settle(s: GameState) -> void:
	PrintDuel.resolve_ai_leave_triggers(s,-1)
	PrintDuel.damage_trigger_options(s,-1)
	PrintDuel.resolve_ai_leave_triggers(s,-1)

func _play(setup: Dictionary, choice: String) -> Battle:
	var run := Battle.new()
	var s := GameState.new()
	assert(run.start(s,setup))
	for p in 2: assert(s.choose_opening_hand(p,BattleAI.wants_opening_redraw(s.hand[p])))
	TurnSteps.pass_start(s)
	while not s.is_game_over and s.current_turn < 140:
		var p := s.active_player_id
		var logs: Array[String] = []
		PrintDuel.prepare(s,p,logs,1)
		_settle(s)
		if p == 0 and not s.is_game_over:
			if run.stage.key == "descent" and not s.boards[0].has_guard_units():
				for u: UnitInstance in s.boards[0].get_attack_units(false):
					if s.move_voluntarily(0,u,DEF,0): break
				_settle(s)
			if run.aid and run.stage.key != "descent":
				assert(run.play_aid(choice))
			var options := run.targets()
			if not options.is_empty():
				var target: Dictionary = options[0]
				for pick: Dictionary in options:
					if run.can_intercept(pick.unit): target = pick
				var report := run.begin_sortie(target,false)
				assert(report.success)
				_settle(s)
			if run.aid and run.stage.key == "descent" and not run.alarm_secured() and not s.is_game_over:
				assert(run.play_aid())
			if run.aid and run.stage.key == "pages" and not s.is_game_over:
				assert(run.play_aid(choice))
		for i in 32:
			var move := BattleAI.choose_attack(s,p,1)
			if move.is_empty(): break
			if not BattleAI.execute_attack(s,move,logs).success: break
			_settle(s)
		if not s.is_game_over:
			TurnSteps.end_turn(s)
			TurnSteps.pass_start(s)
	assert(s.is_game_over and s.winner_id in [0,1])
	return run
