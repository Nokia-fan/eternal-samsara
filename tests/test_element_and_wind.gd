extends "res://tools/audit_priority_rules.gd"

func run() -> void:
	CardDatabase.initialize()
	for p in 2:
		cannon_extra(p)
		cannon_field(p)
		cannon_keywords(p)
		windmill_pair(p)
		windmill_response(p)
		windmill_duplicate(p)
		windmill_ammunition(p)
	print("ELEMENT_AND_WIND ",checked," 差异 ",failed)
	quit(1 if checked != 28 or failed else 0)

func choose(options: Dictionary,word: String) -> String:
	for key: String in options:
		if word in key: return key
	return ""

func next_step(options: Dictionary,word: String) -> Dictionary:
	var key := choose(options,word)
	assert(not key.is_empty(),word)
	return EffectChain.additional_choices(options[key])

func finish_choice(options: Dictionary,word: String) -> void:
	var key := choose(options,word)
	assert(not key.is_empty(),word)
	PrintDuel.resolve(options[key])

func get_extra(s: GameState,p: int) -> Dictionary:
	return PrintDuel.zone_activation_options(s,p,c("M9-23"),"extra")

func cannon_extra(p: int) -> void:
	var gun := c("M9-23")
	var wind := c("M7-68")
	var light := c("M5-85")
	var s := state(p)
	s.extra_deck[p] = [gun]
	s.graveyard[p] = [wind,light,c("M1-04")]
	check(p,"额外炮未满足两张风属性元素魔法",get_extra(s,p).is_empty(),s.graveyard[p].size())
	s.graveyard[p] = [wind,wind,light,c("M1-04")]
	var first := get_extra(s,p)
	var second := next_step(first,"墓地1")
	var third := next_step(second,"墓地2")
	var places := next_step(third,"墓地3")
	check(p,"额外炮逐步选择不重复且尚未移动任何牌","元素" in gun.subtypes and gun.is_extra_deck and first.size() == 2 and second.size() == 1 and third.size() == 1 and places.size() == 6 and s.graveyard[p].size() == 4,places.size())
	finish_choice(places,"防守区2")
	var u := s.boards[p].defense_slots[1] as UnitInstance
	check(p,"额外炮规则立即放置、移出三张素材且保留优先权",u and u.card_data == gun and s.extra_deck[p].is_empty() and s.graveyard[p] == [c("M1-04")] and s.removed[p].count(wind) == 2 and light in s.removed[p] and s.has_priority(p) and s.effect_chain.items.is_empty(),s.removed[p].size())
	s = state(p)
	s.extra_deck[p] = [gun]
	s.graveyard[p] = [wind,wind,light]
	places = next_step(next_step(next_step(get_extra(s,p),"墓地1"),"墓地2"),"墓地3")
	assert(s.move_card_to_removed(p,wind,"graveyard",1))
	finish_choice(places,"防守区2")
	check(p,"最后确认时素材丢失不会再移出其他两张",s.extra_deck[p] == [gun] and s.graveyard[p] == [wind,light] and s.removed[p] == [wind],s.removed[p].size())

func cannon_field(p: int) -> void:
	var q := 1-p
	for reply: bool in [false,true]:
		var s := state(p)
		var gun := unit(s,p,"M9-23")
		var victim := unit(s,q,"M1-07")
		unit(s,q,"M1-16",1)
		var options := PrintDuel.activation_options(s,gun)
		assert(choose(options,"回卡组底 · 敌方攻2").is_empty())
		var key := choose(options,"回卡组底 · 敌方攻1")
		assert(not key.is_empty() and s.queue_chain_effect(p,gun.card_data,"field",key,options[key],false,gun))
		if reply:
			s.hand[q].append(c("M1-112"))
			var counter := play(s,q,"M1-112")
			key = choose(counter,victim.card_data.card_name)
			assert(not key.is_empty() and queue(s,q,"M1-112",{key:counter[key]}))
		settle(s)
		var token := s.boards[p].defense_slots[0] as UnitInstance
		var visible := token != null and token.card_data.card_name == "相位融合体指示物"
		var valid := choose(PrintDuel.activation_options(s,gun),"回卡组底").is_empty()
		if visible:
			valid = valid and token.current_ap == 6 and token.current_dp == 6 and token.card_data.primary_element == Enums.Element.WIND
			valid = valid and "元素" in token.card_data.subtypes
			assert(s.leave_field(token,s.graveyard[p]))
			valid = valid and token.card_data not in s.graveyard[p]
		check(p,"炮先成功回底才放置指示物",valid and visible != reply and (s.deck[q].back() == victim.card_data) != reply,[reply,visible])

func cannon_keywords(p: int) -> void:
	var q := 1-p
	var s := state(p)
	var gun := unit(s,p,"M9-23")
	unit(s,q,"M1-07")
	unit(s,q,"M1-15",1)
	unit(s,q,"M1-03",2)
	unit(s,q,"M1-65",0,DEF)
	var options := PrintDuel.activation_options(s,gun)
	var found := ["爆锤力士","游龙剑侍","热盾守卫"].all(func(word: String) -> bool: return not choose(options,word).is_empty())
	check(p,"炮按突袭、先攻、瞬间三类选择，闪现不等同瞬间",found and choose(options,"神眷骑士").is_empty(),options.keys())

func windmill_declaration(s: GameState,u: UnitInstance,target: String,first: String,second: String) -> bool:
	var options := PrintDuel.activation_options(s,u)
	var first_menu := next_step(options,target)
	var second_menu := next_step(first_menu,first)
	assert(choose(second_menu,first).is_empty())
	var label := choose(second_menu,second)
	return not label.is_empty() and s.queue_chain_effect(u.owner_id,u.card_data,"field",label,second_menu[label],false,u)

func windmill_pair(p: int) -> void:
	var q := 1-p
	var s := state(p)
	var windmill := unit(s,p,"SF-10")
	var target := unit(s,p,"M1-65",1)
	s.graveyard[p] = [c("M1-08")]
	s.graveyard[q] = [c("M1-04")]
	var fired := windmill_declaration(s,windmill,"神眷骑士","对方墓地1","己方墓地1")
	var stayed := target in s.boards[p].face_up_units()
	var before := s.graveyard[p].size() == 1 and s.graveyard[q].size() == 1
	settle(s)
	var metadata := windmill.card_data.card_name == "风车少女" and windmill.card_data.is_unique_on_field
	var moved := s.graveyard[p] == [target.card_data] and s.graveyard[q].is_empty()
	moved = moved and s.deck[p].back() == c("M1-08") and s.deck[q].size() == 11
	check(p,"风车少女入链前三对象齐备，分送拥有者卡组底",metadata and fired and stayed and before and moved,s.graveyard[p].size())

func windmill_response(p: int) -> void:
	var q := 1-p
	for mode: String in ["失去前段","失去后段","来源离场","无效破坏"]:
		var s := state(p)
		var windmill := unit(s,p,"SF-10")
		var victim := unit(s,p,"M13-07" if mode == "无效破坏" else "M1-65",1)
		s.graveyard[p] = [c("M1-08"),c("M1-04")]
		assert(windmill_declaration(s,windmill,victim.card_data.card_name,"墓地1","墓地2"))
		match mode:
			"失去前段": assert(s.leave_field(victim,s.hand[p]))
			"失去后段": assert(s.move_card_to_removed(p,c("M1-08"),"graveyard"))
			"来源离场":
				s.hand[q] = [c("G2-249")]
				var options := play(s,q,"G2-249")
				var key := choose(options,windmill.card_data.card_name)
				assert(not key.is_empty() and queue(s,q,"G2-249",{key:options[key]}))
		settle(s)
		if mode == "无效破坏": finish_choice(PrintDuel.leave_trigger_options(s),"无效此次破坏")
		var decks := {"失去前段":10,"失去后段":11,"来源离场":12,"无效破坏":10}
		var stays := victim in s.boards[p].face_up_units()
		check(p,"风车少女的前后目标及破坏状态 · "+mode,s.deck[p].size() == decks[mode] and stays == (mode == "无效破坏"),[s.deck[p].size(),stays])

func windmill_duplicate(p: int) -> void:
	var s := state(p)
	var windmill := unit(s,p,"SF-10")
	var victim := unit(s,p,"M1-04",1)
	s.graveyard[p] = [victim.card_data,victim.card_data]
	assert(windmill_declaration(s,windmill,victim.card_data.card_name,"墓地2","墓地1"))
	settle(s)
	check(p,"风车少女保留刚被这次破坏送墓的同印副本",s.graveyard[p] == [victim.card_data] and s.deck[p].size() == 12,s.graveyard[p].size())

func windmill_ammunition(p: int) -> void:
	var s := state(p)
	var u := unit(s,p,"SF-10")
	var magic := c("M4-69")
	s.graveyard[p] = [c("M1-08"),c("M1-04")]
	assert(s.boards[p].place_magic(magic,1))
	assert(windmill_declaration(s,u,"魔法区2","墓地2","墓地1"))
	settle(s)
	check(p,"风车少女可毁我方魔法并按所选先后放牌",s.graveyard[p] == [magic] and s.deck[p].slice(10) == [c("M1-04"),c("M1-08")],s.graveyard[p].size())
