extends "res://tools/audit_priority_rules.gd"

func plant(s: GameState,p: int) -> UnitInstance:
	s.hand[p] = [c("M14-18")]
	assert(PrintDuel.deploy(s,p,c("M14-18"),ATK,2,true,[],true))
	var u: UnitInstance = s.boards[p].attack_slots[2]
	assert(u.face_down)
	return u

func pick(s: GameState,p: int,label: String) -> void:
	assert(not s.pending_leave_triggers.is_empty() and s.pending_leave_triggers[0].owner_id == p)
	var options := PrintDuel.leave_trigger_options(s)
	for key: String in options:
		if key.begins_with(label):
			var action: Callable = options[key]
			PrintDuel.resolve(action)
			PrintDuel.resolve(action) # 旧回调不能重复扣血、盖放或移动卡牌
			return
	assert(false,str(options.keys()))

func battle(p: int) -> void:
	var q := 1-p
	for save: bool in [true,false]:
		var s := state(p)
		var u := plant(s,p)
		s.active_player_id = q
		s.player_hp[p] = 1
		var a := unit(s,q,"M1-04")
		assert(CombatResolver.preview_attack(s,a,FACE,0).success and s.pending_leave_triggers.is_empty())
		var report := CombatResolver.resolve_combat(s,a,FACE,0,null,false)
		assert(report.success and not s.is_game_over and s.player_hp[p] == 1)
		pick(s,p,"翻开" if save else "不发动")
		assert(u.face_down != save and s.is_game_over != save and s.pending_leave_triggers.is_empty())
		assert(report.opponent_remaining_hp == int(save) and a.attacks_performed_this_turn == 1)
		s = state(p)
		u = plant(s,p)
		s.active_player_id = q
		a = unit(s,q,"M1-77")
		var d := unit(s,p,"M1-04")
		report = CombatResolver.resolve_combat(s,a,ATTACK,0,null,false)
		pick(s,p,"翻开" if save else "不发动")
		if not save: pick(s,p,"翻开") # 只防突袭溢出
		assert(s.player_hp[p] == 30 and report.piercing_damage_dealt == 0)
		assert(report.defender_destroyed != save and report.counter_damage_to_attacker == (3 if save else 0))
		assert((d.card_data in s.graveyard[p]) != save and not u.face_down)
		s = state(p)
		u = plant(s,p)
		a = unit(s,p,"M1-08")
		d = unit(s,q,"M1-04")
		report = CombatResolver.resolve_combat(s,a,ATTACK,0,null,false)
		pick(s,p,"翻开")
		assert(a.current_dp == 4 and report.counter_damage_to_attacker == 0 and report.defender_destroyed)
		pick(s,p,"重新盖放" if save else "不发动")
		assert(u.face_down == save)
		if save:
			DamageResolver.deal(s,a,2,unit(s,q,"M1-04"))
			pick(s,p,"翻开")
			assert(not u.face_down and a.current_dp == 4 and s.pending_leave_triggers.is_empty())

func spells(p: int) -> void:
	var q := 1-p
	for kind: String in ["player","unit","instant"]:
		var s := state(p)
		var u := plant(s,p)
		var ally := unit(s,p,"M1-03")
		var spell := c("G1-10" if kind=="instant" else "M1-98")
		s.hand[q] = [spell]
		if kind=="instant": assert(s.begin_priority_window(q))
		else: s.active_player_id = q
		var menu := PrintDuel.player_choices(s,q,spell,null)
		var action := PrintDuel.cast.bind(s,q,spell,ally) if kind=="unit" else menu.values()[0] as Callable
		assert(s.queue_chain_effect(q,spell,"hand","伤害",action,kind=="instant"))
		settle(s)
		assert(u.face_down and s.player_hp[p] == 30 and ally.current_dp == 3)
		pick(s,p,"翻开")
		assert(not u.face_down and s.player_hp[p] == 30 and ally.current_dp == 3)
		assert(s.pending_unit_damage_triggers.is_empty() and s.pending_leave_triggers.is_empty())
	var s := state(p)
	var u := plant(s,p)
	s.apply_damage_to_player(p,1,false,p)
	s.apply_damage_to_player(p,1,true,q)
	assert(s.player_hp[p] == 28 and s.pending_leave_triggers.is_empty())
	var ally := unit(s,p,"M1-03")
	var enemy := unit(s,q,"M1-04")
	DamageResolver.deal(s,ally,2,enemy)
	pick(s,p,"不发动")
	assert(ally.current_dp == 1 and s.pending_unit_damage_triggers.size() == 1)
	DamageResolver.deal(s,ally,2,enemy)
	pick(s,p,"不发动")
	assert(ally.card_data in s.graveyard[p])
	while s.stones[p].has(c("MS-WATER")): s.take_stone(p,s.stones[p].find(c("MS-WATER")))
	s.apply_damage_to_player(p,3,false,q)
	assert(s.player_hp[p] == 25 and s.pending_leave_triggers.is_empty() and u.face_down)

func run() -> void:
	CardDatabase.initialize()
	for p in 2:
		battle(p)
		spells(p)
		dragon(p)
	print("PASS 洛克·内斯双座防伤与重新盖放")
	quit()

func dragon(p: int) -> void:
	var q := 1-p
	for mode: String in ["guard","attacked","lethal","pass","own","lock","short","unique","cancel","full","immune","protected"]:
		var s := state(p)
		var u := plant(s,p)
		s.player_hp[p] = 20
		s.extra_deck[p] = [c("M14-19")]
		s.graveyard[p] = [c("SP-155"),c("M1-04")]
		if mode != "own": s.active_player_id = q
		var foe := unit(s,q,"M14-40" if mode=="protected" else ("M1-77" if mode=="lethal" else "M1-04"))
		if mode=="full":
			for i in 3:
				unit(s,p,"M1-04",i,DEF)
				if i < 2: unit(s,p,"M1-04",i)
		if mode=="lock": unit(s,p,"M9-28")
		if mode=="unique": unit(s,p,"M14-19")
		if mode=="short":
			while s.mana_count(p,Enums.Element.WATER)>1: s.take_stone(p,s.stones[p].find(c("MS-WATER")))
		if mode in ["attacked","lethal"]:
			assert(CombatResolver.resolve_combat(s,foe,ATTACK,2,null,false).success)
		else:
			s.apply_damage_to_player(p,4,false,q)
			pick(s,p,"翻开")
		assert(not u.face_down)
		var opts := PrintDuel.leave_trigger_options(s)
		if mode in ["lethal","lock","short","unique","own"]:
			assert(opts.is_empty() and s.removed[p].is_empty(),mode)
			continue
		assert(opts.size()==2,mode)
		if mode=="pass":
			pick(s,p,"不发动")
			assert(s.removed[p].is_empty() and s.extra_deck[p].size()==1)
			continue
		var slots := PrintDuel.resolve(opts.values()[0])
		assert(slots.size()==(2 if mode=="full" else 7) and s.removed[p].is_empty())
		var label := "沧龙进入攻击区 3" if mode=="full" else "沧龙进入防守区 1"
		if mode=="cancel":
			PrintDuel.resolve(slots["不发动 · 取消移出"])
			assert(s.removed[p].is_empty() and s.extra_deck[p].size()==1)
			continue
		PrintDuel.resolve(slots[label])
		assert(s.removed[p].size()==2 and c("SP-155") in s.removed[p] and u.card_data in s.removed[p])
		assert(s.extra_deck[p].is_empty() and s.hand[p].size()==1 and s.deck[p].size()==9)
		assert(s.boards[p].has_unit_named(c("M14-19").card_name))
		if mode=="immune":
			foe.temporary_opponent_immunity = true
			assert(PrintDuel.leave_trigger_options(s).is_empty() and s.player_hp[p]==20)
		elif mode=="protected":
			pick(s,p,"破坏攻1")
			assert(s.player_hp[p]==20)
			pick(s,q,"无效此次破坏")
			assert(s.player_hp[p]==20 and foe in s.boards[q].face_up_units())
		elif mode=="attacked":
			unit(s,q,"M1-29",1)
			pick(s,p,"破坏攻2")
			assert(c("M1-29") in s.graveyard[q] and s.player_hp[p]==26)
		else:
			pick(s,p,"破坏攻1")
			assert(foe.card_data in s.graveyard[q] and s.player_hp[p]==26)
