extends "res://tools/audit_priority_rules.gd"

func pick(s: GameState,p: int,label: String) -> void:
	assert(not s.pending_leave_triggers.is_empty() and s.pending_leave_triggers[0].owner_id == p)
	var options := PrintDuel.leave_trigger_options(s)
	for key: String in options:
		if label in key:
			var action: Callable = options[key]
			PrintDuel.resolve(action)
			PrintDuel.resolve(action)
			return
	assert(false,str(options.keys()))

func annwyn(p: int) -> void:
	var q := 1-p
	var arm := c("SP-21")
	assert(arm.has_soul_arm and arm.total_cost == 7 and arm.attack_power == 2 and arm.defense_power == 5)
	for zone: String in ["hand","graveyard"]:
		var s := state(q)
		s.mana_zone[p] = [Enums.Element.WIND,Enums.Element.WIND,Enums.Element.FIRE]
		s.hand[p] = [arm]
		s.get(zone)[p].append(c("KS-34"))
		var a := unit(s,q,"M1-77")
		var report := CombatResolver.resolve_combat(s,a,FACE,0,null,false)
		assert(report.success and s.player_hp[p] == 30)
		pick(s,p,"手牌" if zone == "hand" else "墓地")
		pick(s,p,"防守区2")
		assert(PrintDuel.leave_trigger_options(s).size() == 5 and arm in s.hand[p])
		pick(s,p,"对方承受 4 点")
		var host: UnitInstance = s.boards[p].defense_slots[1]
		assert(host and host.card_data == c("KS-34") and host.attached_arms[0].card == arm)
		assert(host.current_ap == 4 and host.current_dp == 7 and s.hand[p].is_empty() and s.graveyard[p].is_empty())
		assert(s.player_hp[p] == 29 and s.player_hp[q] == 26 and report.damage_dealt == 1 and report.damage_to_attacking_player == 4)
		assert(not s.used.has("soul_arm_%d" % p))
		assert(not host.allows_effect(q,c("AS-01")) and not host.allows_effect(p,c("M1-98")) and host.allows_effect(q,arm))
		s.hand[p] = [arm,c("KS-34")]
		s.apply_damage_to_player(p,3,false,q)
		assert(s.pending_leave_triggers.is_empty() and s.player_hp[p] == 26)
	for mode: String in ["ally","own","short","color","expensive","full","pass","stale","small","partial","ai"]:
		var s := state(q)
		var knight := c("AS-01" if mode=="expensive" else "KS-34")
		s.hand[p] = [arm,knight]
		if mode == "ally":
			var target := unit(s,p,"M1-08")
			DamageResolver.deal(s,target,2,unit(s,q,"M1-04"))
			assert(s.pending_leave_triggers.is_empty() and target.current_dp==2)
			continue
		if mode=="full":
			for i in 3:
				unit(s,p,"M1-04",i)
				unit(s,p,"M1-04",i,DEF)
		if mode=="short": s.mana_zone[p] = [Enums.Element.WIND,Enums.Element.WIND]
		if mode=="color": s.mana_zone[p] = [Enums.Element.WIND,Enums.Element.WATER,Enums.Element.WATER]
		s.apply_damage_to_player(p,2,true,p if mode=="own" else q)
		if mode in ["own","short","color","expensive","full"]:
			assert(s.pending_leave_triggers.is_empty() and s.player_hp[p] == 28,mode)
			continue
		if mode=="ai":
			for i in 3: PrintDuel.resolve_ai_leave_trigger(s)
			assert(s.player_hp[p]==30 and s.player_hp[q]==28)
			continue
		pick(s,p,"永生之鞘")
		pick(s,p,"攻击区3")
		assert(PrintDuel.leave_trigger_options(s).size()==3)
		if mode=="stale": unit(s,p,"M1-04",2)
		pick(s,p,"不发动" if mode=="pass" else ("对方承受 1" if mode=="partial" else "对方承受 2"))
		if mode in ["stale","pass"]:
			assert(s.player_hp[p]==28 and s.player_hp[q]==30 and s.hand[p].size()==2,mode)
		else:
			assert(s.player_hp[p]==(29 if mode=="partial" else 30) and s.player_hp[q]==(29 if mode=="partial" else 28))
		assert(s.pending_leave_triggers.is_empty())

func run() -> void:
	CardDatabase.initialize()
	for p in 2:
		annwyn(p)
		cheng(p)
		wolf(p)
		xiahou(p)
		nettle(p)
		combined(p)
		online_guard(p)
	print("PASS 双座伤害时点")
	quit()

func cheng(p: int) -> void:
	var q := 1-p
	for mode: String in ["spirit","magic","vehicle","pass","empty","suppressed","own","combat","backup","pierce"]:
		var s := state(q)
		var u := unit(s,p,"M8-37")
		var a := unit(s,q,"M1-77")
		if mode=="empty": s.deck[q].clear()
		if mode=="suppressed": u.effects_suppressed_this_turn = true
		if mode in ["magic","backup"]: s.deck[q][0] = c("M1-98")
		if mode=="vehicle": s.deck[q][0] = c("M1-29")
		if mode=="backup": unit(s,p,"M14-18",1).face_down = true
		if mode=="pierce": a.temporary_unpreventable = true
		var report := {}
		if mode=="combat": report = CombatResolver.resolve_combat(s,a,ATTACK,0,null,false)
		else: DamageResolver.deal(s,u,2,unit(s,p,"M1-04",1) if mode=="own" else a)
		if mode in ["empty","suppressed"]:
			assert(u.current_dp==2 and s.pending_leave_triggers.is_empty())
			continue
		assert(u.current_dp==4 and s.hand[p].is_empty() and s.deck[q].size()==10)
		pick(s,p,"不发动" if mode=="pass" else "程咬金 · 舍弃")
		if mode=="backup": pick(s,p,"翻开")
		var success := mode in ["spirit","own","combat","pierce"]
		assert(s.hand[p].size()==int(success) and s.graveyard[q].size()==int(mode!="pass")+int(mode=="combat"),mode)
		assert(u.current_dp==(4 if mode in ["spirit","own","combat","backup"] else 2) and s.pending_leave_triggers.is_empty(),mode)
		if mode=="combat": assert(report.counter_damage_to_attacker==4 and report.piercing_damage_dealt==0 and s.player_hp[p]==30)

func wolf(p: int) -> void:
	var q := 1-p
	var s := state(p)
	var magic := c("M1-135")
	s.hand[p] = [magic]
	assert(queue(s,p,magic.id,play(s,p,magic.id)))
	settle(s)
	assert(magic in s.boards[p].magic_slots and s.hand[p].is_empty())
	s.active_player_id = q
	var a := unit(s,q,"M1-04")
	var report := CombatResolver.resolve_combat(s,a,FACE,0,null,false)
	assert(report.damage_dealt==3 and report.opponent_remaining_hp==27 and s.player_hp[p]==27)
	pick(s,p,"狼血沸腾")
	assert(s.player_hp[p]==29 and s.pending_leave_triggers.is_empty())
	s.apply_damage_to_player(p,1,false,p)
	pick(s,p,"狼血沸腾")
	assert(s.player_hp[p]==30)
	s.player_hp[p] = 18
	s.used["M13-27:next:%d" % p] = true
	s.apply_damage_to_player(p,4,false,q)
	assert(s.player_hp[p]==18)
	var guard := unit(s,p,"M14-18",2)
	guard.face_down = true
	s.apply_damage_to_player(p,4,false,q)
	pick(s,p,"翻开")
	assert(s.player_hp[p]==18)
	var plague := unit(s,q,"G2-132",1)
	s.apply_damage_to_player(p,5,false,q)
	pick(s,p,"狼血沸腾")
	assert(s.player_hp[p]==13)
	plague.effects_suppressed_this_turn = true
	s.apply_damage_to_player(p,5,false,q)
	pick(s,p,"狼血沸腾")
	assert(s.player_hp[p]==10)
	var wolf_unit := unit(s,p,"M1-89")
	s.active_player_id = p
	report = CombatResolver.resolve_combat(s,wolf_unit,ATTACK,0,null,false)
	for i in 4:
		if s.pending_leave_triggers.is_empty(): break
		PrintDuel.resolve_ai_leave_trigger(s)
	assert(report.defender_destroyed and s.hand[p].size()==1)
	assert(s.leave_field(plague,s.hand[q],wolf_unit) and s.hand[p].size()==1)
	var vehicle := unit(s,q,"M1-29")
	assert(s.leave_field(vehicle,s.graveyard[q],wolf_unit,false,true) and s.hand[p].size()==1)
	s.apply_damage_to_player(p,30,false,q)
	assert(s.is_game_over and s.player_hp[p]==0)

func xiahou(p: int) -> void:
	var q := 1-p
	var s := state(p)
	var u := unit(s,p,"P1-04")
	var foe := unit(s,q,"M1-04")
	var report := CombatResolver.resolve_combat(s,u,ATTACK,0,null,false)
	assert(report.success and u.current_dp==3 and u.immune_to_opponent_effects() and u.can_attack())
	assert(u.get_max_attacks_per_turn()==2 and not u.allows_effect(q,c("M1-98")) and u.allows_effect(p,c("M1-98")))
	assert(strike(s,u) and not strike(s,u))
	# 同一回合再受到我方伤害，可以再攻击一次。
	DamageResolver.deal(s,u,1,unit(s,p,"M1-03",1))
	assert(u.get_max_attacks_per_turn()==3 and strike(s,u) and not strike(s,u))
	s.current_phase = Enums.Phase.END_EFFECTS
	s.complete_end_effects()
	assert(u.get_max_attacks_per_turn()==1 and not u.immune_to_opponent_effects())
	s = state(q)
	u = unit(s,p,"P1-04")
	foe = unit(s,q,"M1-04")
	var guard := unit(s,p,"M14-18",1)
	guard.face_down = true
	DamageResolver.deal(s,u,1,foe)
	pick(s,p,"翻开")
	assert(u.get_max_attacks_per_turn()==1 and not u.immune_to_opponent_effects())
	u.effects_suppressed_this_turn = true
	DamageResolver.deal(s,u,1,foe)
	assert(u.current_dp==5 and not u.immune_to_opponent_effects() and u.temporary_max_attacks_per_turn==0)
	u.effects_suppressed_this_turn = false
	DamageResolver.deal(s,u,1,foe)
	assert(u.current_dp==4 and u.immune_to_opponent_effects() and u.get_max_attacks_per_turn()==2)

func nettle(p: int) -> void:
	var q := 1-p
	for mode: String in ["three","four","five","pass","own","sealed","combat","overflow","unpreventable","backup","effect"]:
		var s := state(q)
		var flower := unit(s,p,"M14-24")
		var foe := unit(s,q,"M1-77")
		if mode=="sealed": flower.effects_suppressed_this_turn = true
		if mode=="backup": unit(s,p,"M14-18",1).face_down = true
		if mode=="unpreventable": foe.temporary_unpreventable = true
		var report := {}
		var amount := 3 if mode=="three" else (4 if mode=="four" else 5)
		if mode in ["combat","overflow"]:
			if mode=="overflow": foe.current_ap = 16
			report = CombatResolver.resolve_combat(s,foe,ATTACK,0,null,false)
			assert(report.success)
		elif mode=="effect":
			var opts := PrintDuel.damage_options(s,q,5,false,true,false)
			PrintDuel.resolve(opts.values()[0])
		else:
			DamageResolver.deal(s,flower,amount,unit(s,p,"M1-04",1) if mode=="own" else foe)
		if mode in ["three","own","sealed"]:
			assert(s.pending_leave_triggers.is_empty() and s.player_hp[q]==30 and flower.current_dp==10-amount,mode)
			continue
		assert(flower.current_dp==10 and s.player_hp[q]==30)
		pick(s,p,"不发动" if mode=="pass" else "荨麻 · 对方承受 4 点")
		if mode=="backup": pick(s,p,"翻开")
		assert(s.player_hp[q]==(30 if mode=="pass" else 26) and s.pending_leave_triggers.is_empty(),mode)
		if mode=="overflow":
			assert(report.defender_destroyed and report.piercing_damage_dealt==2 and s.player_hp[p]==28)
		else:
			var remaining := 5 if mode=="pass" else (0 if mode=="backup" else amount-4)
			assert(flower.current_dp==10-remaining,mode)
			if mode=="combat": assert(report.damage_to_defender==1 and report.damage_to_attacking_player==4)

func combined(p: int) -> void:
	var q := 1-p
	var s := state(q)
	s.hand[p] = [c("SP-21"),c("DF-33")]
	var u := unit(s,p,"M14-18",1)
	u.face_down = true
	assert(s.boards[p].add_magic(c("M1-135")))
	s.player_hp[p] = 14
	s.destiny_sea_active[p] = true
	s.destiny_sea[p] = [c("M14-40")]
	var report := CombatResolver.resolve_combat(s,unit(s,q,"M1-77"),FACE,0,null,false)
	assert(PrintDuel.leave_trigger_options(s).size()==3)
	pick(s,p,"永生之鞘")
	pick(s,p,"攻击区1")
	pick(s,p,"对方承受 4")
	assert(s.pending_leave_triggers[0].kind == PrintDuel.DamageWindow.EVENT)
	pick(s,p,"翻开")
	# 只剩一点也能选择防止。既不治疗，也不触发生命之泉。
	assert(s.player_hp[q]==26 and s.player_hp[p]==14 and report.damage_dealt==0)
	assert(not u.face_down and s.pending_leave_triggers.is_empty())
	assert(s.boards[p].attack_slots[0].card_data==c("DF-33"))
	s.apply_damage_to_player(p,3,false,q)
	pick(s,p,"狼血沸腾")
	assert(s.player_hp[p]==13 and s.pending_leave_triggers.size()==1 and s.pending_leave_triggers[0].kind=="sea")
	# 热盾守卫的正向对照，实际受伤仍能选择玩家结算一次。
	s = state(q)
	u = unit(s,p,"M1-03")
	DamageResolver.deal(s,u,2,unit(s,q,"M1-04"))
	var options := PrintDuel.damage_trigger_options(s,p)
	assert(options.size()==3)
	PrintDuel.resolve(options.values()[0])
	assert(s.player_hp[q]==29 and s.pending_unit_damage_triggers.is_empty())

## 房间裁判只能把盖放、手牌、战位和承受点数的实际选项发给受伤一方。
func online_guard(p: int) -> void:
	var d := preload("res://tools/wheel/engine/Match.gd").new()
	var s := d.s
	var q := 1-p
	s.current_turn = 3
	s.current_phase = Enums.Phase.ACTION
	s.print_mode = true
	s.manual_damage_queue = true
	s.active_player_id = q
	s.mana_zone[p] = [Enums.Element.WIND,Enums.Element.WIND,Enums.Element.WATER]
	s.hand[p] = [c("SP-21"),c("KS-34")]
	unit(s,p,"M14-18",1).face_down = true
	s.apply_damage_to_player(p,5,false,q)
	d.advance()
	for label: String in ["永生之鞘","攻击区1","对方承受 4 点","翻开攻击区"]:
		assert(d.actor==p and d.view(q).actions.is_empty() and d.view(-1).actions.is_empty())
		assert("M14-18" not in JSON.stringify(d.view(q)))
		if s.hand[p].size()==2: assert("SP-21" not in JSON.stringify(d.view(q)))
		var index := -1
		for i in d.actions.size():
			if label in d.actions[i].text: index = i
		assert(index>=0,label)
		var version := d.step
		assert(d.play(q,version,index)!="" and d.play(p,version,index)=="")
		assert(d.play(p,version,index)!="")
	assert(s.player_hp[p]==30 and s.player_hp[q]==26 and s.pending_leave_triggers.is_empty())
	d.dispose()
