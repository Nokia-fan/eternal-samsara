extends "res://tests/g2_review/basis.gd"

## 风一的两张瞬间。各组同时检查宣言、响应、分支、回底和具体对象。
func _init() -> void:
	CardDatabase.initialize()
	_repel()
	_purify()
	print("G2_ORDER_OK")
	quit()

func _setup(s: GameState,p: int,c: CardData,mode: String) -> void:
	s.hand[p] = [c]
	s.mana_zone[p] = [FIRE if mode == "缺风" else WIND]
	var deck := [card("G2-04"),card("G2-121"),card("G2-60"),card("G2-71"),card("G2-77"),card("G2-04"),card("G2-127")]
	if mode == "无候选":
		deck[1] = card("G2-04")
		deck[3] = card("G2-04")
	if mode == "五张": deck.resize(5)
	if mode == "空暝":
		var alternate: CardData = card("G2-71").duplicate()
		alternate.subtypes.erase("虚华")
		assert("空暝" in alternate.subtypes)
		deck[3] = alternate
	s.deck[p] = deck

func _queue(s: GameState,p: int,c: CardData,options: Dictionary) -> void:
	assert(options.size() == 1,str(options.keys()))
	assert(labels(options,"醍醐").is_empty())
	assert(s.queue_chain_effect(p,c,"hand",options.keys()[0],options.values()[0]))
	assert(c not in s.hand[p] and c not in s.graveyard[p])

func _resolve(s: GameState,p: int,c: CardData,mode: String) -> void:
	# 选择第4张，将其余项逆序回底。第一与第六张是同印号，不能借用原第七张。
	var before := s.deck[p].duplicate()
	var next := resolve_top(s)
	assert(c not in s.graveyard[p] and c not in s.hand[p] and s.deck[p] == before,mode)
	assert(next.size() == 1 and labels(next,"残酷天使").is_empty())
	next = pick(next,"检视")
	if mode != "无候选":
		assert(next.size() == 2 and labels(next,"奥尼修斯").size() == 1)
		next = pick(next,"醍醐")
		assert(s.hand[p] == [before[3]])
		before.remove_at(3)
	else:
		assert(next.size() == 6 and s.hand[p].is_empty())
	var top := [] if mode == "五张" else [before.pop_back()]
	var reversed := before.duplicate()
	reversed.reverse()
	for i in range(reversed.size(),1,-1):
		assert(next.size() == i and c not in s.graveyard[p],mode)
		next = pick(next,"[%d]" % i)
	assert(next.is_empty() and s.deck[p] == top + reversed,mode)
	assert(s.graveyard[p].count(c) == 1)
	s.finish_chain_resolution()
	assert(s.graveyard[p].count(c) == 1)

func _repel() -> void:
	for mode: String in ["攻击者","防守者","直击","无候选","五张","空暝","载具","免疫","不回底","缺风","应答离场","应答免疫","应答失效","己牌库免疫"]:
		var s := state()
		var p := 1 if mode in ["攻击者","直击"] else 0
		var c := card("G2-197")
		var attacker := unit(s,0,"G2-04")
		var id := "G2-04"
		match mode:
			"载具": id = "G2-03"
			"免疫": id = "G2-131"
			"不回底": id = "G2-73"
			"己牌库免疫": unit(s,1,"P2-16",1)
		if mode != "直击": unit(s,1,id,0,DEF)
		var reserve := unit(s,1-p,"G2-04",2)
		_setup(s,p,c,mode)
		assert(PrintDuel.player_choices(s,p,c,null).is_empty())
		var battle := CombatResolver.resolve_combat(s,attacker,PLAYER if mode == "直击" else GUARD,0,null,false,true)
		assert(battle.success,mode)
		if mode in ["免疫","不回底","载具","缺风","己牌库免疫"]:
			assert(c not in RESPONSE.options(s,p) and c in s.hand[p],mode)
			continue
		assert(battle.get("awaiting_response",false),mode)
		if p: assert(not s.pass_response_priority(0))
		var t := s.battle_attacker if p else s.battle_defender
		var menu := RESPONSE.options(s,p)
		assert(c in menu,mode)
		_queue(s,p,c,menu[c])
		match mode:
			"应答离场":
				assert(s.leave_field(t,s.hand[1-p]))
				unit(s,1-p,"G2-04",0,DEF)
			"应答免疫": t.temporary_opponent_immunity = true
			"应答失效": t.effects_suppressed_this_turn = true
		_resolve(s,p,c,mode)
		var board := s.boards[1-p]
		assert(reserve in board.face_up_units())
		var same := card("M1-05")
		assert(same.card_name == t.card_data.card_name)
		if mode in ["无候选","五张","应答离场","应答免疫"]:
			assert(s.deck[1-p].is_empty() and board.allows_unit(same),mode)
			continue
		assert(s.deck[1-p] == [t.card_data] and t not in board.face_up_units())
		assert(not board.allows_unit(same) and s.boards[p].allows_unit(same))
		assert(not board.place_unit(UnitInstance.new(same,1-p),ATK,1))
		assert(board.forbidden_names.is_empty() and not board.forbidden_unit_names.is_empty())
		var continued := CombatResolver.resume_combat(s)
		if p: assert(continued.battle_cancelled and s.player_hp[1] == 30,mode)
		else:
			assert(continued.retarget.has("对方玩家"))
			pick(continued.retarget,"对方玩家")
			assert(s.player_hp[1] == 28 and attacker.has_attacked_this_turn)
		assert(s.move_unit(reserve,DEF,0))
		s.add_stone(1-p,same)
		assert(s.stones[1-p] == [same])
		end_turn(s)
		assert(board.allows_unit(same),mode)
	print("G2-197 PASS 攻守双方、直击的自由时机二。先指公开对象再检视、回底、改选、同名异印、主动移位和置石")

func _purify() -> void:
	for mode: String in ["一般","空暝","无候选","五张","缺风","同名","墓禁","普通石","提及灵石","石免疫","石禁移","离场换石","替换继承","替换失标","改色","改色撤销","无墓","失去墓牌","原主","使用进场","灵石进场"]:
		var s := state()
		var c := card("G2-198")
		_setup(s,0,c,mode)
		var original := card("G2-100")
		var incoming := card("G2-04")
		match mode:
			"同名": incoming = original
			"普通石": original = card("G2-60")
			"提及灵石": original = c
			"灵石进场": incoming = card("G2-81")
			"使用进场": incoming = card("G2-224")
		s.add_stone(1,card("G2-04"))
		s.add_stone(1,original,false,false,"deck",0 if mode == "原主" else 1)
		var serial := s.stone_id(1,1)
		s.graveyard[1] = [incoming]
		match mode:
			"石免疫": s.stone_modifiers[serial] = {"immune":true}
			"石禁移": s.used["protect_stone:%d" % serial] = true
			"墓禁": s.graveyard[1].append(card("G2-39"))
			"无墓": s.graveyard[1].clear()
			"改色","改色撤销": s.change_stone_color(1,serial,WATER)
			"灵石进场": s.mana_zone[1].append(EARTH)
		var options := PrintDuel.player_choices(s,0,c,null)
		if mode in ["缺风","同名","墓禁","普通石","提及灵石","石免疫","石禁移","无墓"]:
			assert(options.is_empty() and c in s.hand[0] and s.stones[1][1] == original,mode)
			continue
		assert(options.size() == 1 and labels(options,"法力石2").size() == 1,mode)
		var choose: Callable = options.values()[0]
		assert(EffectChain.awaiting_targets(choose))
		assert(not s.queue_chain_effect(0,c,"hand","未选墓牌",choose))
		var target := EffectChain.additional_choices(choose)
		assert(c in s.hand[0] and s.stones[1][1] == original and labels(target,"墓地1").size() == 1)
		_queue(s,0,c,target)
		match mode:
			"离场换石":
				assert(s.move_stone_out(1,1,"hand") == original)
				s.add_stone(1,original)
				assert(serial != s.stone_id(1,1))
			"替换继承","替换失标":
				original = card("G2-101" if mode == "替换继承" else "G2-60")
				s.hand[1].append(original)
				assert(s.replace_stone(1,serial,original,"hand"))
			"失去墓牌": assert(s.move_card_to_removed(1,incoming,"graveyard"))
		_resolve(s,0,c,mode)
		assert(s.mana_zone[0] == [WIND] and not s.has_placed_mana_this_turn)
		if mode in ["离场换石","失去墓牌","替换失标","无候选","五张"]:
			assert(s.stones[1][1] == original and original not in s.graveyard[1],mode)
			continue
		assert(s.stones[1][1] == incoming and serial == s.stone_id(1,1) and s.stone_owner(1,1) == 1,mode)
		assert(original in s.graveyard[0 if mode == "原主" else 1] and incoming not in s.graveyard[1],mode)
		assert(s.mana_zone[1][1] == (WATER if mode.begins_with("改色") else incoming.produced_mana()))
		if mode == "改色撤销":
			end_turn(s)
			assert(s.mana_zone[1][1] == FIRE)
		if mode == "使用进场": assert(events(s).is_empty())
		if mode == "灵石进场": assert(labels(events(s),"灵石进场").size() > 0)
	print("G2-198 PASS 公开选石和墓地对象、灵石能力判读、同名禁换、响应、原主、改色和进场事件")
