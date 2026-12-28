extends "res://tests/m1_review/law.gd"

func run() -> void:
	# 先走督军的规则放置，再分别验证其进场触发受到的对象限制。
	for mode: String in ["发动","不发动","少一张"]:
		var c := card(11)
		var s := state([11])
		var target := put(s,64,0,1)
		var immune := put(s,"M8-18",1,1)
		var before := immune.current_dp
		s.graveyard[0] = cards([5,6,7])
		if mode != "少一张": s.graveyard[0].append(card(8))
		s.has_summoned_spirit_this_turn = true
		var placed := PrintDuel.deploy(s,0,c,ATK,0,true)
		check(11,"墓地赤炎达到四张才可在零法力且已通常部署时放置 · "+mode,placed == (mode != "少一张"))
		if not placed:
			check(11,"未满足条件，手牌未移动且伤害未发生",s.hand[0] == cards([11]) and target.current_dp == 6 and s.pending_leave_triggers.is_empty())
			continue
		var source: UnitInstance = s.boards[0].attack_slots[0]
		check(11,"规则放置未入使用连锁且四张墓地牌保留",source and source.card_data == c and s.effect_chain.items.is_empty() and s.graveyard[0] == cards([5,6,7,8]) and s.hand[0].is_empty())
		var choices := PrintDuel.entry_options(s,source,false)
		check(11,"进场触发可指定艾莉嘉，可放弃，免疫卡牌效果的未梦不在候选",str(choices.keys()).contains(target.card_data.card_name) and not str(choices.keys()).contains(immune.card_data.card_name) and str(choices.keys()).contains("不发动"),choices.keys())
		var action := Callable()
		for label: String in choices:
			if (mode == "不发动" and label.begins_with(mode)) or (mode == "发动" and target.card_data.card_name in label):
				action = choices[label]
				break
		if action.is_valid():
			PrintDuel.resolve(action)
		check(11,"伤害依选项结算 · "+mode,target.current_dp == (1 if mode == "发动" else 6) and immune.current_dp == before and s.player_hp[1] == 30,target.current_dp)
