extends "res://tools/audit_priority_rules.gd"

const JX_SPELL := "JX-14"
const JX_HERO := "JX-02"
const TOMBSTONE := "JX-10"

func run() -> void:
	CardDatabase.initialize()
	for p in 2:
		tang_discard(p)
		tang_damage(p)
		sword_discard(p)
		sword_turn(p)
		sword_departure(p)
	print("JX_ADJUSTMENTS ",checked," 差异 ",failed)
	quit(1 if checked != 44 or failed else 0)

func choice(options: Dictionary,word: String) -> String:
	for title: String in options:
		if word in title: return title
	return ""

func event(s: GameState,p: int,word: String) -> void:
	assert(not s.pending_leave_triggers.is_empty() and s.pending_leave_triggers[0].owner_id == p)
	var options := PrintDuel.leave_trigger_options(s)
	var label := choice(options,word)
	assert(not label.is_empty(),str(options.keys()))
	var action: Callable = options[label]
	PrintDuel.resolve(action)
	PrintDuel.resolve(action)

func activate_hero(s: GameState,u: UnitInstance) -> bool:
	var opts := PrintDuel.activation_options(s,u)
	var label := choice(opts,"舍弃一张唐门")
	return not label.is_empty() and s.queue_chain_effect(u.owner_id,u.card_data,"field",label,opts[label],false,u)

func tang_discard(p: int) -> void:
	var q := 1-p
	var s := state(p)
	var u := unit(s,p,JX_HERO)
	s.hand[p] = [c(JX_SPELL)]
	var denied := not activate_hero(s,u)
	s.hand[p] = [c(JX_SPELL),c(TOMBSTONE)]
	assert(activate_hero(s,u))
	var held: bool = c(TOMBSTONE) in s.hand[p] and s.graveyard[p].is_empty()
	settle(s)
	var dropped: bool = c(TOMBSTONE) in s.graveyard[p] and s.hand[p] == [c(JX_SPELL),c("M1-04")]
	check(p,"司马狂援引唐门卡牌，魔法合法且结算才舍弃抽一",denied and held and dropped and not activate_hero(s,u),s.graveyard[p].size())
	s = state(p)
	u = unit(s,p,JX_HERO)
	s.hand[p] = [c("JX-03")]
	assert(activate_hero(s,u))
	s.hand[q] = [c("G2-249")]
	var options := play(s,q,"G2-249")
	var label := choice(options,u.card_data.card_name)
	assert(not label.is_empty() and queue(s,q,"G2-249",{label:options[label]}))
	settle(s)
	check(p,"司马狂来源离场后已起动效果仍结算",s.graveyard[p] == [u.card_data,c("JX-03")] and s.deck[p].size() == 9,s.graveyard[p].size())
	s = state(p)
	u = unit(s,p,JX_HERO)
	s.hand[p] = [c("JX-03")]
	assert(activate_hero(s,u))
	assert(s.move_card_to_removed(p,c("JX-03")))
	settle(s)
	check(p,"结算时唐门牌已离手则不能抽牌",s.deck[p].size() == 10 and not activate_hero(s,u),s.deck[p].size())

func tang_damage(p: int) -> void:
	var q := 1-p
	for combat: bool in [true,false]:
		var s := state(p)
		var u := unit(s,p,JX_HERO)
		var ally := unit(s,p,"M1-11",1)
		unit(s,q,"M1-28",0,DEF)
		if combat:
			var hit := CombatResolver.resolve_combat(s,u,GUARD,0,null,false)
			assert(hit.success)
		else:
			DamageResolver.from_unit_to_player(s,q,3,u)
		var correct: bool = s.pending_leave_triggers.size() == 1 and s.pending_leave_triggers[0].owner_id == p
		var options := PrintDuel.leave_trigger_options(s)
		var any_boat := not choice(options,"蓝海豚").is_empty()
		event(s,p,ally.card_data.card_name)
		check(p,"司马狂可因任何实际伤害触发，只能选战魂且附伤不递归",correct and not any_boat and ally.current_dp == 3 and s.pending_leave_triggers.is_empty(),[combat,ally.current_dp])
	var s := state(p)
	var u := unit(s,p,JX_HERO)
	unit(s,p,"M1-11",1)
	s.used["prevent_player_dmg%d" % q] = true
	DamageResolver.from_unit_to_player(s,q,2,u)
	check(p,"伤害完全防止不触发司马狂",s.pending_leave_triggers.is_empty() and s.player_hp[q] == 30,s.player_hp[q])
	s = state(p)
	u = unit(s,p,JX_HERO)
	var victim := unit(s,q,"M1-11")
	DamageResolver.from_unit_to_player(s,q,2,u)
	# 模拟已经完成的控制权交接，验证先前登记的效果仍由原控制方完成。
	s.boards[p].remove_unit(ATK,0)
	u.original_owner_id = p
	u.owner_id = q
	u.slot_index = 1
	assert(s.boards[q].place_unit(u,ATK,1))
	victim.temporary_own_immunity = true
	event(s,p,victim.card_data.card_name)
	check(p,"触发后控制权易手仍以登记时控制者结算",victim.current_dp == 3,victim.current_dp)
	s = state(p)
	u = unit(s,p,JX_HERO)
	victim = unit(s,q,"M1-11")
	DamageResolver.from_unit_to_player(s,q,2,u)
	var options := PrintDuel.leave_trigger_options(s)
	var label := choice(options,victim.card_data.card_name)
	assert(not label.is_empty() and s.leave_field(victim,s.hand[q]))
	var later := unit(s,q,"M1-11")
	PrintDuel.resolve(options[label])
	check(p,"原目标离场后同位新副本不会承受附伤",later.current_dp == later.max_dp and s.pending_leave_triggers.is_empty(),later.current_dp)

func sword_discard(p: int) -> void:
	var q := 1-p
	for mode: String in ["剑侠","非剑侠","少暗","坟墓丢失","离墓后回到原位"]:
		var s := state(q)
		var spell := c(JX_SPELL)
		var source := unit(s,q,"M1-04" if mode == "非剑侠" else "JX-04")
		while s.stones[p].size() > 0: s.take_stone(p,0)
		s.add_stone(p,c("MS-FIRE"))
		s.add_stone(p,c("MS-DARK"))
		s.add_stone(p,c("MS-FIRE" if mode == "少暗" else "MS-DARK"))
		assert(not s.can_pay_hand(p,spell))
		var stones := s.stones[p].size()
		s.graveyard[p] = [spell]
		s.hand[p] = [spell]
		# 以真实连锁结算一个已指定舍弃动作。测试剑侠来源归属，不补写 JX-04 的其他能力。
		var discard := s.discard_card.bind(p,spell,"hand",0)
		assert(s.queue_chain_effect(q,source.card_data,"field","测试手牌舍弃来源",discard,false,source))
		assert(s.hand[p] == [spell])
		settle(s)
		var known: bool = s.graveyard[p].size() == 2 and s.graveyard[p][0] == spell and s.graveyard[p][1] != spell
		if mode in ["坟墓丢失","离墓后回到原位"]:
			assert(s.move_card_to_removed(p,s.graveyard[p][1],"graveyard",1))
		if mode == "离墓后回到原位": s.graveyard[p].append(s.removed[p].pop_back())
		var offered := PrintDuel.leave_trigger_options(s)
		var valid := mode == "剑侠"
		if valid:
			assert(not s.pending_leave_triggers.is_empty() and s.pending_leave_triggers[0].owner_id == p)
			event(s,p,"魔法区2")
		var placed := s.boards[p].magic_slots[1] as CardData
		var only_old: bool = s.graveyard[p][0] == spell and s.graveyard[p].size() == (1 if valid or mode == "坟墓丢失" else 2)
		check(p,"兰摧玉折按剑侠来源、暗2无1和新舍弃副本规则放置 · "+mode,
			known and (not offered.is_empty()) == valid and (placed != null) == valid and only_old and s.stones[p].size() == stones,
			[offered.size(),s.graveyard[p].size()])

func sword_turn(p: int) -> void:
	var q := 1-p
	for active: int in [p,q]:
		var s := state(active)
		assert(s.boards[p].place_magic(c(JX_SPELL),0))
		s.start_turn()
		check(p,"兰摧玉折的回合开始伤害归魔法控制者",s.player_hp[q] == 28 and s.player_hp[p] == 30 and s.pending_turn_start.is_empty(),[active,s.player_hp])
	var s := state(q)
	assert(s.boards[p].place_magic(c(JX_SPELL),0))
	var guard := unit(s,q,"M14-18",0,DEF)
	guard.face_down = true
	s.start_turn()
	var paused := s.player_hp[q] == 30 and not s.effect_chain.is_open and not s.pending_turn_start.is_empty()
	event(s,q,"翻开")
	check(p,"持续魔法的黑暗伤害可被防止，防止选择完成后才开抽牌优先权",
		paused and s.player_hp[q] == 30 and s.effect_chain.is_open and s.pending_turn_start.is_empty(),s.player_hp[q])

func sword_departure(p: int) -> void:
	var q := 1-p
	for mode: String in ["外来回顶","自己的效果","低费魔法","它自己","宿主离场","规则移除"]:
		var s := state(p if mode == "自己的效果" else q)
		var observer := c(JX_SPELL)
		assert(s.boards[p].place_magic(observer,0))
		var subject := observer if mode == "它自己" else c("M4-69" if mode == "低费魔法" else "M3-104")
		var expected := mode in ["外来回顶","它自己","宿主离场"]
		s.hand[q] = [c("M1-07"),c("M1-08")]
		if mode == "规则移除":
			assert(s.boards[p].place_magic(subject,1))
			s.removed[p].append(s.boards[p].remove_magic(1))
		elif mode == "宿主离场":
			var host := unit(s,p,"M1-65")
			host.attached_enchantments.append({"card":subject,"owner_id":p})
			s.hand[q].append(c("G2-249"))
			var options := play(s,q,"G2-249")
			var label := choice(options,host.card_data.card_name)
			assert(not label.is_empty() and queue(s,q,"G2-249",{label:options[label]}))
			settle(s)
		else:
			if mode != "它自己": assert(s.boards[p].place_magic(subject,1))
			var actor := p if mode == "自己的效果" else q
			var spell := "ST2-42" if mode == "自己的效果" else "WD-80"
			s.hand[actor].append(c(spell))
			var options := play(s,actor,spell)
			var label := choice(options,subject.card_name)
			assert(not label.is_empty() and queue(s,actor,spell,{label:options[label]}))
			settle(s)
			assert(s.deck[p].front() == subject)
		var before: bool = s.hand[q].size() == 2 and s.pending_leave_triggers.size() == (1 if expected else 0)
		if expected: event(s,p,"舍弃所有手牌")
		check(p,"兰摧玉折只响应对方卡牌效果导致的四费以上魔法实际离场 · "+mode,
			before and s.hand[q].size() == (0 if expected else 2),[s.hand[q].size(),s.pending_leave_triggers.size()])
