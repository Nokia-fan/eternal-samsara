extends SceneTree

## 手动诊断指定卡牌。用 Godot 4.7 编辑器可执行文件运行，见 docs/rules/priority_audit.md。
## 逐项输出与卡面预期不符的行为，已知差异不作为通过项。
var checked := 0
var failed := 0

const Responses := preload("res://core/PrintResponse.gd")
const ATK := Enums.ZoneType.ATTACK_ZONE
const DEF := Enums.ZoneType.DEFENSE_ZONE
const ATTACK := Enums.TargetType.ATTACK_ZONE
const GUARD := Enums.TargetType.DEFENSE_ZONE
const FACE := Enums.TargetType.PLAYER

func _init() -> void:
	run.call_deferred()

func run() -> void:
	CardDatabase.initialize()
	seed(9193)
	for p in 2:
		test_combat(p)
	for p in 2:
		test_destruction(p)
		test_han(p)
		test_sunce(p)
		test_field_saves(p)
		test_save_costs(p)
		test_support(p)
		test_groups(p)
	for p in 2:
		test_turns(p)
	for p in 2:
		test_unique(p)
	for p in 2:
		test_multi(p)
	for p in 2:
		test_locks(p)
	print("核对 %d 项，通过 %d 项，差异 %d 项" % [checked,checked-failed,failed])
	quit(1 if failed > 0 or checked != 226 else 0)

func c(id: String) -> CardData:
	var card := CardDatabase.get_card(id)
	assert(card != null,id)
	return card

func state(p: int) -> GameState:
	var s := GameState.new()
	s.print_mode = true
	s.current_phase = Enums.Phase.ACTION
	s.current_turn = 7+p
	s.active_player_id = p
	for i in 2:
		for stone: String in ["MS-FIRE","MS-WATER","MS-WIND","MS-EARTH","MS-LIGHT","MS-DARK"]:
			for copy in 3: s.add_stone(i,c(stone))
		for j in 10: s.deck[i].append(c("M1-04"))
	return s

func unit(s: GameState,p: int,id: String,slot: int = 0,zone: Enums.ZoneType = ATK) -> UnitInstance:
	var u := UnitInstance.new(c(id),p,slot,zone)
	assert(s.boards[p].place_unit(u,zone,slot))
	return u

func check(p: int, name: String, ok: bool, observed: Variant) -> void:
	checked += 1
	if not ok: failed += 1
	print("P%d %s %s %s" % [p,"PASS" if ok else "FAIL",name,str(observed)])

func test_combat(p: int) -> void:
	# 攻击者、被攻击者、所在区、预期反击伤害、预期溢出、被攻击者是否破坏。
	for row: Array in [
		["M1-19","M1-04",ATK,0,0,true],
		["M1-19","M1-08",ATK,2,0,false],
		["M1-19","M1-19",ATK,0,0,true],
		["M1-04","M1-19",DEF,3,1,true],
		["M1-07","M1-04",ATK,3,2,true],
		["M1-07","M1-04",DEF,3,2,true],
		["M1-07","M1-08",DEF,2,0,true],
		["M1-77","M1-04",DEF,0,3,true]]:
		var s := state(p)
		var a := unit(s,p,row[0])
		var d := unit(s,1-p,row[1],0,row[2])
		var kind := ATTACK if row[2] == ATK else GUARD
		var pre := CombatResolver.preview_attack(s,a,kind,0)
		var hit := CombatResolver.resolve_combat(s,a,kind,0,null,false)
		assert(hit.success and pre.success)
		var got := [hit.counter_damage_to_attacker,hit.piercing_damage_dealt,hit.defender_destroyed]
		var ok: bool = got == row.slice(3) and 30-s.player_hp[1-p] == row[4]
		ok = ok and pre.counter_damage_to_attacker == row[3] and pre.piercing_damage_dealt == row[4]
		ok = ok and (d.card_data in s.graveyard[1-p]) == row[5] and hit.attacker_destroyed == (row[3] >= a.card_data.defense_power)
		check(p,"战斗 %s→%s %s" % [row[0],row[1],"攻" if row[2] == ATK else "防"],ok,got)

func play(s: GameState,p: int,id: String) -> Dictionary:
	var card := c(id)
	return Responses.options(s,p).get(card,{}) if s.response_player >= 0 else PrintDuel.player_choices(s,p,card,null)

func queue(s: GameState,p: int,id: String,opts: Dictionary) -> bool:
	if opts.is_empty(): return false
	return s.queue_chain_effect(p,c(id),"hand",opts.keys()[0],opts.values()[0],s.response_player >= 0)

func settle(s: GameState) -> void:
	if s.effect_chain.consecutive_passes == 0: assert(not s.pass_response_priority(s.response_player))
	assert(s.pass_response_priority(s.response_player))
	while not s.effect_chain.items.is_empty():
		var link := s.pop_chain_effect()
		var opts := PrintDuel.resolve(link.effect)
		for j in 10:
			if opts.is_empty(): break
			opts = PrintDuel.resolve(opts.values()[0])
		assert(opts.is_empty())
		s.complete_chain_card()
	s.finish_chain_resolution()

func test_destruction(p: int) -> void:
	var q := 1-p
	for id: String in ["M14-40","M13-07","P1-41"]:
		var s := state(q)
		var d := unit(s,p,id,0,DEF)
		if id == "P1-41": unit(s,p,"P3-S17",1)
		var a := unit(s,q,"M13-18")
		var hit := CombatResolver.resolve_combat(s,a,GUARD,0,null,false)
		assert(hit.success and hit.damage_to_defender >= d.max_dp)
		var choices := PrintDuel.leave_trigger_options(s) if not s.pending_leave_triggers.is_empty() else PrintDuel.damage_trigger_options(s,p)
		var label := "白马义从保护赵云" if id == "P1-41" else d.card_data.card_name
		for action: String in choices:
			if not action.begins_with("不发动"):
				var follow := PrintDuel.resolve(choices[action])
				if not follow.is_empty(): PrintDuel.resolve(follow.values()[0])
				break
		var kept: bool = d in s.boards[p].face_up_units() and d.current_dp == d.max_dp
		kept = kept and d.card_data not in s.graveyard[p] and s.pending_leave_triggers.is_empty()
		if id == "P1-41": kept = kept and s.removed[p] == [c("P3-S17")]
		if id == "M13-07":
			TurnSteps.end_turn(s)
			kept = kept and d.card_data in s.removed[p] and d.card_data not in s.graveyard[p]
		check(p,"破坏无效 "+label,kept,[d.card_data in s.graveyard[p],choices.keys(),d.current_dp])
	for mode: String in ["拒绝","缺地","零防","失效","回手"]:
		var s := state(p)
		var d := unit(s,p,"M14-40")
		if mode == "缺地": s.mana_zone[p] = [Enums.Element.EARTH,Enums.Element.FIRE,Enums.Element.FIRE]
		if mode == "零防":
			d.max_dp = 0
			d.current_dp = 0
		if mode == "失效": d.effects_suppressed_this_turn = true
		var dest: Array = s.hand[p] if mode == "回手" else s.graveyard[p]
		s.leave_field(d,dest,null,false,mode != "回手")
		if mode == "拒绝":
			var options := PrintDuel.leave_trigger_options(s)
			assert(options.size() == 2)
			PrintDuel.resolve(options["不发动 · 结算破坏"])
			PrintDuel.resolve(options.values()[0])
		assert(dest == [d.card_data] and s.pending_leave_triggers.is_empty() and s.boards[p].face_up_units().is_empty())
	for pair: Array in [["M1-98","G1-55"],["M1-04","S8-108"],["M1-04","G1-54"],["M1-04","WD-69"],["M1-04","S9-104"],["M1-04","GT-147"]]:
		var s := state(p)
		s.hand[p] = [c(pair[0])]
		s.hand[q] = [c(pair[1])]
		if pair[0] == "M1-04": assert(s.begin_priority_window(p))
		assert(queue(s,p,pair[0],play(s,p,pair[0])))
		if pair[1] != "G1-55":
			var link: Dictionary = s.effect_chain.items[0].duplicate()
			for invalid: String in ["M1-98","M13-18"]:
				link.card = c(invalid)
				link.total_cost = link.card.total_cost
				assert(not PrintDuel.G1G2._counter_target(s,q,c(pair[1]),link))
			link.card = c(pair[0])
			link.total_cost = 4
			assert(PrintDuel.G1G2._counter_target(s,q,c(pair[1]),link))
			link.total_cost = 5
			assert(not PrintDuel.G1G2._counter_target(s,q,c(pair[1]),link))
			link.total_cost = link.card.total_cost
			link.face_down = true
			assert(not PrintDuel.G1G2._counter_target(s,q,c(pair[1]),link))
			link.face_down = false
			link.source_zone = "field"
			assert(not PrintDuel.G1G2._counter_target(s,q,c(pair[1]),link))
		var answer := play(s,q,pair[1])
		var answered := queue(s,q,pair[1],answer)
		settle(s)
		check(p,"无效并破坏 "+pair[1],answered and c(pair[0]) in s.graveyard[p] and c(pair[1]) in s.graveyard[q] and s.player_hp[q] == 30,[answer.keys(),s.player_hp[q],s.boards[p].face_up_units().size()])

func activate(s: GameState,u: UnitInstance,opts: Dictionary) -> bool:
	if opts.is_empty(): return false
	if not s.queue_chain_effect(u.owner_id,u.card_data,"field",opts.keys()[0],opts.values()[0],s.effect_chain.is_open,u): return false
	settle(s)
	return true

func test_turns(p: int) -> void:
	var q := 1-p
	for id: String in ["M1-15","P1-83","S8-90","QX-74","SP-40","M8-38","M8-57","SA-05","M12-54"]:
		var own_only := id in ["M1-15","P1-83","S8-90","QX-74","SP-40"]
		for own: bool in [true,false]:
			var s := state(p if own else q)
			var spell := id in ["P1-83","S8-90","QX-74","SP-40","M12-54"]
			var u := unit(s,p,"M1-04" if spell else id)
			var target := unit(s,q,"M1-08")
			s.graveyard[p] = [c("M1-98")]
			s.hand[q] = [c("M1-04")]
			if id == "M12-54": s.deck[p].append(c("M12-08"))
			if spell: s.hand[p] = [c(id)]
			if not own: assert(s.begin_priority_window(p))
			var opts := play(s,p,id) if spell else PrintDuel.activation_options(s,u)
			var exposed := not opts.is_empty()
			var activated := false
			if spell:
				activated = queue(s,p,id,opts)
				if activated: settle(s)
			elif id == "M1-15" and exposed:
				var first: String = opts.keys()[0]
				assert(EffectChain.awaiting_targets(opts[first]))
				assert(not s.queue_chain_effect(p,u.card_data,"field",first,opts[first],false,u))
				assert(s.effect_chain.items.is_empty() and c("M1-98") in s.graveyard[p] and target in s.boards[q].face_up_units())
				var choices := EffectChain.additional_choices(opts[first])
				for label: String in choices:
					if target.card_data.card_name in label:
						activated = activate(s,u,{label:choices[label]})
						break
			else:
				activated = activate(s,u,opts)
			var done := false
			match id:
				"M1-15": done = target.card_data in s.hand[q] and target not in s.boards[q].face_up_units() and s.graveyard[p].is_empty() and s.removed[p] == [c("M1-98")]
				"M8-38": done = s.boards[p].face_up_units().size() == 2
				"M8-57": done = s.hand[q].is_empty() and target.current_dp == 1
				"SA-05": done = u in s.boards[p].defense_slots
				"M12-54":
					done = target in s.boards[p].face_up_units() and target.owner_id == p and not target.allows_effect(p,c("M1-98"))
					if done:
						if p == 1: s.leave_field(target,s.graveyard[p],null,false,true)
						TurnSteps.end_turn(s)
						if p == 1: done = target.card_data in s.graveyard[q] and target not in s.boards[q].face_up_units()
						else: done = target in s.boards[q].face_up_units() and target.owner_id == q and not target.temporary_own_immunity
				_:
					done = u.card_data in s.stones[p] and s.hand[p].is_empty() and s.deck[p].size() == 10
					if done and own:
						TurnSteps.end_turn(s)
						done = u.card_data not in s.stones[p] and s.deck[p].size() == 9
						if id == "QX-74": done = done and s.boards[p].get_guard_units(false).size() == 1 and s.hand[p].size() == 1
						else: done = done and s.hand[p].size() == 2 and u.card_data in s.hand[p]
			var valid := (activated and done) if own == own_only else (not exposed and not activated)
			check(p,id+(" 己方" if own else " 对方"),valid,[exposed,activated,done,str(opts.keys()).left(44)])

func test_unique(p: int) -> void:
	var q := 1-p
	for cancel in [false,true]:
		var s := state(p)
		unit(s,p,"M2-54")
		unit(s,q,"M2-54")
		s.hand[p] = [c("FH-104"),c("FH-104")]
		s.hand[q] = [c("G1-55"),c("FH-104")]
		assert(queue(s,p,"FH-104",play(s,p,"FH-104")))
		if cancel:
			assert(queue(s,q,"G1-55",play(s,q,"G1-55")))
		else:
			assert(not s.pass_response_priority(q))
			check(p,"回合唯一 同链",play(s,p,"FH-104").is_empty(),play(s,p,"FH-104").keys())
		settle(s)
		var again := play(s,p,"FH-104")
		var available := not again.is_empty()
		check(p,"回合唯一 被无效可重用" if cancel else "回合唯一 结算后同名",available == cancel,[available,s.deck[p].size()])
		if cancel:
			if available:
				assert(queue(s,p,"FH-104",again))
				settle(s)
				check(p,"回合唯一 重用结算",s.deck[p].size() == 9,s.deck[p].size())
		else:
			assert(s.begin_priority_window(q))
			check(p,"回合唯一 双方独立",not play(s,q,"FH-104").is_empty(),play(s,q,"FH-104").keys())
			s.pass_response_priority(q)
			s.pass_response_priority(p)
			TurnSteps.end_turn(s)
			TurnSteps.pass_start(s)
			assert(s.begin_priority_window(p))
			check(p,"回合唯一 次回合重置",not play(s,p,"FH-104").is_empty(),play(s,p,"FH-104").keys())
	for second: String in ["S8-90","P1-83"]:
		var cross := state(p)
		unit(cross,p,"M1-04")
		unit(cross,p,"M1-08",1)
		cross.hand[p] = [c("S8-90"),c(second)]
		assert(queue(cross,p,"S8-90",play(cross,p,"S8-90")))
		settle(cross)
		var twice := queue(cross,p,second,play(cross,p,second))
		if twice: settle(cross)
		check(p,"回合唯一 群雄逐鹿 S8-90→"+second,not twice,[twice,cross.graveyard[p].size()])

func strike(s: GameState,u: UnitInstance) -> bool:
	var result := CombatResolver.resolve_combat(s,u,FACE,-1,null,false)
	return result.success

func test_multi(p: int) -> void:
	for id: String in ["P1-41","M8-20"]:
		for used in [false,true]:
			var s := state(p)
			var a := unit(s,p,id)
			s.graveyard[p] = [c("P1-02"),c("P1-03")]
			if used: assert(strike(s,a))
			var opts := PrintDuel.activation_options(s,a)
			var fired := activate(s,a,opts)
			var paid: bool = s.graveyard[p].size() == 1 and s.deck[p].back() in [c("P1-02"),c("P1-03")] if id == "P1-41" else s.deck[1-p].size() == 9
			if not used and a in s.boards[p].face_up_units(): assert(strike(s,a))
			var second := strike(s,a)
			var third := strike(s,a)
			check(p,id+(" 攻击后起动" if used else " 攻击前起动"),fired and paid and second and not third and a.attacks_performed_this_turn == 2,[opts.keys(),paid,a.get_max_attacks_per_turn(),second,third,a in s.boards[p].face_up_units(),s.deck[p].back().id,s.graveyard[p].size()])
	var repeat := state(p)
	var zhao := unit(repeat,p,"P1-41")
	for i in 8: repeat.graveyard[p].append(c("P1-02"))
	for i in 7: assert(activate(repeat,zhao,PrintDuel.activation_options(repeat,zhao)))
	assert(PrintDuel.activation_options(repeat,zhao).is_empty() and zhao.get_max_attacks_per_turn() == 8)
	TurnSteps.end_turn(repeat)
	assert(zhao.get_max_attacks_per_turn() == 1)
	for id: String in ["M5-29","GT-22"]:
		for used in [false,true]:
			var s := state(p)
			var a := unit(s,p,"M1-04")
			if used: assert(strike(s,a))
			s.hand[p] = [c(id)]
			assert(PrintDuel.deploy(s,p,c(id),DEF,0,true))
			var pan: UnitInstance = s.boards[p].defense_slots[0]
			var opts := PrintDuel.entry_options(s,pan)
			var labels := str(opts.keys())
			for i in 4:
				if opts.is_empty(): break
				var chosen: Callable = opts.values()[0]
				for k: String in opts:
					if a.card_data.card_name in k: chosen = opts[k]
				opts = PrintDuel.resolve(chosen)
				if not opts.is_empty(): labels += str(opts.keys())
			if not used and a in s.boards[p].face_up_units(): assert(strike(s,a))
			var second := strike(s,a)
			var third := strike(s,a)
			check(p,id+(" 攻击后进场" if used else " 攻击前进场"),second and not third and a.attacks_performed_this_turn == 2,[labels,a.get_max_attacks_per_turn(),pan.get_max_attacks_per_turn(),second,third])

func test_locks(p: int) -> void:
	var q := 1-p
	for id: String in ["G2-187","WD-77","M1-103"]:
		var s := state(q)
		s.hand[p] = [c(id)]
		s.hand[q] = [c("M1-98"),c("M1-103"),c("M1-04")]
		assert(s.begin_priority_window(p))
		var opts := play(s,p,id)
		var fired := queue(s,p,id,opts)
		if fired: settle(s)
		else:
			s.pass_response_priority(p)
			s.pass_response_priority(q)
		var normal := play(s,q,"M1-98")
		var slipped := queue(s,q,"M1-98",normal)
		if slipped: settle(s)
		assert(s.begin_priority_window(q))
		var instant := Responses.options(s,q)
		var magic := instant.has(c("M1-103"))
		var spirit := instant.has(c("M1-04"))
		s.pass_response_priority(q)
		s.pass_response_priority(p)
		var hp: int = s.player_hp[q]
		TurnSteps.end_turn(s)
		TurnSteps.pass_start(s)
		assert(s.begin_priority_window(q))
		var restored := Responses.options(s,q).has(c("M1-103"))
		check(p,id+" 禁魔",fired and hp == 28 and not slipped and not magic and spirit and restored,[opts.keys(),hp,slipped,magic,spirit,restored])
	for id: String in ["P1-104","IH01-01"]:
		var s := state(p)
		assert(c(id).total_cost == 3 and c(id).attack_power == 2 and c(id).defense_power == 4)
		s.hand[p] = [c(id),c("P1-02")]
		assert(c("P1-02").total_cost == 7 and "三国" in c("P1-02").subtypes)
		s.hand[q] = [c("M1-103"),c("M1-04"),c("M1-08")]
		var normal := PrintDuel.zone_activation_options(s,p,c(id),"hand")
		assert(s.begin_priority_window(p))
		var choices := PrintDuel.zone_activation_options(s,p,c(id),"hand")
		var available := false
		for effect: Dictionary in Responses.activated_effect_options(s,p):
			if effect.card == c(id) and effect.source == "hand": available = true
		var next := choices
		for j in 4:
			if next.is_empty(): break
			var chosen: Callable = next.values()[0]
			for k: String in next:
				if "对方" in k or "对手" in k: chosen = next[k]
			next = PrintDuel.resolve(chosen)
		s.pass_response_priority(p)
		var answers := Responses.options(s,q)
		var blocked := not answers.has(c("M1-103")) and not answers.has(c("M1-04")) and answers.has(c("M1-08"))
		check(p,id+" 曹性",not normal.is_empty() and available and s.player_hp[q] == 27 and blocked and s.hand[p] == [c("P1-02")] and c(id) in s.graveyard[p],[normal.keys(),choices.keys(),available,s.player_hp[q],answers.has(c("M1-103")),answers.has(c("M1-04")),answers.has(c("M1-08"))])
	for who in [p,q]:
		var s := state(who)
		var seal := c("M4-69")
		if who == p:
			s.hand[p] = [seal]
			var opts := play(s,p,seal.id)
			if queue(s,p,seal.id,opts): settle(s)
			check(p,"M4-69 施放",seal in s.boards[p].magic_slots,[opts.keys(),seal in s.boards[p].magic_slots])
			assert(s.boards[p].magic_effect_target(0) == seal)
			s.mana_zone[q].resize(4)
			assert(s.boards[p].magic_effect_target(0) == null)
			s.hand[p].append(c("M1-98"))
			assert(play(s,p,"M1-98").is_empty())
		# 隔离测试，模拟从上回合已经留在魔法区的封印。
		s = state(who)
		assert(s.boards[p].place_magic(seal,0))
		s.hand[who] = [c("M1-98"),c("M1-103")]
		assert(queue(s,who,"M1-98",play(s,who,"M1-98")))
		settle(s)
		var second := queue(s,who,"M1-103",play(s,who,"M1-103"))
		if second: settle(s)
		check(p,"M4-69 场上 P%d第二张" % who,not second,[second,s.player_hp[1-who]])
	for water in [1,2]:
		var s := state(q)
		while not s.stones[p].is_empty(): s.take_stone(p,0)
		for i in 4: s.add_stone(p,c("MS-WATER" if i < water else "MS-FIRE"))
		var sea := unit(s,p,"M12-02")
		unit(s,p,"M1-04",0,DEF)
		var a := unit(s,q,"M1-77")
		var b := unit(s,q,"M1-15",0,DEF)
		s.graveyard[q] = [c("M1-98")]
		if water == 2:
			assert(a.effects_suppressed_this_turn and not b.effects_suppressed_this_turn)
			assert(s.boards[q].move_between_zones(a,DEF,2) and not a.effects_suppressed_this_turn)
			assert(s.boards[q].move_between_zones(a,ATK,0) and a.effects_suppressed_this_turn)
			var stone := s.take_stone(p,0)
			assert(not a.effects_suppressed_this_turn)
			s.add_stone(p,stone)
			var plant := unit(s,q,"M1-45",1)
			assert(plant.effects_suppressed_this_turn)
			var han := unit(s,q,"SP-143",2)
			assert(not plant.effects_suppressed_this_turn and not han.effects_suppressed_this_turn)
		var ability := not PrintDuel.activation_options(s,a).is_empty()
		var back := not PrintDuel.activation_options(s,b).is_empty()
		var hit := CombatResolver.resolve_combat(s,a,GUARD,0,null,false)
		assert(hit.success)
		var suppressed: bool = not ability and hit.piercing_damage_dealt == 0 and hit.counter_damage_to_attacker == 3
		var normal: bool = ability and hit.piercing_damage_dealt == 3 and hit.counter_damage_to_attacker == 0
		s.leave_field(sea,s.hand[p])
		assert(not a.effects_suppressed_this_turn)
		check(p,"M12-02 海渊%d水" % water,back and (suppressed if water == 2 else normal),[ability,back,hit.counter_damage_to_attacker,hit.piercing_damage_dealt])

func test_han(p: int) -> void:
	for mode: String in ["战斗","自身","拒绝","一光","非植物","敌方植物","效果破坏"]:
		var s := state(1-p)
		var han := unit(s,p,"SP-143")
		var side := 1-p if mode == "敌方植物" else p
		var d := han if mode == "自身" else unit(s,side,"M1-04" if mode == "非植物" else "M1-45",0,DEF)
		s.mana_zone[p] = [Enums.Element.LIGHT,Enums.Element.WATER if mode == "一光" else Enums.Element.LIGHT]
		var can_save := mode in ["战斗","自身","拒绝","效果破坏"]
		if mode == "战斗":
			assert(CombatResolver.resolve_combat(s,unit(s,1-p,"M13-18"),GUARD,0,null,false).success)
		else:
			d.current_dp -= 2
			s.leave_field(d,s.graveyard[side],null,false,true)
		var opts := PrintDuel.leave_trigger_options(s)
		var ok := (opts.size() == 2 if can_save else opts.is_empty())
		if not opts.is_empty():
			var action: Callable = opts.values()[-1 if mode == "拒绝" else 0]
			PrintDuel.resolve(action)
			PrintDuel.resolve(action)
		if can_save and mode != "拒绝":
			ok = ok and d in s.boards[p].face_up_units() and d.current_dp == d.max_dp and s.hand[p].size() == 1 and s.graveyard[p].is_empty()
			var another := unit(s,p,"M1-46",2)
			s.leave_field(another,s.graveyard[p],null,false,true)
			ok = ok and another.card_data in s.graveyard[p] and s.pending_leave_triggers.is_empty()
			TurnSteps.end_turn(s)
			s.leave_field(d,s.graveyard[p],null,false,true)
			ok = ok and PrintDuel.leave_trigger_options(s).size() == 2
		else:
			ok = ok and d.card_data in s.graveyard[side] and s.hand[p].is_empty()
			if mode == "拒绝":
				s.leave_field(han,s.graveyard[p],null,false,true)
				ok = ok and PrintDuel.leave_trigger_options(s).size() == 2
		check(p,"韩梅梅 "+mode,ok,opts.keys())

func test_sunce(p: int) -> void:
	for mode: String in ["三国","二重命运","神","效果","魔法","拒绝","一水","三费","满场","己方破坏","无特征","禁止无效"]:
		var q := 1-p
		var s := state(q)
		var id: String = {"二重命运":"M11-21","神":"P2-46","无特征":"M1-04"}.get(mode,"P1-05")
		var d := unit(s,p,id,0,DEF)
		var a := unit(s,q,"P3-S29" if mode == "禁止无效" else "M13-18")
		s.hand[p] = [c("M12-03")]
		s.mana_zone[p] = [Enums.Element.WATER,Enums.Element.WATER,Enums.Element.FIRE,Enums.Element.FIRE]
		if mode == "一水": s.mana_zone[p][1] = Enums.Element.FIRE
		if mode == "三费": s.mana_zone[p].pop_back()
		if mode == "满场":
			for i in 3:
				unit(s,p,"M1-04",i)
				if i > 0: unit(s,p,"M1-04",i,DEF)
		if mode == "魔法":
			assert(s.boards[p].add_magic(c("P1-101")))
			var magic := preload("res://core/FieldMagic.gd")
			magic.destroy(s,p,magic.entries(s,p)[0],false,q)
		elif mode in ["效果","己方破坏","禁止无效"]:
			s.leave_field(d,s.graveyard[p],unit(s,p,"M1-04") if mode == "己方破坏" else a,false,true)
		else:
			assert(CombatResolver.resolve_combat(s,a,GUARD,0,null,false).success)
		var can_save := mode in ["三国","二重命运","神","效果","魔法","拒绝"]
		var opts := PrintDuel.leave_trigger_options(s)
		var label := "放置东国战霸—孙策 · 攻击区3"
		var ok := opts.has(label) == can_save
		if can_save and opts.has(label):
			if mode == "拒绝":
				PrintDuel.resolve(opts["不发动 · 结算破坏"])
			else:
				PrintDuel.resolve(opts[label])
				var sun: UnitInstance = s.boards[p].attack_slots[2]
				ok = ok and sun and sun.card_data.id == "M12-03" and s.hand[p].is_empty() and d.current_dp == d.max_dp and s.graveyard[p].is_empty()
				if mode == "魔法": ok = ok and s.boards[p].magic_count() == 1
		if not can_save or mode == "拒绝": ok = ok and d.card_data in s.graveyard[p] and s.hand[p].size() == 1
		check(p,"孙策 "+mode,ok,opts.size())

func test_field_saves(p: int) -> void:
	for row: Array in [["M12-27","M12-27",0],["SP-96","SP-96",0],["SP-96","M1-04",0],["M12-18","M12-18",10],["M12-18","M1-04",10],["M12-18","M1-04",-1],["P3-X30","P3-X27",13],["M13-71","M13-18",0],["M11-32","M11-34",0],["SP-96","M1-04",-1]]:
		var s := state(p)
		var id: String = row[0]
		var d := unit(s,p,row[1],0,DEF)
		var a := unit(s,1-p,"M13-18")
		if id == "M11-32": s.add_stone(p,c(id))
		elif id in ["P3-X30","M13-71"]:
			s.hand[p] = [c(id)]
			assert(queue(s,p,id,play(s,p,id)))
			settle(s)
			assert(c(id) in s.boards[p].magic_slots)
		elif id != row[1]: unit(s,p,id)
		if row[2] != -1: d.take_damage(20)
		s.leave_field(d,s.graveyard[p],d if id == "SP-96" and row[2] == -1 else a,false,true)
		var opts := PrintDuel.leave_trigger_options(s)
		if not opts.is_empty(): PrintDuel.resolve(opts.values()[0])
		var ok := d in s.boards[p].face_up_units() and d.current_dp == d.max_dp and s.graveyard[p].is_empty()
		if row[2] == -1: ok = opts.is_empty() and d.card_data in s.graveyard[p]
		if row[2] > 0: ok = ok and d.current_ap == row[2] and d.max_dp == row[2]
		if id in ["M11-32","M13-71"]: ok = ok and s.hand[p].size() == 2 and s.player_hp[p] == (25 if id == "M13-71" else 30)
		if id == "M12-27": ok = ok and opts.is_empty()
		if row[2] >= 0 and id != "M13-71":
			d.take_damage(20)
			s.leave_field(d,s.graveyard[p],a)
			ok = ok and d.card_data in s.graveyard[p] and s.pending_leave_triggers.is_empty()
		check(p,"场上保护 "+id+" "+row[1],ok,opts.keys())

func test_save_costs(p: int) -> void:
	for row: Array in [["P3-X23","P2-100","hand",0],["M12-81","M12-69","hand",2],["M12-33","M1-98","grave",0],["M13-15","M13-59","hand",1],["M13-15","M13-59","grave",1],["M14-12","M1-98","grave",0],["M10-52","SP-128","hand",2],["M10-52","SP-128","grave",2],["M10-52","SP-128","field",2],["M12-08","M1-04","hand",0]]:
		var s := state(p)
		var d := unit(s,p,row[0])
		var a := unit(s,1-p,"M1-04")
		var cost := c(row[1])
		if row[0] == "M12-08": assert(s.boards[p].add_magic(c("M12-55")))
		if row[0] == "M10-52": s.hand[1-p] = [c("M1-04")]
		match row[2]:
			"hand": s.hand[p] = [cost]
			"grave": s.graveyard[p] = [cost]
			"field": unit(s,p,row[1],1)
		d.take_damage(24)
		s.leave_field(d,s.graveyard[p],a)
		var opts := PrintDuel.leave_trigger_options(s)
		var ok := opts.size() == 2
		if ok:
			var next := PrintDuel.resolve(opts.values()[0])
			if not next.is_empty(): PrintDuel.resolve(next.values()[-1])
		ok = ok and d.current_dp == d.max_dp and d in s.boards[p].face_up_units() and s.hand[p].size() == row[3]
		var discarded: bool = row[0] in ["P3-X23","M12-81","M12-08"]
		ok = ok and cost in (s.graveyard[p] if discarded else s.removed[p])
		if row[0] == "M10-52": ok = ok and s.hand[1-p].is_empty()
		if row[0] == "M13-15": ok = ok and s.player_hp[1-p] == 27
		if row[0] == "M14-12": ok = ok and a.card_data in s.graveyard[1-p]
		if row[0] == "P3-X23":
			s.hand[p] = [cost]
			s.leave_field(d,s.graveyard[p],a,false,true)
			ok = ok and d.card_data in s.graveyard[p] and s.pending_leave_triggers.is_empty()
		check(p,"支付保护 "+row[0]+" "+row[2],ok,opts.keys())

func test_support(p: int) -> void:
	for row: Array in [["M1-15","SP-106"],["M1-97","M13-29"],["M1-20","M13-40"],["M13-17","M14-43"],["M14-29","P2-03"],["P3-X33","P2-11"],["M12-25","M1-66"]]:
		var s := state(p)
		var d := unit(s,p,row[0])
		var a := unit(s,1-p,"M1-04")
		s.hand[p] = [c(row[1])]
		d.take_damage(20)
		s.leave_field(d,s.graveyard[p],a)
		var opts := PrintDuel.leave_trigger_options(s)
		var label := PrintDuel.placement_label(c(row[1]),DEF,2)
		if opts.has(label):
			var follow := PrintDuel.resolve(opts[label])
			if not follow.is_empty(): PrintDuel.resolve(follow.values()[0])
		var ok := opts.has(label) and s.boards[p].defense_slots[2] != null and d.current_dp == d.max_dp and d in s.boards[p].face_up_units()
		match row[1]:
			"SP-106": ok = ok and d.immune_to_opponent_battle_spirit_effects() and d.immune_to_opponent_magic_effects()
			"M13-40": ok = ok and a.card_data in s.graveyard[1-p]
			"M14-43": ok = ok and a.card_data in s.graveyard[1-p] and s.hand[p].size() == 1
			"P2-03":
				TurnSteps.end_turn(s)
				ok = ok and d.card_data in s.removed[p]
		check(p,"手牌救援 "+row[0]+" "+row[1],ok,opts.size())

func test_groups(p: int) -> void:
	for id: String in ["M12-31","SP-144","M12-69"]:
		for ready: bool in [false,true]:
			var s := state(p)
			var d := unit(s,p,{"M12-31":"AS-59","SP-144":"SP-144","M12-69":"M12-81"}[id],0,DEF)
			var original_rider: UnitInstance
			if ready:
				match id:
					"M12-31": s.add_stone(p,c(id))
					"SP-144":
						original_rider = unit(s,p,"M4-40",1)
						assert(PrintDuel.Groups.attach(s,d,original_rider.card_data,original_rider))
					"M12-69":
						s.hand[p] = [c(id)]
						assert(queue(s,p,id,play(s,p,id)))
						settle(s)
			d.take_damage(30)
			s.leave_field(d,s.graveyard[p],unit(s,1-p,"M1-08"))
			var options := PrintDuel.leave_trigger_options(s)
			if not options.is_empty(): PrintDuel.resolve(options.values()[0])
			var ok := options.is_empty() and d.card_data in s.graveyard[p]
			if ready:
				var a: UnitInstance = s.boards[p].attack_slots[0]
				ok = a != null and d.current_dp == d.max_dp and d.card_data not in s.graveyard[p]
				if id == "M12-31": ok = ok and a.card_data == c(id) and d.card_data in a.mounted_spirits and s.deck[p].size() == 9 and c(id) not in s.stones[p]
				if id == "M12-69": ok = ok and a == d and d.attached_enchantments.size() == 1
				if id == "SP-144": ok = ok and d.mounted_spirits.is_empty() and a == original_rider
			check(p,"组群保护 "+id,ok,options.size())

func formation_setup(s: GameState,p: int,card: CardData) -> void:
	unit(s,1-p,"M1-08")
	if card.id == "MR-107":
		for slot in 3: unit(s,p,"AS-35",slot)
	elif card.id == "QX-110":
		for slot in 2:
			unit(s,p,"M1-12",slot)
			unit(s,p,"M1-03",slot,DEF)
	elif card.id == "P1-99": unit(s,p,"P1-01")
	elif card.id in PrintDuel.Formation.SUPPLY:
		for slot in 3: unit(s,p,"M1-27",slot)
	else:
		unit(s,p,"M1-21")
		unit(s,p,"M1-79",0,DEF)
