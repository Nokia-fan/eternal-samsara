extends "res://tests/g2_review/basis.gd"
## 仅以 G2 版本及实际角色、战位、法力石和牌库互动。旧版异印另由 test_fantasy_* 复测。
const Shift := preload("res://core/PrintShift.gd")
const Entry := preload("res://core/PrintStoneEntry.gd")

func _init() -> void:
	CardDatabase.initialize()
	_reader()
	_death()
	_device()
	_wolf()
	print("G2_FANTASY_OK")
	quit()

func _reader() -> void:
	for mode: String in ["起动","乘员","缺石","藏牌","免疫"]:
		var s := state()
		var host := unit(s,0,"G2-50" if mode == "乘员" else "G2-131")
		var reader := host
		if mode == "乘员":
			assert(Groups.attach(s,host,card("G2-131")))
			reader = Groups.passenger(host,0)
		s.hand[0] = [card("G2-04"),card("G2-135"),card("G2-135"),card("G2-131")]
		s.mana_zone[0] = [FIRE,EARTH,-1 if mode == "缺石" else WATER]
		assert(not s.boards[0].allows_unit(card("M8-18")))
		if mode == "免疫":
			var foe := unit(s,1,"G2-60")
			for p in 2:
				assert(not reader.allows_effect(p,card("G2-105")))
				assert(not reader.allows_effect(p,card("G2-253")))
			var before := s.player_hp[0]
			var hit := DamageResolver.hit(s,reader,5,foe,true,true)
			assert(hit.received_by(reader) == 0 and hit.received_by(0) == 5)
			DamageResolver.apply_hit(s,reader,hit,foe)
			assert(reader.current_dp == 6 and s.player_hp[0] == before-5)
			continue
		var choices := PrintDuel.activation_options(s,host)
		if mode == "缺石":
			assert(choices.is_empty())
			continue
		assert(labels(choices,"死亡").is_empty() and labels(choices,"手牌中的幻典战灵").size() == 1)
		activate(s,host,"手牌中的幻典战灵")
		var link: Dictionary = s.effect_chain.items[0]
		assert(link.card == reader.card_data and link.source_unit == reader and "死亡" not in link.label)
		if mode == "藏牌":
			s.hand[0] = [card("G2-04")]
			assert(resolve_top(s).is_empty())
			s.hand[0] = [card("G2-135")]
			assert(PrintDuel.activation_options(s,host).is_empty())
			continue
		s.mana_zone[0].pop_back()
		var options := resolve_top(s)
		assert(options.size() == 1)
		var positions := pick(options,"死亡")
		assert(positions.size() == 5)
		pick(positions,"防守区2")
		assert(pick(options,"死亡").is_empty())
		s.finish_chain_resolution()
		assert(s.boards[0].defense_slots[1].card_data == card("G2-135") and s.hand[0].size() == 3)
		assert(not s.spirit_used(0))
		s.mana_zone[0].append(LIGHT)
		assert(labels(PrintDuel.activation_options(s,host),"幻典战灵").is_empty())
	print("G2-131 PASS 组唯一、免疫与代受、无三、乘员、隐藏选择、宣言后失去目标或法力、次数及部署")

func _death() -> void:
	for mode: String in ["战伤","减费","低光","全防","放弃","不合法"]:
		var s := state()
		var death := unit(s,0,"G2-135")
		var carrier := unit(s,1,"G2-50")
		var dragon := unit(s,1,"G2-61" if mode != "不合法" else "G2-131",1)
		var wolf := unit(s,1,"G2-142" if mode != "不合法" else "G2-74",2)
		if mode != "不合法": assert(Groups.attach(s,carrier,card("G2-53")))
		s.mana_zone[0] = [LIGHT,WATER if mode == "低光" else LIGHT]
		if mode == "减费": s.mana_zone[1] = [WATER]
		if mode == "全防":
			var angel := unit(s,1,"G2-73",0,DEF)
			combat(s,death,GUARD)
			assert(angel.current_dp == 1 and s.pending_leave_triggers.is_empty())
			continue
		CombatResolver.preview_attack(s,death,PLAYER,0)
		assert(s.pending_leave_triggers.is_empty())
		combat(s,death,PLAYER)
		assert(s.player_hp[1] == 25)
		if mode in ["低光","不合法"]:
			assert(s.pending_leave_triggers.is_empty())
			continue
		assert(s.pending_leave_triggers.size() == 1)
		var options := events(s)
		if mode == "放弃":
			pick(options,"不发动")
			assert(s.graveyard[1].is_empty())
			continue
		assert(labels(options,"乘员1").size() == 1 and labels(options,"无限冒险号").is_empty())
		options = pick(options,"乘员1")
		if mode == "减费": options = pick(options,"岚龙")
		else: assert(labels(options,"岚龙").is_empty())
		options = pick(options,"潜藏烈爪")
		assert(s.graveyard[1].is_empty() and "确认破坏" in str(options.keys()))
		pick(options,"费用合计5" if mode == "减费" else "费用合计2")
		assert(wolf.card_data in s.graveyard[1] and card("G2-53") in s.graveyard[1])
		assert((dragon.card_data in s.graveyard[1]) == (mode == "减费"))
		assert(carrier in s.boards[1].face_up_units() and carrier.mounted_spirits.is_empty())
	print("G2-135 PASS 战斗实伤、光二、费用合计五、零费、岚龙场上减费、乘员、免疫、放弃与确认")

func _device() -> void:
	var c := card("G2-224")
	for mode: String in ["魔法","灵石","石少","缺徽","停止","不发动","非使用"]:
		var s := state()
		s.hand[0] = [c]
		s.deck[0] = [card("G2-131"),card("G2-132"),card("G2-133"),card("G2-134"),card("G2-135"),
			card("M8-36"),card("G2-104"),card("G2-08"),card("G2-04"),card("G2-71"),card("M9-51")]
		var stone := mode != "魔法"
		if mode == "非使用":
			s.hand[0].clear()
			s.add_stone(0,c,false)
			assert(s.pending_leave_triggers.is_empty() and Entry.choices(s,0,c,false,false).is_empty())
			continue
		if mode in ["石少","缺徽"]:
			s.add_stone(1,card("G2-04"))
			s.add_stone(1,card("G2-104"))
			assert(s.mana_count(1) == 1 and s.stones[1].size() == 2)
			if mode == "缺徽": s.add_stone(0,card("G2-104"))
		if stone:
			assert(s.queue_chain_effect(0,c,"hand_stone","充能",s.mana_placement(0,c)))
		else:
			s.mana_zone[0] = [LIGHT,WATER,EARTH]
			var choices := PrintDuel.player_choices(s,0,c,null)
			# 魔法区不设数量上限，首次部署只显示一个入口。
			assert(choices.size() == 1 and "魔法区" in choices.keys()[0])
			assert(s.queue_chain_effect(0,c,"hand",choices.keys()[0],choices.values()[0]))
		var next := resolve_top(s)
		if stone:
			assert(c in s.stones[0])
			next = events(s)
		else: assert(s.boards[0].magic_slots[0] == c)
		if mode == "不发动":
			pick(next,"不发动")
			assert(s.deck[0][0] == card("G2-131") and s.hand[0].is_empty())
			continue
		next = pick(next,"检视牌库顶 10 张")
		assert(next.size() == 5 and labels(next,"M9-51").is_empty() and labels(next,"结束").is_empty())
		var limit := 4 if mode == "石少" else (1 if mode == "停止" else 2)
		for i in limit:
			next = pick(next,"G2-%d" % (131+i))
			if mode == "停止": next = pick(next,"结束检视")
		assert(next.is_empty() and s.hand[0].size() == limit and s.hand[0].size()+s.deck[0].size() == 11)
		assert(c not in s.graveyard[0] and card("M9-51") in s.deck[0])
		if not stone: s.finish_chain_resolution()
	var pack: Dictionary = DeckManager.get_preset_decks()["M8 · 天机"]
	var main: Array = pack.main.duplicate()
	main[main.find("M8-74")] = c.id
	assert(DeckManager.validate_deck(main,pack.extra).is_legal)
	main[0] = c.id
	var result := DeckManager.validate_deck(main,pack.extra)
	assert(not result.is_legal and "Device" in str(result.errors))
	print("G2-224 PASS 魔法、灵石、非使用、放弃、顶十、二或四张、无徽石支数与六张构筑限制")

func _wolf() -> void:
	for mode: String in ["变幻","仅特征","无暗","普通进场","牌库空"]:
		var s := state()
		var wolf := unit(s,0,"G2-143" if mode == "仅特征" else "G1-63",1)
		var c := card("G2-142")
		s.mana_zone[0] = [WATER,WATER if mode == "无暗" else DARK]
		s.hand[0] = [c]
		if mode != "牌库空": s.deck[0] = [card("G2-70")]
		if mode == "普通进场":
			assert(PrintDuel.deploy(s,0,c,DEF,0))
			assert(s.hand[0].is_empty() and s.deck[0].size() == 1)
			continue
		var options := Shift.choices(s,0,c)
		if mode in ["仅特征","无暗"]:
			assert(options.is_empty())
			continue
		assert(options.size() == 1)
		first(options)
		assert(wolf.current_target().card_data == c and s.shift_used(0))
		assert(s.hand[0][0] == wolf.card_data and s.deck[0].is_empty())
		if mode == "牌库空": assert(s.is_game_over and s.winner_id == 1)
		else: assert(s.hand[0].size() == 2 and s.hand[0][1] == card("G2-70"))
	print("G2-142 PASS 实卡烈爪狼人变幻、名称与特征区分、暗一无一、普通进场、抽空负")
