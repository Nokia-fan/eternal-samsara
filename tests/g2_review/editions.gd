extends "res://tests/g2_review/basis.gd"

## 只用实体编号。构筑校验只比较题名，是否共用效果另外测试。
const Shift := preload("res://core/PrintShift.gd")
const Triggers := preload("res://core/FantasyEvents.gd")

func _init() -> void:
	CardDatabase.initialize()
	_names()
	_sun()
	_music()
	print("G2_EDITIONS_OK")
	quit()

func _deck(choices: Array) -> Dictionary:
	var result := choices.duplicate()
	for i in range(98,115):
		for _index in 3:
			if result.size() < 50: result.append("M1-%d" % i)
	assert(result.size() == 50)
	return DeckManager.validate_deck(result,[],[])

func _names() -> void:
	for pair: Array in [["G2-45","M3-19",true],["G2-52","M3-24",false],["G2-42","M3-121",false]]:
		var a: String = pair[0]
		var b: String = pair[1]
		assert((card(a).card_name == card(b).card_name) == pair[2])
		assert(_deck([a,b,a]).is_legal)
		var four := _deck([a,b,a,b])
		if pair[2]:
			assert(not four.is_legal and "同名" in str(four.errors))
		else:
			assert(four.is_legal and _deck([a,a,a,b,b,b]).is_legal)
	var ships := state()
	unit(ships,0,"G2-52")
	assert(not ships.boards[0].allows_unit(card("G2-52")))
	assert(ships.boards[0].allows_unit(card("M3-24")))
	unit(ships,0,"M3-24",1)
	assert(not ships.boards[0].allows_unit(card("M3-24")))
	# M3-121 仍待原图。这里仅核现有两处不同的题名造成的实际影响。
	for source: String in ["G2-42","M3-121"]:
		var target := "M3-121" if source == "G2-42" else "G2-42"
		var s := state()
		unit(s,0,source)
		s.hand[0] = [card(source),card(target)]
		s.mana_zone[0] = [FIRE,EARTH]
		assert(Shift.choices(s,0,card(source)).is_empty(),source)
		var options := Shift.choices(s,0,card(target))
		assert(options.size() == 1,target)
		var next := first(options)
		if not next.is_empty(): pick(next,"不发动")
		assert(s.shift_used(0) and s.boards[0].attack_slots[0].card_data == card(target))
		assert(Shift.choices(s,0,card(source)).is_empty())
	print("G2-42、45、52 PASS 双向变幻与共用次数，题名及场上唯一，三、四、六张构筑")

func _sun() -> void:
	for mode: String in ["全体","仅玩家","仅战魂","均免疫","对方回合","对方禁触发"]:
		var s := state()
		var sun := unit(s,0,"G2-125")
		var friend := unit(s,0,"G2-04",1)
		if mode == "对方回合": s.active_player_id = 1
		if mode == "对方禁触发": unit(s,1,"M10-20")
		if mode in ["全体","仅战魂"]: unit(s,1,"G2-04")
		if mode == "全体": unit(s,1,"G2-03",1,DEF)
		if mode in ["均免疫","仅战魂"]: unit(s,0,"G2-73",2)
		if mode == "均免疫": unit(s,1,"G2-74")
		assert(s.boards[0].shield_value_for(sun) == 4)
		s.start_turn()
		var options := s.turn_start_options()
		assert(s.current_effect_kind.is_empty() and s.current_effect_controller == -1 and not s.current_effect_card)
		if mode in ["对方回合","对方禁触发"]:
			assert(labels(options,"真理太阳").is_empty(),mode)
			continue
		pick(options,"真理太阳")
		assert(s.current_effect_kind.is_empty() and s.current_effect_controller == -1 and not s.current_effect_card)
		assert(s.player_hp[0] == 30 and s.player_hp[1] == (30 if mode in ["均免疫","仅战魂"] else 23),mode)
		assert(friend in s.boards[0].face_up_units() and s.graveyard[0].is_empty())
		if mode == "全体":
			assert(s.graveyard[1].size() == 2 and card("G2-03") in s.graveyard[1] and card("G2-04") in s.graveyard[1])
		if mode == "仅战魂": assert(s.graveyard[1] == [card("G2-04")])
		if mode == "均免疫":
			assert(s.pending_leave_triggers.is_empty() and not sun.effects_suppressed_this_turn)
			assert(s.boards[0].shield_value_for(sun) == 4 and s.graveyard[1].is_empty())
			continue
		assert(s.pending_leave_triggers.size() == 1,mode)
		take(s,"本回合失去所有效果")
		assert(sun.effects_suppressed_this_turn and s.boards[0].shield_value_for(sun) == 0)
		assert(s.pending_leave_triggers.is_empty())
	print("G2-125 PASS 对方玩家、战魂和载具各七。仅伤其一仍失效，均免疫保留护盾，非己方回合及触发受阻不登记")

func _music() -> void:
	for id: String in ["G2-153","M2-67"]:
		for blocked: bool in [false,true]:
			var s := state()
			var u := unit(s,0,id)
			s.player_hp[0] = 21
			if blocked: unit(s,1,"M10-20")
			assert(Triggers.triggers_blocked(s,u) == blocked)
			combat(s,u,PLAYER)
			assert(s.player_hp[1] == 26)
			if id == "G2-153":
				assert(s.player_hp[0] == 25 and s.pending_leave_triggers.is_empty())
				continue
			if blocked:
				assert(s.player_hp[0] == 21 and s.pending_leave_triggers.is_empty())
				continue
			assert(events(s).size() == 1 and labels(events(s),"不发动").is_empty())
			take(s,"治疗")
			assert(s.player_hp[0] == 25 and s.pending_leave_triggers.is_empty())
	print("G2-153、M2-67 PASS 玩家实际受四点伤害。M10-20 限制触发时，G2 自动治疗四点，M2 无治疗")
