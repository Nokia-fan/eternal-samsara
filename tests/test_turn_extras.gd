extends "res://tools/audit_priority_rules.gd"

## 除正反回合入口外，实际声明、让过两次、结算并核对区域变化。
const TimedMagic := preload("res://core/PrintTimedMagic.gd")
const Runtime := preload("res://core/CardEffectRuntime.gd")

func run() -> void:
	CardDatabase.initialize()
	seed(8629)
	for p in 2:
		magic_actions(p)
		unit_actions(p)
		dragon(p)
		curse_and_stone(p)
		camel(p)
		grave_rules(p)
		pirate(p)
		grants(p)
		armors(p)
		chariot(p)
		grave_enchants(p)
		hatch(p)
		theater(p)
		arthur(p)
		valkyrie(p)
		formations(p)
		erika(p)
		mage(p)
		batu(p)
		horns(p)
		blood(p)
	print("补充回合结算通过")
	quit()

func fire(s: GameState,p: int,card: CardData,zone: String,opts: Dictionary,u: UnitInstance = null,select: String = "") -> Dictionary:
	assert(not opts.is_empty(),card.id)
	var label: String = opts.keys()[0]
	if select:
		for text: String in opts:
			if select in text: label = text
		assert(select in label,select)
	assert(s.queue_chain_effect(p,card,zone,label,opts[label],s.response_player >= 0,u),card.id)
	assert(not s.pass_response_priority(s.response_player))
	assert(s.pass_response_priority(s.response_player))
	var link := s.pop_chain_effect()
	return PrintDuel.resolve(link.effect)

func finish(s: GameState) -> void:
	s.complete_chain_card()
	assert(s.effect_chain.items.is_empty())
	s.finish_chain_resolution()

func magic_actions(p: int) -> void:
	for id: String in TimedMagic.ORBS + ["KS-99"]:
		var s := state(p)
		s.hand[p] = [c(id)]
		assert(queue(s,p,id,play(s,p,id)),id)
		settle(s)
		assert(s.boards[p].magic_slots[0] == c(id),id)
		s.deck[p] = [c("M1-04"),c("M1-08")]
		var opts := Runtime.magic_activation_options(s,p,0,c(id))
		var follow := fire(s,p,c(id),"magic",opts)
		if id == "KS-99":
			assert(s.used.has("silence%d" % (1-p)) and not s.used.has("silence%d" % p))
		else:
			assert(follow.size() == 2 and s.deck[p].front() == c("M1-04"))
			assert("炎马斥候" not in EffectChain.public_label(follow.keys()[0]))
			PrintDuel.resolve(follow.values()[p])
			assert(s.deck[p][p] == c("M1-04"))
		finish(s)
		assert(Runtime.magic_activation_options(s,p,0,c(id)).is_empty())

func unit_actions(p: int) -> void:
	for id: String in ["AS-107","AS-66","SP-151","P3-X20","M13-44","PN-04","WD-59","KS-32","MR-31","ST2-14"]:
		var q := 1-p
		var enemy := id in ["M13-44","MR-31","ST2-14"]
		var s := state(q if enemy else p)
		var actor := unit(s,p,id)
		var target := unit(s,q,"M1-08")
		s.hand[q] = [c("M1-84"),c("M1-98")]
		if id == "WD-59": s.deck[p].push_front(c("AS-01"))
		if id == "KS-32":
			s.graveyard[p] = [c(id)]
			s.deck[p].append(c("M1-84"))
		if id == "AS-66": unit(s,p,"QX-37",1)
		if enemy: assert(s.begin_priority_window(p))
		if id == "ST2-14":
			s.hand[p].append(c("QX-69"))
			assert(PrintDuel.activation_options(s,actor).is_empty())
			assert(queue(s,p,"QX-69",play(s,p,"QX-69")))
			assert(not s.pass_response_priority(q))
		var opts := PrintDuel.activation_options(s,actor)
		var follow := fire(s,p,actor.card_data,"field",opts,actor,"2张" if id == "SP-151" else "")
		for step in 4:
			if follow.is_empty(): break
			follow = PrintDuel.resolve(follow.values()[0])
		assert(follow.is_empty())
		finish(s)
		match id:
			"AS-107": assert(s.used.has("silence0") and s.used.has("silence1"))
			"AS-66": assert(s.player_hp[q] == 28)
			"SP-151": assert(s.hand[q].is_empty() and s.graveyard[q].size() == 2 and s.pending_leave_triggers.is_empty())
			"P3-X20": assert(target.card_data in s.graveyard[q])
			"M13-44":
				var summoned: UnitInstance = s.boards[p].defense_slots[0]
				assert(summoned and summoned.card_data == c("M1-84") and s.hand[q].size() == 1)
				s.leave_field(summoned,s.graveyard[p])
				assert(c("M1-84") in s.graveyard[q])
			"PN-04": assert(c(id) in s.graveyard[p] and c("M1-84") in s.graveyard[q])
			"WD-59": assert(c("AS-01") in s.hand[p])
			"KS-32": assert(c(id) in s.removed[p] and c("M1-84") in s.hand[p])
			"MR-31": assert(s.curse_counters[p] == 2 and s.hand[p].size() == 1)
			"ST2-14": assert(c("QX-69") in s.hand[p] and s.player_hp[q] == 30)
		assert(PrintDuel.activation_options(s,actor).is_empty(),id)

func dragon(p: int) -> void:
	for mode: String in ["self","decline","blocked","owner","enemy_turn"]:
		var s := state(1-p if mode == "enemy_turn" else p)
		var actor := unit(s,p,"ST3-13")
		var other := unit(s,1-p,"M1-08")
		if mode == "owner": other.original_owner_id = p
		unit(s,1-p,"M1-04",1).face_down = true
		var opts := PrintDuel.entry_options(s,actor,false)
		if mode == "enemy_turn":
			assert(opts.is_empty())
			continue
		assert(opts.size() == 3)
		if mode == "blocked": other.cannot_be_moved_by_card_effect_this_turn = true
		var choice: String = "不发动" if mode == "decline" else opts.keys()[1 if mode == "self" else 0]
		PrintDuel.resolve(opts[choice])
		if mode == "self": assert(s.deck[p].front() == actor.card_data)
		elif mode == "owner": assert(s.deck[p].front() == other.card_data and s.boards[1-p].attack_slots[0] == null)
		else: assert(s.boards[1-p].attack_slots[0] == other and s.boards[p].attack_slots[0] == actor)

func curse_and_stone(p: int) -> void:
	var s := state(p)
	var spell := c("MR-80")
	s.hand[p] = [spell]
	assert(queue(s,p,spell.id,play(s,p,spell.id)))
	settle(s)
	assert(s.boards[p].magic_slots[0] == spell)
	s.curse_counters[p] = 2
	s.graveyard[p] = [c("M1-08")]
	assert(Runtime.magic_activation_options(s,p,0,spell).is_empty())
	s.graveyard[p].append_array([c("MR-31"),c("MR-32")])
	s.curse_counters[p] = 1
	assert(Runtime.magic_activation_options(s,p,0,spell).is_empty())
	s.curse_counters[p] = 4
	var opts := Runtime.magic_activation_options(s,p,0,spell)
	assert(opts.size() == 2)
	fire(s,p,spell,"magic",opts,null,"嗔")
	finish(s)
	assert(s.hand[p] == [c("MR-32")] and s.graveyard[p] == [c("M1-08"),c("MR-31")])
	assert(s.curse_counters[p] == 2 and Runtime.magic_activation_options(s,p,0,spell).is_empty())
	for color in 6:
		s = state(p)
		var stone := c("FH-105")
		s.add_stone(p,stone)
		var slot := s.stones[p].size()-1
		opts = PrintDuel.stone_options(s,p,slot)
		assert(opts.size() == 6)
		fire(s,p,stone,"mana",opts,null,["火","水","风","地","光","暗"][color])
		finish(s)
		assert(s.mana_zone[p][slot] == color and PrintDuel.stone_options(s,p,slot).is_empty())
		TurnSteps.end_turn(s)
		assert(s.mana_zone[p][slot] == stone.primary_element)

func camel(p: int) -> void:
	var s := state(p)
	var card := c("QX-37")
	s.hand[p] = [card,card]
	s.graveyard[p] = [card,card]
	for slot in 2: unit(s,p,card.id,slot,DEF)
	assert(PrintDuel.zone_activation_options(s,p,card,"hand").is_empty())
	var third := unit(s,p,card.id,2,DEF)
	var cached: Callable = PrintDuel.zone_activation_options(s,p,card,"graveyard").values()[0]
	third.face_down = true
	PrintDuel.resolve(cached)
	assert(s.graveyard[p].size() == 2 and s.boards[p].attack_slots[0] == null)
	third.face_down = false
	for zone: String in ["hand","graveyard","hand"]:
		var action: Callable = PrintDuel.zone_activation_options(s,p,card,zone).values()[0]
		assert(EffectChain.is_immediate_rule(action))
		PrintDuel.resolve(action)
		assert(s.has_priority(p) and not s.spirit_used(p))
	assert(s.hand[p].is_empty() and s.graveyard[p].size() == 1)
	assert(s.boards[p].face_up_units().size() == 6)
	s.leave_field(s.boards[p].attack_slots[0],s.hand[p])
	for zone: String in ["hand","graveyard"]:
		assert(PrintDuel.zone_activation_options(s,p,card,zone).is_empty())
	TurnSteps.end_turn(s)
	TurnSteps.pass_start(s)
	TurnSteps.end_turn(s)
	TurnSteps.pass_start(s)
	assert(not PrintDuel.zone_activation_options(s,p,card,"hand").is_empty())

func step_rule(options: Dictionary,contains_text: String = "") -> Dictionary:
	for label: String in options:
		if contains_text.is_empty() or contains_text in label:
			assert(EffectChain.is_immediate_rule(options[label]))
			return PrintDuel.resolve(options[label])
	assert(false,"目标缺失 "+contains_text+" "+str(options.keys()))
	return {}

func grave_rules(p: int) -> void:
	for id: String in ["AS-53","GT-104"]:
		for zone: String in ["graveyard","hand"]:
			var s := state(p)
			var dragon := c(id)
			var source := s.graveyard[p] if zone == "graveyard" else s.hand[p]
			source.append(dragon)
			s.graveyard[p].append_array([c("AS-59"),c("M1-13"),c("M1-04")])
			assert(PrintDuel.zone_activation_options(s,p,dragon,zone).is_empty())
			s.graveyard[p].append(dragon)
			s.mana_zone[p] = [Enums.Element.DARK]
			assert(PrintDuel.zone_activation_options(s,p,dragon,zone).is_empty())
			s.mana_zone[p].append(Enums.Element.DARK)
			var lock := unit(s,p,"M9-28")
			assert(PrintDuel.zone_activation_options(s,p,dragon,zone).is_empty())
			s.boards[p].remove_unit(ATK,0)
			assert(s.begin_priority_window(1-p))
			s.pass_response_priority(1-p)
			var opts := step_rule(PrintDuel.zone_activation_options(s,p,dragon,zone))
			for pick: String in ["AS-59","M1-13",id]: opts = step_rule(opts,pick)
			assert(s.removed[p].is_empty() and opts.size() == 6)
			var label := PrintDuel.placement_label(dragon,DEF,2)
			assert(s.boards[p].place_unit(lock,ATK,0))
			PrintDuel.resolve(opts[label])
			assert(s.removed[p].is_empty() and dragon in source)
			s.boards[p].remove_unit(ATK,0)
			step_rule(opts,PrintDuel.placement_label(dragon,ATK,1))
			assert(s.removed[p] == [c("AS-59"),c("M1-13"),dragon])
			assert(s.graveyard[p] == [c("M1-04")] and s.hand[p].is_empty())
			assert(s.boards[p].attack_slots[1].card_data == dragon and not s.spirit_used(p))
			assert(s.has_priority(p) and s.effect_chain.consecutive_passes == 0)
			s.hand[p].append(dragon)
			s.graveyard[p].append_array([dragon,dragon,dragon])
			assert(PrintDuel.zone_activation_options(s,p,dragon,"hand").is_empty())
	var s := state(p)
	var giant := c("FH-57")
	s.graveyard[p].append(giant)
	s.hand[p] = [c("M1-04")]
	assert(PrintDuel.zone_activation_options(s,p,giant,"graveyard").is_empty())
	s.hand[p].append(c("M1-04"))
	var before := s.stones[p].size()
	var opts := step_rule(PrintDuel.zone_activation_options(s,p,giant,"graveyard"))
	var last := step_rule(opts)
	assert(s.hand[p].size() == 2 and s.removed[p].is_empty())
	s.has_placed_mana_this_turn = true
	step_rule(last)
	assert(s.hand[p].size() == 2 and giant in s.graveyard[p])
	assert(PrintDuel.zone_activation_options(s,p,giant,"graveyard").is_empty())
	s.has_placed_mana_this_turn = false
	opts = PrintDuel.zone_activation_options(s,p,giant,"graveyard")
	for i in 3: opts = step_rule(opts)
	assert(s.hand[p].is_empty() and s.removed[p] == [c("M1-04"),c("M1-04")])
	assert(s.graveyard[p].is_empty() and s.stones[p].size() == before+1 and s.stones[p].back() == giant)
	assert(not s.can_place_mana(p) and s.mana_zone[p].back() == giant.primary_element)

func pirate(p: int) -> void:
	for mode: String in ["ok","occupied","missing","mana"]:
		var s := state(p)
		var ship := unit(s,p,"FH-22")
		s.hand[p] = [c("M1-04")]
		assert(PrintDuel.activation_options(s,ship).is_empty())
		s.hand[p].append(c("M1-27"))
		var mana := s.mana_zone[p].duplicate()
		s.mana_zone[p].clear()
		assert(PrintDuel.activation_options(s,ship).is_empty())
		s.mana_zone[p] = mana
		var opts := PrintDuel.activation_options(s,ship)
		var label := "海盗 · "+PrintDuel.placement_label(c("M1-27"),DEF,1)
		assert(opts.size() == 5 and opts.has(label))
		assert(s.queue_chain_effect(p,ship.card_data,"field",label,opts[label],false,ship))
		assert(s.hand[p].size() == 2)
		if mode == "occupied": unit(s,p,"M1-08",1,DEF)
		if mode == "missing": s.hand[p].pop_back()
		if mode == "mana": s.mana_zone[p].clear()
		settle(s)
		var placed: UnitInstance = s.boards[p].defense_slots[1]
		assert((placed != null and placed.card_data == c("M1-27")) == (mode == "ok"))
		assert((c("M1-27") in s.hand[p]) == (mode in ["occupied","mana"]))
		assert(not s.spirit_used(p))
		for title: String in PrintDuel.activation_options(s,ship): assert(not title.begins_with("海盗 · "))

func granted_only(s: GameState,u: UnitInstance) -> Dictionary:
	var opts := PrintDuel.activation_options(s,u)
	for label: String in opts.keys():
		if not label.begins_with("人鱼 · ") and not label.begins_with("棋魂 · "): opts.erase(label)
	return opts

func grants(p: int) -> void:
	for id: String in ["DF-10","GT-11"]:
		var s := state(p)
		var pawn := unit(s,p,"AS-25")
		var rook := unit(s,p,"GT-15",1)
		var enemy := unit(s,1-p,"M1-08")
		assert(granted_only(s,pawn).is_empty())
		var leader := unit(s,p,id,2)
		assert(not granted_only(s,leader).is_empty())
		var stale := granted_only(s,pawn)
		leader.effects_suppressed_this_turn = true
		assert(granted_only(s,pawn).is_empty())
		assert(not s.queue_chain_effect(p,pawn.card_data,"field",stale.keys()[0],stale.values()[0],false,pawn))
		leader.effects_suppressed_this_turn = false
		fire(s,p,pawn.card_data,"field",granted_only(s,pawn),pawn,"对方玩家")
		finish(s)
		assert(s.player_hp[1-p] == 29 and granted_only(s,pawn).is_empty())
		fire(s,p,rook.card_data,"field",granted_only(s,rook),rook,"对方攻1")
		finish(s)
		assert(enemy.current_dp == enemy.max_dp-2 and granted_only(s,rook).is_empty())
	var s := state(p)
	var giver := unit(s,p,"DF-22")
	var ally := unit(s,p,"M1-08",1)
	assert(granted_only(s,giver).is_empty())
	var mermaid := unit(s,p,"M1-22",2)
	assert(granted_only(s,ally).is_empty())
	var moves := granted_only(s,mermaid)
	assert(moves.size() == 6)
	fire(s,p,mermaid.card_data,"field",moves,mermaid,"攻2 · "+ally.card_data.card_name+" → 防守区3")
	finish(s)
	assert(s.boards[p].defense_slots[2] == ally and s.boards[p].attack_slots[1] == null)
	assert(granted_only(s,mermaid).is_empty() and not granted_only(s,giver).is_empty())

func armors(p: int) -> void:
	for own in [true,false]:
		var s := state(p if own else 1-p)
		var fighter := unit(s,p,"FH-51")
		var rival := unit(s,1-p,"M1-08")
		var attacker := fighter if own else rival
		var preview := CombatResolver.preview_attack(s,attacker,ATTACK,0)
		var hit := CombatResolver.resolve_combat(s,attacker,ATTACK,0,null,false)
		assert(hit.success and preview.success)
		assert(hit.counter_damage_to_attacker == (0 if own else 4))
		assert(preview.counter_damage_to_attacker == hit.counter_damage_to_attacker)
		assert(fighter.current_dp == (4 if own else 2))
	var s := state(1-p)
	var wind := unit(s,p,"KS-36",0,DEF)
	var attacker := unit(s,1-p,"M1-08")
	var ally := unit(s,1-p,"M1-04",1)
	var guard := unit(s,1-p,"M1-08",0,DEF)
	var pre := CombatResolver.preview_attack(s,attacker,GUARD,0)
	assert(pre.success and pre.damage_to_defender == 1 and pre.counter_damage_to_attacker == 5)
	assert(wind.current_ap == 4 and attacker.current_ap == 2)
	var hit := CombatResolver.resolve_combat(s,attacker,GUARD,0,null,false)
	assert(hit.success and hit.damage_to_defender == 1 and hit.counter_damage_to_attacker == 5)
	assert(wind.current_ap == 5 and wind.max_dp == 5 and wind.current_dp == 4)
	assert(ally.current_ap == 2 and ally.max_dp == 1 and guard.current_ap == 2)
	hit = CombatResolver.resolve_combat(s,ally,GUARD,0,null,false)
	assert(hit.success and hit.damage_to_defender == 2 and wind.current_ap == 5)
	s = state(p)
	wind = unit(s,p,"KS-36")
	unit(s,1-p,"M1-08")
	hit = CombatResolver.resolve_combat(s,wind,ATTACK,0,null,false)
	assert(hit.success and wind.current_ap == 4 and wind.max_dp == 4)
	s = state(1-p)
	wind = unit(s,p,"KS-36")
	attacker = unit(s,1-p,"M1-04")
	attacker.take_damage(1)
	pre = CombatResolver.preview_attack(s,attacker,ATTACK,0)
	assert(pre.attacker_destroyed and pre.damage_to_defender == 0 and pre.counter_damage_to_attacker == 0)
	hit = CombatResolver.resolve_combat(s,attacker,ATTACK,0,null,false)
	assert(hit.battle_cancelled and wind.current_dp == 5 and s.graveyard[1-p] == [attacker.card_data])

func chariot(p: int) -> void:
	var s := state(p)
	var vehicle := unit(s,p,"MR-18")
	var rider := unit(s,p,"FH-112",1)
	unit(s,p,"M1-08",2)
	var opts := PrintDuel.activation_options(s,vehicle)
	assert(opts.size() == 1 and rider.card_data.card_name in str(opts.keys()))
	PrintDuel.resolve(opts.values()[0])
	assert(vehicle.mounted_spirits == [rider.card_data])
	var target := unit(s,1-p,"M1-77")
	var before := s.stones[1-p].size()
	var battle := CombatResolver.resolve_combat(s,vehicle,ATTACK,0,null,false,true)
	assert(battle.get("awaiting_response",false) and s.has_priority(p))
	var response := Responses.activated_effect_options(s,p)
	assert(response.any(func(item): return item.get("source_unit") == vehicle))
	opts = PrintDuel.activation_options(s,vehicle)
	fire(s,p,vehicle.card_data,"field",opts,vehicle,"黄金战车")
	finish(s)
	assert(s.boards[1-p].attack_slots[0] == null and s.stones[1-p].size() == before+1)
	assert(s.stones[1-p].back() == target.card_data and not s.has_placed_mana_this_turn)
	if s.effect_chain.is_open:
		s.pass_response_priority(s.response_player)
		s.pass_response_priority(s.response_player)
	assert(CombatResolver.resume_combat(s).has("retarget"))
	for mode: String in ["empty","high","covered","locked"]:
		s = state(p)
		vehicle = unit(s,p,"MR-18")
		if mode != "empty": vehicle.mounted_spirits.append(c("FH-112"))
		target = unit(s,1-p,"M1-13" if mode == "high" else "M1-77")
		target.face_down = mode == "covered"
		target.cannot_be_moved_by_card_effect_this_turn = mode == "locked"
		s.pending_combat = {"attacker":vehicle,"defender":target,"kind":ATTACK,"slot":0}
		assert(not PrintDuel.TurnUnits.chariot_ready(s,vehicle))

func grave_enchants(p: int) -> void:
	for row: Array in [["KS-113","KS-96",0,0],["KS-45","KS-96",0,0],["MR-26","QX-83",1,1],["QX-36","QX-86",1,0]]:
		var s := state(p)
		var board := s.boards[p]
		var host := unit(s,p,row[0])
		var magic := c(row[1])
		var stats := Vector2i(host.current_ap,host.current_dp)
		s.hand[p].append(magic)
		s.graveyard[1-p].append(magic)
		assert(PrintDuel.activation_options(s,host).is_empty(),row[0])
		s.graveyard[p] = [magic,magic]
		assert(board.add_magic(magic))
		assert(PrintDuel.activation_options(s,host).is_empty(),row[0])
		board.remove_magic(0)
		var opts := PrintDuel.activation_options(s,host)
		assert(opts.size() == 1,row[0])
		fire(s,p,host.card_data,"field",opts,host)
		finish(s)
		assert(board.magic_slots[0] == magic and board.shield_targets[0] == host)
		assert(s.graveyard[p] == [magic] and magic in s.hand[p] and magic in s.graveyard[1-p])
		assert(Vector2i(host.current_ap,host.current_dp) == stats + Vector2i(row[2],row[3]))
		if host.card_data.id == "MR-26":
			unit(s,1-p,"M1-04")
			assert(CombatResolver.preview_attack(s,host,ATTACK,0).piercing_damage_dealt > 0)
		board.remove_magic(0)
		assert(Vector2i(host.current_ap,host.current_dp) == stats and host.max_dp == stats.y)
		assert(PrintDuel.activation_options(s,host).is_empty())
		if host.card_data.id == "MR-26":
			assert(CombatResolver.preview_attack(s,host,ATTACK,0).piercing_damage_dealt == 0)
		for interruption in 3:
			s = state(p)
			host = unit(s,p,row[0])
			s.graveyard[p] = [magic]
			opts = PrintDuel.activation_options(s,host)
			assert(s.queue_chain_effect(p,host.card_data,"field",opts.keys()[0],opts.values()[0],false,host))
			match interruption:
				0: s.graveyard[p].erase(magic)
				1: s.leave_field(host,s.graveyard[p])
				2: assert(s.boards[p].add_magic(magic))
			settle(s)
			assert(s.boards[p].shield_targets.is_empty() and s.boards[p].magic_count() == int(interruption == 2))
			assert((magic in s.graveyard[p]) == (interruption != 0))

	# 有明确变幻费用的暗属性形态。分别在结界结算前、后变幻。
	for during in [false,true]:
		var s := state(p)
		var host := unit(s,p,"KS-45")
		var arm := c("KS-96")
		var angel := c("M13-43")
		s.hand[p] = [angel]
		s.graveyard[p] = [arm]
		var opts := PrintDuel.activation_options(s,host)
		assert(s.queue_chain_effect(p,host.card_data,"field",opts.keys()[0],opts.values()[0],false,host))
		if during: assert(not s.pass_response_priority(1-p))
		else: settle(s)
		assert(s.boards[p].magic_count() == int(not during))
		var shifts := preload("res://core/PrintShift.gd").choices(s,p,angel)
		assert(shifts.size() == 1)
		PrintDuel.resolve(shifts.values()[0])
		if during: settle(s)
		assert(host.current_target().card_data == angel)
		assert(s.boards[p].magic_count() == 0 and s.graveyard[p].count(arm) == 1)

func hatch(p: int) -> void:
	for id: String in ["FH-98","G1-26","GT-134"]:
		for kind: String in ["龙","鸟"]:
			var s := state(p)
			var spell := c(id)
			s.hand[p] = [spell]
			assert(queue(s,p,id,play(s,p,id)),id)
			settle(s)
			assert(s.boards[p].magic_slots[0] == spell)
			assert(Runtime.magic_activation_options(s,p,0,spell).is_empty())
			var target := unit(s,p,"AS-09" if kind == "龙" else "DF-12")
			var other := c("DF-12" if kind == "龙" else "AS-09")
			s.deck[p] = [target.card_data,other,c("M1-04"),target.card_data,c("M1-08"),c("M1-98")]
			var opts := Runtime.magic_activation_options(s,p,0,spell)
			assert(opts.size() == 1 and ("宣言"+kind) in opts.keys()[0])
			var shown := fire(s,p,spell,"magic",opts)
			assert(shown.size() == 2 and c("M1-98").card_name not in str(shown.keys()))
			assert(other.card_name in EffectChain.public_label(shown.keys()[1]) and "第4张" in shown.keys()[1])
			var slots := PrintDuel.resolve(shown.values()[1])
			assert(slots.size() == 5)
			PrintDuel.resolve(slots[PrintDuel.placement_label(target.card_data,DEF,2)])
			finish(s)
			assert(s.boards[p].defense_slots[2].card_data == target.card_data and s.boards[p].attack_slots[0] == null)
			assert(s.deck[p] == [target.card_data,other,c("M1-04"),c("M1-08"),c("M1-98"),target.card_data])
			assert(Runtime.magic_activation_options(s,p,0,spell).is_empty())
		var miss := state(p)
		var dragon := unit(miss,p,"AS-09")
		assert(miss.boards[p].add_magic(c(id)))
		var before := miss.deck[p].duplicate()
		var failed := fire(miss,p,c(id),"magic",Runtime.magic_activation_options(miss,p,0,c(id)))
		assert(failed.size() == 1 and "无可放置" in failed.keys()[0])
		PrintDuel.resolve(failed.values()[0])
		finish(miss)
		assert(miss.deck[p] == before and dragon in miss.boards[p].face_up_units())

func theater(p: int) -> void:
	var q := 1-p
	var spell := c("M12-78")
	var s := state(q)
	s.extra_deck[p] = [c("M10-99"),spell]
	s.start_turn()
	BattleAI.resolve_turn_start_effect(s)
	assert(s.boards[p].magic_slots[0] == spell and spell not in s.extra_deck[p])
	assert(not s.pass_response_priority(q) and s.has_priority(p))
	s.hand[p] = [c("DF-71"),c("M1-04")]
	assert(Runtime.magic_activation_options(s,p,0,spell).is_empty())
	s.add_stone(p,c("MS-DARK"))
	s.hand[p] = [c("M1-04"),spell]
	assert(Runtime.magic_activation_options(s,p,0,spell).is_empty())
	for i in 6: s.hand[p].append(c("DF-71"))
	var before := s.hand[p].duplicate()
	var menu := Responses.activated_effect_options(s,p)
	assert(menu.size() == 1 and menu[0].card == spell)
	var choices := fire(s,p,spell,"magic",menu[0].options,null,"对方玩家")
	for i in 5:
		assert(choices.size() == (1 if i == 0 else 2) and c("DF-71").card_name in choices.keys()[0])
		choices = PrintDuel.resolve(choices.values()[0])
	assert(choices.size() == 1 and "10点" in choices.keys()[0])
	PrintDuel.resolve(choices.values()[0])
	finish(s)
	assert(s.hand[p] == before and s.player_hp[q] == 20 and s.player_hp[p] == 30)
	assert(not s.pass_response_priority(q))
	assert(Runtime.magic_activation_options(s,p,0,spell).is_empty())
	for protected in [false,true]:
		s = state(q)
		assert(s.boards[p].add_magic(spell))
		s.add_stone(p,c("MS-DARK"))
		s.hand[p] = [c("FH-116"),c("DF-71")]
		var target := unit(s,q,"M1-04")
		var immune := unit(s,q,"M1-08",1)
		immune.temporary_magic_resist = 6
		assert(s.begin_priority_window(p))
		var opts := Runtime.magic_activation_options(s,p,0,spell)
		assert(opts.size() == 3 and immune.card_data.card_name not in str(opts.keys()))
		var selected := "黑暗伤害 · 对方"+PrintDuel.TurnUnits.name_at(target)
		assert(s.queue_chain_effect(p,spell,"magic",selected,opts[selected],true))
		s.hand[p].erase(c("DF-71"))
		s.mana_zone[p].erase(Enums.Element.DARK)
		target.temporary_enemy_magic_immunity = protected
		settle(s)
		assert((target in s.boards[q].face_up_units()) == protected)
		assert(s.hand[p] == [c("FH-116")])

func arthur(p: int) -> void:
	for id: String in ["AS-04","AS-05","AS-100"]:
		var s := state(p)
		var host := unit(s,p,"ST2-17")
		var arm := c(id)
		s.hand[p] = [c("M1-04")]
		assert(PrintDuel.activation_options(s,host).is_empty())
		s.hand[p].append(arm)
		assert(not PrintDuel.zone_activation_options(s,p,arm,"hand").is_empty())
		s.mana_zone[p].clear()
		assert(PrintDuel.zone_activation_options(s,p,arm,"hand").is_empty())
		var opts := PrintDuel.activation_options(s,host)
		assert(opts.size() == 1 and arm.card_name not in opts.keys()[0])
		var choose := fire(s,p,host.card_data,"field",opts,host)
		assert(choose.size() == 1 and id in choose.keys()[0])
		PrintDuel.resolve(choose.values()[0])
		finish(s)
		assert(host.attached_arms.size() == 1 and host.attached_arms[0].card == arm)
		assert(host.current_ap == host.card_data.attack_power + 2 and host.current_dp == host.card_data.defense_power + arm.arm_dp_bonus)
		assert(s.hand[p] == [c("M1-04")])
		s.hand[p].append(c("AS-05" if id == "AS-04" else "AS-04"))
		assert("阿托里斯" not in str(PrintDuel.activation_options(s,host).keys()))
		s.used.clear()
		assert("阿托里斯" in str(PrintDuel.activation_options(s,host).keys()))
		PrintDuel.attach_arm(host,s.hand[p].pop_back())
		s.hand[p].append(c("AS-100"))
		assert("阿托里斯" not in str(PrintDuel.activation_options(s,host).keys()))
	var stale := state(p)
	var actor := unit(stale,p,"ST2-17")
	stale.hand[p] = [c("AS-04")]
	var menu := PrintDuel.activation_options(stale,actor)
	assert(stale.queue_chain_effect(p,actor.card_data,"field",menu.keys()[0],menu.values()[0],false,actor))
	stale.hand[p].clear()
	settle(stale)
	assert(actor.attached_arms.is_empty())

func valkyrie(p: int) -> void:
	var hammer := c("FH-61")
	var discard := c("M1-04")
	for event: String in ["成功","墓地移走","费用不足","离场","弃牌丢失","目标丢失"]:
		var s := state(p)
		var host := unit(s,p,"FH-62")
		s.hand[p] = [discard]
		s.graveyard[p] = [c("AS-04"),c("M1-04")]
		assert(PrintDuel.activation_options(s,host).is_empty())
		s.graveyard[p] = [hammer]
		s.mana_zone[p] = [Enums.Element.LIGHT,Enums.Element.WIND,Enums.Element.WIND,Enums.Element.WIND,Enums.Element.WIND]
		assert(PrintDuel.activation_options(s,host).is_empty())
		s.mana_zone[p][1] = Enums.Element.LIGHT
		var opts := PrintDuel.activation_options(s,host)
		assert(opts.size() == 1 and s.hand[p] == [discard] and s.graveyard[p] == [hammer])
		if event == "弃牌丢失": s.hand[p].clear()
		if event == "目标丢失": s.graveyard[p].clear()
		var ok := s.queue_chain_effect(p,host.card_data,"field",opts.keys()[0],opts.values()[0],false,host)
		if event in ["弃牌丢失","目标丢失"]:
			assert(not ok and discard not in s.graveyard[p])
			if event == "目标丢失": assert(s.hand[p] == [discard])
			s.hand[p] = [discard]
			s.graveyard[p] = [hammer]
			assert(PrintDuel.activation_options(s,host).size() == 1)
			continue
		assert(ok and s.hand[p].is_empty() and s.graveyard[p] == [hammer,discard])
		s.hand[p].append(c("M1-08"))
		match event:
			"墓地移走": s.graveyard[p].erase(hammer)
			"费用不足": s.mana_zone[p].pop_back()
			"离场": s.leave_field(host,s.graveyard[p])
		settle(s)
		assert(s.graveyard[p].count(discard) == 1 and s.hand[p] == [c("M1-08")])
		assert(host.attached_arms.size() == int(event == "成功"))
		if event == "成功":
			assert(host.current_ap == 6 and host.current_dp == 6 and hammer not in s.graveyard[p])
			assert(s.mana_zone[p].size() == 5)
		if event in ["费用不足","离场"]: assert(hammer in s.graveyard[p])
		if event == "墓地移走":
			s.graveyard[p].append(hammer)
			assert(PrintDuel.activation_options(s,host).is_empty())

	var full := state(p)
	var knight := unit(full,p,"FH-62")
	full.graveyard[p] = [hammer]
	full.hand[p] = [discard]
	PrintDuel.attach_arm(knight,c("AS-04"))
	PrintDuel.attach_arm(knight,c("AS-05"))
	assert("舍弃" not in str(PrintDuel.activation_options(full,knight).keys()))
	assert(full.hand[p] == [discard] and full.graveyard[p] == [hammer])

func formations(p: int) -> void:
	for id: String in PrintDuel.Formation.IDS:
		var s := state(p)
		var form := c(id)
		var b := s.boards[p]
		s.extra_deck[p] = [form]
		assert(PrintDuel.zone_activation_options(s,p,form,"extra").is_empty())
		formation_setup(s,p,form)
		var old := c("M1-144")
		b.deploy_formation(old)
		var opts := PrintDuel.zone_activation_options(s,p,form,"extra")
		assert(opts.size() == 1,id)
		assert(s.queue_chain_effect(p,form,"extra_formation",opts.keys()[0],opts.values()[0]))
		assert(s.extra_deck[p].is_empty() and b.formation_slot == old and s.response_player == 1-p)
		settle(s)
		assert(b.formation_slot == form and old in s.extra_deck[p] and old not in s.graveyard[p])
		s.extra_deck[p].append(form)
		assert(PrintDuel.zone_activation_options(s,p,form,"extra").is_empty())
		var ally: UnitInstance = b.attack_slots[0]
		ally.face_down = true
		assert(PrintDuel.Formation.actions(s,p,form).is_empty() and b.formation_slot == form)
		ally.face_down = false
		var enemy: UnitInstance = s.boards[1-p].attack_slots[0]
		opts = PrintDuel.Formation.actions(s,p,form)
		if id in PrintDuel.Formation.SHOT:
			assert(s.begin_priority_window(p))
			var response := Responses.activated_effect_options(s,p)
			assert(response.any(func(item: Dictionary) -> bool: return item.source == "formation" and item.card == form))
			var hit := fire(s,p,form,"formation",opts,null,"对方")
			assert(hit.is_empty() and form in s.removed[p] and not b.formation_slot and enemy.card_data in s.graveyard[1-p])
		elif id in PrintDuel.Formation.SUPPLY:
			s.hand[p] = [c("M1-08")]
			for i in 2:
				var discard := fire(s,p,form,"formation",PrintDuel.Formation.actions(s,p,form))
				assert(s.hand[p].size() == 2 and discard.size() == 2)
				PrintDuel.resolve(discard.values()[1])
				finish(s)
			assert(s.hand[p].size() == 1 and s.graveyard[p].size() == 2)
			assert(PrintDuel.Formation.actions(s,p,form).is_empty())
			continue
		elif id == "MR-107":
			fire(s,p,form,"formation",opts)
			assert(b.face_up_units().size() == 2 and enemy.card_data in s.graveyard[1-p])
		elif id == "P1-99":
			fire(s,p,form,"formation",opts)
			finish(s)
			var result := CombatResolver.resolve_combat(s,ally,ATTACK,0,null,false)
			assert(result.success and enemy.card_data in s.graveyard[1-p] and s.player_hp[1-p] == 20)
			continue
		elif id == "QX-110":
			assert(opts.size() == 2)
			var left: UnitInstance = b.defense_slots[0]
			fire(s,p,form,"formation",opts)
			assert(b.attack_slots[0] == left and b.defense_slots[0] == ally and ally.current_zone == DEF and left.current_zone == ATK)
		elif id == "WD-104":
			var hp := enemy.current_dp
			var hidden := unit(s,1-p,"M1-04",1)
			hidden.face_down = true
			fire(s,p,form,"formation",opts)
			assert(enemy.current_dp == hp-1 and hidden.current_dp == hidden.card_data.defense_power)
		finish(s)
		assert(PrintDuel.Formation.actions(s,p,form).is_empty())

func erika(p: int) -> void:
	var q := 1-p
	var card := c("GG-02")
	for field in [false,true]:
		var s := state(p)
		var actor := unit(s,p,"GG-02") if field else null
		if not field: s.graveyard[p].append(card)
		var victim := unit(s,q,"M1-08")
		var weak := unit(s,q,"M1-04",1)
		var safe := unit(s,q,"M1-04",2)
		safe.temporary_enemy_spirit_immunity = true
		s.graveyard[p].append_array([c("M1-98"),c("M1-98")])
		s.graveyard[q] = [c("M1-04"),c("WD-104"),c("KS-96")]
		assert(s.begin_priority_window(p))
		assert((PrintDuel.activation_options(s,actor) if field else PrintDuel.zone_activation_options(s,p,card,"graveyard")).is_empty())
		s.add_stone(p,c("MS-LIGHT"))
		var opts := PrintDuel.activation_options(s,actor) if field else PrintDuel.zone_activation_options(s,p,card,"graveyard")
		var step := step_rule(opts,"艾莉嘉")
		assert(step.size() == 2)
		step = step_rule(step,"我方墓地")
		step = step_rule(step,"对方墓地")
		step = step_rule(step,"我方墓地")
		assert(s.removed[p].is_empty() and s.removed[q].is_empty() and step.size() == 1)
		s.used["M13-51:grave:%d" % q] = true
		step_rule(step,"X=3")
		assert(s.removed[p].is_empty() and s.removed[q].is_empty())
		s.used.clear()
		step = step_rule(step_rule(opts,"艾莉嘉"),"我方墓地")
		step_rule(step_rule(step,"对方墓地"),"X=2")
		assert(s.has_priority(p) and s.effect_chain.items.is_empty())
		assert(card in s.removed[p] and s.removed[p].count(c("M1-98")) == 1 and c("KS-96") in s.removed[q])
		assert(victim.current_dp == 2 and weak.card_data in s.graveyard[q] and safe.current_dp == 2 and s.player_hp[q] == 28)
		s.finish_chain_resolution()

func mage(p: int) -> void:
	var q := 1-p
	for kind: String in ["战魂","魔法","阵型","法力石","失效"]:
		var s := state(p)
		var actor := unit(s,p,"M4-68")
		var target := unit(s,q,"M1-79")
		var expensive := unit(s,q,"M8-13",1)
		var hidden := unit(s,q,"M1-04",2)
		hidden.face_down = true
		s.boards[q].deploy_formation(c("M1-145"))
		assert(s.boards[q].add_magic(c("KS-96")))
		s.hand[p] = [c("M1-04")]
		assert(PrintDuel.activation_options(s,actor).is_empty())
		s.hand[p].append(c("M1-04"))
		s.mana_zone[p] = [Enums.Element.DARK]
		assert(PrintDuel.activation_options(s,actor).is_empty())
		s.mana_zone[p].append(Enums.Element.DARK)
		var opts := PrintDuel.activation_options(s,actor)
		assert("对方攻2" not in str(opts.keys()) and "对方攻3" not in str(opts.keys()))
		var key := "对方攻1" if kind in ["战魂","失效"] else "对方"+kind
		var label := ""
		for title: String in opts:
			if key in title:
				label = title
				break
		assert(label != "" and s.queue_chain_effect(p,actor.card_data,"field",label,opts[label],false,actor),kind)
		assert(s.hand[p].size() == 2)
		if kind == "失效":
			s.leave_field(target,s.hand[q])
			unit(s,q,"M1-79")
		settle(s)
		assert(s.hand[p].size() == (2 if kind == "失效" else 0))
		assert(expensive in s.boards[q].face_up_units())
		match kind:
			"战魂": assert(target.card_data in s.graveyard[q])
			"失效": assert(s.boards[q].attack_slots[0] != null)
			"魔法": assert(c("KS-96") in s.graveyard[q])
			"阵型": assert(c("M1-145") in s.removed[q])
			"法力石": assert(s.stones[q].size() == 17)

func batu(p: int) -> void:
	var s := state(p)
	var board := s.boards[p]
	var actor := unit(s,p,"ST3-08")
	var guard := unit(s,p,"M1-04",0,DEF)
	var enemy := unit(s,1-p,"M1-08")
	assert(not CombatResolver.preview_attack(s,guard,ATTACK,0).success)
	assert(board.has_guard_units() and guard in board.get_guard_units())
	fire(s,p,actor.card_data,"field",PrintDuel.activation_options(s,actor),actor)
	finish(s)
	assert(board.defense_slots[0] == guard and guard.current_zone == DEF and guard in board.get_attack_units())
	assert(not board.has_guard_units() and board.get_guard_units().is_empty() and not guard.temporary_attack_from_defense)
	assert(PrintDuel.activation_options(s,actor).is_empty())
	s.leave_field(actor,s.graveyard[p])
	var late := unit(s,p,"M1-04",1,DEF)
	assert(CombatResolver.preview_attack(s,late,ATTACK,0).success)
	var result := CombatResolver.resolve_combat(s,guard,ATTACK,0,null,false)
	assert(result.success and enemy.current_dp == 1)
	TurnSteps.end_turn(s)
	assert(not board.defense_is_attack and late in board.get_guard_units() and late not in board.get_attack_units())

func horns(p: int) -> void:
	var s := state(p)
	var actor := unit(s,p,"SX-02")
	var friend := unit(s,p,"M1-04",1)
	var enemy := unit(s,1-p,"M1-08")
	assert(PrintDuel.activation_options(s,actor).is_empty())
	var pre := CombatResolver.preview_attack(s,actor,ATTACK,0)
	assert(actor.horn_counters == 0 and pre.defender_destroyed)
	var hit := CombatResolver.resolve_combat(s,actor,ATTACK,0,null,false)
	assert(hit.defender_destroyed and actor.horn_counters == 1 and actor.current_ap == 4 and actor.current_dp == 3)
	var opts := PrintDuel.activation_options(s,actor)
	fire(s,p,actor.card_data,"field",opts,actor,"攻2")
	finish(s)
	assert(friend.horn_counters == 1 and friend.current_ap == 4 and friend.current_dp == 3)
	assert(actor.horn_counters == 0 and actor.current_dp == 2)
	actor.temporary_max_attacks_per_turn = 2
	actor.has_attacked_this_turn = false
	enemy = unit(s,1-p,"DF-12")
	CombatResolver.resolve_combat(s,actor,ATTACK,0,null,false)
	assert(actor.horn_counters == 0)
	actor.horn_counters = 1
	assert(PrintDuel.activation_options(s,actor).is_empty())
	friend.horn_counters = 2
	assert(friend.current_ap == 4)
	actor.effects_suppressed_this_turn = true
	assert(friend.current_ap == 3 and friend.horn_counters == 2)
	actor.effects_suppressed_this_turn = false
	assert(friend.current_ap == 4)
	s.leave_field(actor,s.graveyard[p])
	assert(friend.current_ap == 3 and friend.horn_counters == 2)

func blood(p: int) -> void:
	var q := 1-p
	var s := state(p)
	var actor := unit(s,p,"FH-81")
	var enemy := unit(s,q,"M1-04")
	var opts := PrintDuel.activation_options(s,actor)
	assert(opts.size() == 6)
	var label := "鲜血 · 对方"+PrintDuel.TurnUnits.name_at(enemy)+" → 防2"
	fire(s,p,actor.card_data,"field",opts,actor,label)
	finish(s)
	assert(s.boards[q].defense_slots[1] == enemy and enemy.blood_counters == 1)
	assert("对方" not in str(PrintDuel.activation_options(s,actor).keys()))
	TurnSteps.end_turn(s)
	TurnSteps.pass_start(s)
	assert(s.active_player_id == q and enemy.blood_counters == 1)
	assert(s.move_unit(enemy,ATK,0))
	actor.effects_suppressed_this_turn = true
	assert(CombatResolver.preview_attack(s,enemy,Enums.TargetType.PLAYER,0).damage_dealt == 3)
	actor.effects_suppressed_this_turn = false
	assert(CombatResolver.preview_attack(s,enemy,Enums.TargetType.PLAYER,0).damage_dealt == 5)
	assert(CombatResolver.preview_attack(s,enemy,ATTACK,0).damage_to_defender == 5 and enemy.current_ap == 3)
	var hit := CombatResolver.resolve_combat(s,enemy,Enums.TargetType.PLAYER,0,null,false)
	assert(hit.success and s.player_hp[p] == 25 and enemy.current_ap == 5)
	TurnSteps.end_turn(s)
	assert(enemy.current_ap == 3 and enemy.blood_counters == 1)
	s = state(p)
	actor = unit(s,p,"FH-81")
	enemy = unit(s,q,"M1-04")
	enemy.cannot_be_moved_by_card_effect_this_turn = true
	assert("对方" not in str(PrintDuel.activation_options(s,actor).keys()))
	enemy.cannot_be_moved_by_card_effect_this_turn = false
	opts = PrintDuel.activation_options(s,actor)
	assert(s.queue_chain_effect(p,actor.card_data,"field",label,opts[label],false,actor))
	unit(s,q,"M1-08",1,DEF)
	settle(s)
	assert(enemy.blood_counters == 0 and enemy.current_zone == ATK)
	assert("对方" in str(PrintDuel.activation_options(s,actor).keys()))

	# 用同一实体反复换区，每次都走真实入链、双方让过、移入防守区和重新选位。
	s = state(p)
	actor = unit(s,p,"FH-81")
	enemy = unit(s,q,"M1-04")
	for n in range(1,195):
		opts = PrintDuel.activation_options(s,actor)
		assert(opts.has(label),str(n))
		fire(s,p,actor.card_data,"field",opts,actor,label)
		finish(s)
		assert(enemy.blood_counters == n and enemy.current_zone == DEF and s.boards[q].defense_slots[1] == enemy)
		assert("对方" not in str(PrintDuel.activation_options(s,actor).keys()))
		assert(s.move_unit(enemy,ATK,0))
	assert(PrintDuel.activation_options(s,actor).is_empty() and enemy.blood_counters == 194)
	TurnSteps.end_turn(s)
	TurnSteps.pass_start(s)
	TurnSteps.end_turn(s)
	TurnSteps.pass_start(s)
	assert(PrintDuel.activation_options(s,actor).has(label) and enemy.blood_counters == 194)
