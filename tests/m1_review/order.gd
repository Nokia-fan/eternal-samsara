extends "res://tests/m1_review/law.gd"

func run() -> void:
	_counter()
	_slice()
	_howl()
	_blood()

func _counter() -> void:
	for id: Variant in [129,130,"G2-217","G2-216"]:
		var c := card(id)
		var spirit: bool = id in [129,"G2-217"]
		for mode: String in ["正常","不足六","无虚华","不可检视","超费或圣域"]:
			var main: Variant = 7 if spirit else 98
			if mode == "超费或圣域": main = 13 if spirit else "G2-200"
			var s := state([main],"火火火火地地光光光")
			s.hand[1] = [c]
			stones(s,"光水光",1)
			s.deck[1] = cards([7,67,4,6,69,30,71])
			if mode == "不足六": s.deck[1].resize(5)
			if mode == "无虚华": s.deck[1] = cards([7,7,4,6,5,30,71])
			if mode == "不可检视": put(s,"P2-16",1)
			var original := s.deck[1].duplicate()
			var first := card(main)
			var choices := Responses._deployment_options(s,0,first) if spirit else PrintDuel.player_choices(s,0,first,null)
			queue(s,first,choices,"攻击区 1" if spirit else ("对手" if first.id=="M1-98" else ""))
			var response := Responses.options(s,1)
			if mode in ["不可检视","超费或圣域"]:
				check(id,mode+"不提供反制选项",not response.has(c) and s.hand[1]==[c])
				s.finish_chain_resolution()
				continue
			check(id,mode+"入链前只公开破坏对象",response.has(c) and response[c].size()==1 and "妒恨天使" not in str(response[c].keys()))
			queue(s,c,response[c],"",1)
			var next := begin_resolution(s)
			check(id,mode+"先检视，尚不破坏、不取牌、不送墓",s.deck[1]==original and s.graveyard[0].is_empty() and s.graveyard[1].is_empty())
			next = choose(next,"继续")
			if mode!="无虚华":
				check(id,mode+"第七张不在候选中",next.size()==2 and "巴尼摩尔" not in str(next.keys()))
				next = choose(next,"菲薄")
				original.remove_at(4)
			var tail := [] if mode=="不足六" else [original.pop_back()]
			original.reverse()
			for i in range(original.size(),1,-1): next=choose(next,"[%d]"%i)
			check(id,mode+"其余牌指定逆序回底",s.deck[1]==tail+original and s.hand[1]==([] if mode=="无虚华" else cards([69])) and next.is_empty())
			check(id,mode+"只有完成前半段才破坏原连锁",s.effect_chain.items.is_empty()==(mode=="正常") and s.graveyard[1]==[c])
			if mode!="正常":
				var link := s.pop_chain_effect()
				next=PrintDuel.resolve(link.effect)
				if not next.is_empty(): choose(next,"不发动")
			s.finish_chain_resolution()
			if spirit: check(id,mode+"被破坏的使用不占部署额度",s.spirit_used(0)==(mode!="正常") and (first in s.graveyard[0])==(mode=="正常"))
			else: check(id,mode+"火球只在未被破坏时造成三伤",s.player_hp[1]==(30 if mode=="正常" else 27))

func _slice() -> void:
	for id: Variant in [134,"S8-106","S11-D20"]:
		var s := state([id],"光光火火")
		var u := put(s,7)
		put(s,6,1)
		put(s,67,0,1,DEF)
		check(id,"行动时不能伤害任意战魂",PrintDuel.player_choices(s,0,card(id),null).is_empty())
		var report := CombatResolver.resolve_combat(s,u,Enums.TargetType.DEFENSE_ZONE,0,null,false,true)
		assert(report.awaiting_response)
		var menu: Dictionary = Responses.options(s,0)[card(id)]
		check(id,"自由时机二仅交战双方可选",menu.size()==2 and "灼刃" not in str(menu.keys()))
		queue(s,card(id),menu,"妒恨天使")
		begin_resolution(s)
		s.finish_chain_resolution()
		check(id,"不可防止穿透护盾三且不引起防止触发",s.graveyard[1]==cards([67]) and s.pending_leave_triggers.is_empty())

func _howl() -> void:
	for id: Variant in [136,"G2-239"]:
		var s := state([id],"暗水火")
		put(s,89)
		var u := put(s,7,0,1)
		var devout := put(s,67,1,1)
		var vehicle := put(s,10,2,1)
		assert(Groups.attach(s,vehicle,card(5)))
		queue(s,card(id),PrintDuel.player_choices(s,0,card(id),null))
		put(s,90,1)
		begin_resolution(s)
		s.finish_chain_resolution()
		check(id,"结算时两个狼人，敌方乘员减防致死，载具与虔诚不受影响",u.current_ap==2 and u.max_dp==1 and devout.max_dp==1 and vehicle.max_dp==6 and vehicle.mounted_spirits.is_empty() and s.graveyard[1]==cards([5]))
		end(s)
		check(id,"回合结束还原攻防",u.current_ap==4 and u.max_dp==3)

func _blood() -> void:
	for id: Variant in [138,"G2-245"]:
		for mode: String in ["通常","原物移除","变为石","石回战区","成为武装","魔法换位"]:
			var s := state([id],"暗光火")
			var c := card(id)
			var host := put(s,96)
			var victim := put(s,97,1)
			victim.add_named_counter("血红")
			assert(s.boards[1].place_magic(card(100),0))
			check(id,mode+"仅有敌方圣域不可选",PrintDuel.player_choices(s,0,c,null).is_empty())
			assert(s.boards[1].place_magic(card(106),1))
			var first := option(PrintDuel.player_choices(s,0,c,null),"战马")
			check(id,mode+"两目标未指定完不得入链",not s.queue_chain_effect(0,c,"hand","血红",first))
			queue(s,c,EffectChain.additional_choices(first),"甲骨真经")
			check(id,mode+"入链时不预扣指示物",victim.counter_list().size()==1)
			host.add_named_counter("血红")
			match mode:
				"变为石","石回战区":
					assert(s.leave_field(victim,s.stones[0]))
					if mode=="石回战区": victim=s.stone_to_unit(0,s.stone_id(0,3),ATK,1)
				"原物移除":
					assert(victim.remove_counter(victim.counter_list()[0].serial))
					victim.add_named_counter("血红")
				"成为武装": PrintDuel._equip_soul_arm_field(s,victim,host)
				"魔法换位":
					assert(s.boards[1].remove_magic(1)==card(106))
					assert(s.boards[1].place_magic(card(106),1))
			begin_resolution(s)
			s.finish_chain_resolution()
			check(id,mode+"不误移同序号的新标记或其他宿主的标记",host.counter_list().size()==1 and s.hand[0]==([] if mode=="原物移除" else cards([1])))
			check(id,mode+"只移出原魔法，魔法丢失仍按并列关系抽牌",s.removed[1]==([] if mode in ["原物移除","魔法换位"] else cards([106])))
			if mode=="变为石": check(id,"场内转为石保留并可移除原物",s.stone_marks.is_empty())
			elif mode=="成为武装": check(id,"场内转为武装可移除原物",host.attached_arms.size()==1 and host.attached_arms[0].marks.is_empty())
			else: check(id,mode+"同一实体仅消耗一枚",victim.counter_list().size()==(1 if mode=="原物移除" else 0))
