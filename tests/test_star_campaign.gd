extends SceneTree
## 单独验证剧情指令、实卡战区隔离、三场特殊胜负及独立存档。
const Campaign := preload("res://core/StarCampaign.gd")
const Battle := preload("res://core/StarBattle.gd")
const Progress := preload("res://core/StarProgress.gd")
const ATK := Enums.ZoneType.ATTACK_ZONE
const DEF := Enums.ZoneType.DEFENSE_ZONE
var entry: Dictionary

func _init() -> void:
	seed(91372)
	CardDatabase.initialize()
	entry = {"id":"test","label":"实卡预组","deck":DeckManager.get_preset_decks()["M1 · 赤炎"]}
	_decks()
	_coffee()
	_descent()
	_pages()
	_window()
	_files()
	print("PASS star campaign · sources, decks, openings, aid, combat, all objectives, saves")
	quit(0)

func _battle(key: String, mode := DuelRules.MODERN) -> Battle:
	var run := Battle.new()
	var s := GameState.new()
	s.rules = DuelRules.new(mode)
	assert(run.start(s,Campaign.prepare(Campaign.find_stage(key)," 我的称呼 ",entry)))
	assert(s.print_mode and s.current_phase == Enums.Phase.OPENING)
	assert(run.setup.name == "我的称呼" and not run.can_sortie() and not run.play_aid())
	assert(s.choose_opening_hand(0,true) and s.choose_opening_hand(1,false))
	assert(not run.idle())
	TurnSteps.pass_start(s)
	assert(run.round_no == 1 and run.idle())
	return run

func _advance(run: Battle) -> void:
	var s := run.state
	assert(s.active_player_id == 0)
	TurnSteps.end_turn(s)
	if s.is_game_over: return
	TurnSteps.pass_start(s)
	assert(not run.idle() and not run.can_sortie() and not run.play_aid())
	TurnSteps.end_turn(s)
	TurnSteps.pass_start(s)

func _charge(s: GameState) -> void:
	assert(s.place_card_as_mana(0,s.hand[0][0]))
	PrintDuel.resolve_ai_leave_triggers(s,-1)
	assert(not s.place_card_as_mana(0,s.hand[0][0]))

func _decks() -> void:
	assert(Campaign.STAGES.size()==3 and Campaign.find_stage("unknown")==null)
	assert(Campaign.clean_name(" \n")=="搭档" and Campaign.clean_name("12345678901")=="1234567890")
	var checked: Array = []
	for stage: Campaign.Stage in Campaign.STAGES:
		var deck := Campaign.opponent(stage)
		assert(Campaign.legal(deck) and deck.main.size() == 50 and deck.main not in checked)
		checked.append(deck.main)
		for id: String in stage.cards + [stage.aid_image]:
			assert(CardDatabase.get_card(id) != null)
		for mode: String in DuelRules.MODES:
			var run := _battle(stage.key,mode)
			var s := run.state
			assert(s.opening_hand_size == s.rules.opening_count)
			assert(s.hand[0].size() == s.opening_hand_size+int(s.rules.first_draw))
			var player := s.hand[0]+s.deck[0]
			assert(player.size() == entry.deck.main.size())
			for id: String in entry.deck.main: assert(player.count(CardDatabase.get_card(id)) == entry.deck.main.count(id))
			var foe := s.hand[1]+s.deck[1]
			for u: UnitInstance in s.boards[1].face_up_units(): foe.append(u.card_data)
			assert(foe.size()==50 and deck.main.size()==50 and s.extra_deck[1].size()==deck.extra.size())
			for id: String in deck.main: assert(foe.count(CardDatabase.get_card(id)) == deck.main.count(id))
	assert(Campaign.prepare(Campaign.STAGES[0],"",{"deck":{"main":["M8-03"],"extra":[]}}).is_empty())
	var ordinary := GameState.new()
	assert(PrintDuel.start(ordinary,entry.deck.main)=="M8 · 星武装机")
	assert(ordinary.guest_attacker==null and ordinary.boards[1].face_up_units().is_empty())
	ordinary.apply_damage_to_player(1,6)
	assert(not ordinary.is_game_over)
	ordinary.apply_damage_to_player(1,24)
	assert(ordinary.is_game_over and ordinary.winner_id==0)

func _coffee() -> void:
	var run := _battle("coffee")
	var s := run.state
	var mana: CardData = s.hand[0][0]
	assert(s.queue_chain_effect(0,mana,"hand_stone","充能",s.mana_placement(0,mana)))
	assert(not run.aid and not run.idle())
	s.pass_response_priority(1)
	assert(s.pass_response_priority(0))
	PrintDuel.resolve(s.pop_chain_effect().effect)
	assert(not run.play_aid())
	s.finish_chain_resolution()
	PrintDuel.resolve_ai_leave_triggers(s,-1)
	assert(run.aid and run.aid.card_name == "拼个桌吧")
	var before := s.hand[0].duplicate()
	var extra := s.extra_deck[0].duplicate()
	assert(run.play_aid() and not run.play_aid())
	assert(s.hand[0] == before and s.extra_deck[0] == extra and not s.has_summoned_spirit_this_turn)
	assert(not run.can_sortie() and run.targets().is_empty())
	_advance(run)
	var board := s.boards[0]
	for i in 3: assert(board.place_unit(UnitInstance.new(CardDatabase.get_card("M1-04"),0),ATK,i))
	var units := board.attack_slots.duplicate()
	assert(run.targets().size()==1 and run.targets()[0].kind == Battle.DEF)
	assert(not run.begin_sortie({"kind":Battle.PLAYER,"slot":0}).success)
	var order: Dictionary = run.targets()[0]
	assert(run.begin_sortie(order,false).success)
	assert(not run.can_sortie() and not run.begin_sortie(order,false).success)
	assert(s.player_hp[1]==30 and board.attack_slots == units and not s.guest_attacker)
	_charge(s)
	assert(not run.aid)
	s.apply_damage_to_player(1,5)
	assert(not s.is_game_over)
	s.apply_damage_to_player(1,1)
	assert(s.winner_id==0 and s.player_hp[1]==24)
	assert(run.epilogue()==run.stage.endings.student)
	run = _battle("coffee",DuelRules.PRACTICE)
	assert(run.epilogue()==run.stage.ending)
	assert(run.state.place_mana(0,Enums.Element.EARTH) and run.aid)
	run.state.apply_damage_to_player(0,7)
	assert(run.state.winner_id==1 and not run.play_aid())
	run = _battle("coffee")
	s = run.state
	s.extra_deck[0].append(CardDatabase.get_card("MS-WIND"))
	assert(s.place_extra_mana_stone(0,s.extra_deck[0].back()) and run.aid)
	s.deck[0].clear()
	assert(not s.draw_card(0) and s.winner_id==1)

func _descent() -> void:
	var run := _battle("descent")
	var s := run.state
	assert(not run.aid and run.form.is_empty())
	_advance(run)
	assert(run.aid and run.form=="tiankui")
	_charge(s)
	var aimed := false
	for pick: Dictionary in run.targets():
		if not run.can_intercept(pick.unit): continue
		var report := run.begin_sortie(pick,false)
		assert(report.success and report.attacker_destroyed and report.counter_damage_to_attacker == 6)
		aimed = true
		break
	assert(aimed and run.alarm_secured() and not run.play_aid())
	assert(s.graveyard[0].is_empty() and s.guest_attacker == null)
	_advance(run)
	assert(run.intercepted==1 and run.round_no == 3 and not run.can_sortie())
	assert(run.play_aid())
	_advance(run)
	assert(s.is_game_over and s.winner_id==0 and run.intercepted==2)
	assert(run.epilogue()==run.stage.endings.cover)
	run = _battle("descent")
	_advance(run)
	var guard := UnitInstance.new(CardDatabase.get_card("M8-03"),0)
	assert(run.state.boards[0].place_unit(guard,DEF,1) and run.play_aid())
	_advance(run)
	assert(not run.state.is_game_over and run.intercepted == 1)
	_advance(run)
	assert(run.state.winner_id==0 and run.intercepted==2)
	run = _battle("descent")
	_advance(run)
	assert(run.state.boards[0].place_unit(UnitInstance.new(CardDatabase.get_card("M8-03"),0),DEF,0))
	_advance(run)
	_advance(run)
	assert(run.state.winner_id==0 and not run.aid_spent and run.epilogue()==run.stage.ending)
	run = _battle("descent")
	for i in 4: _advance(run)
	assert(run.state.winner_id==1 and run.intercepted==0)

func _pages() -> void:
	for form: String in ["baize","kunpeng"]:
		var run := _battle("pages")
		var s := run.state
		if form=="baize": _charge(s)
		_advance(run)
		var own := UnitInstance.new(CardDatabase.get_card("M8-04"),0)
		assert(s.boards[0].place_unit(own,ATK,0))
		assert(run.targets().size()==2 and not run.aid)
		var stale: Dictionary = run.targets()[0]
		var target: UnitInstance = s.boards[1].remove_unit(DEF,0)
		assert(s.boards[1].place_unit(UnitInstance.new(target.card_data,1),DEF,0))
		assert(not run.begin_sortie(stale,false).success)
		assert(run.begin_sortie(run.targets()[0],false).success)
		assert(s.boards[0].attack_slots[0]==own and own.can_attack())
		if form=="kunpeng":
			assert(not run.aid)
			_charge(s)
		assert(run.aid and not run.play_aid("other"))
		s.apply_damage_to_player(1,12)
		assert(not s.is_game_over)
		assert(run.play_aid(form) and not run.play_aid(form) and run.form==form)
		assert(run.epilogue()==run.stage.endings[form] and run.epilogue()!=run.stage.ending)
		assert(s.winner_id==0 and not run.can_sortie())
	var cleared := _battle("pages")
	cleared.state.apply_damage_to_player(1,30)
	assert(cleared.state.winner_id==0 and not cleared.aid_spent and cleared.epilogue()==cleared.stage.ending)
	var timeout := _battle("pages")
	for i in 6: _advance(timeout)
	assert(timeout.state.is_game_over and timeout.state.winner_id==1)

func _window() -> void:
	var run := _battle("pages")
	_charge(run.state)
	_advance(run)
	var s := run.state
	assert(s.boards[1].place_magic(CardDatabase.get_card("SP-119"),0))
	var report := run.begin_sortie(run.targets()[0])
	assert(report.get("awaiting_response",false) and s.guest_attacker == s.battle_attacker)
	assert(s.has_attacking_unit() and not run.can_sortie() and not run.play_aid())
	assert(s.guest_attacker not in s.boards[0].face_up_units())
	s.pass_response_priority(0)
	s.pass_response_priority(1)
	report = CombatResolver.resume_combat(s)
	run.finish_sortie(report)
	assert(report.success and not s.guest_attacker and run.aid)
	assert(run.play_aid("baize") and not run.can_sortie() and run.stats()==Vector2i(8,3))
	_advance(run)
	assert(run.can_sortie())
	var fake := UnitInstance.new(CardDatabase.get_card("M8-04"),0)
	assert(not CombatResolver.resolve_combat(s,fake,Battle.DEF,1).success)

func _files() -> void:
	var save := Progress.new()
	save._path = "user://test_star_%d.json" % Time.get_ticks_usec()
	save.reload()
	var request := Campaign.prepare(Campaign.STAGES[0],"搭档甲",entry)
	assert(save.suggested_index()==0 and save.record(request,false))
	save.reload()
	assert(save.nickname=="搭档甲" and save.completed.is_empty())
	assert(save.record(request,true) and save.record(request,true))
	save.reload()
	assert(save.suggested_index()==1 and save.completed.size()==1)
	var f := FileAccess.open(save._path,FileAccess.WRITE)
	f.store_string("{")
	f.close()
	save.reload()
	assert(save.completed==["coffee"])
	assert(save.record(request,false))
	f = FileAccess.open(save._path,FileAccess.WRITE)
	f.store_string('{"version":999}')
	f.close()
	save.reload()
	assert(not save.record(request,true))
	for path: String in [save._path,save._path+".bak",save._path+".tmp"]:
		if FileAccess.file_exists(path): DirAccess.remove_absolute(path)
