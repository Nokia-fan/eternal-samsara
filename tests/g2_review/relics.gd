extends "res://tests/g2_review/basis.gd"
## 战斗中、手牌规则和额外卡组规则从不同事件进入。
func _init() -> void:
	CardDatabase.initialize()
	_blade()
	_blade_hand()
	_fall()
	_doom()
	print("G2_RELICS_OK")
	quit()

func _blade() -> void:
	for mode: String in ["主攻","防守","载具","免疫","失效","响应离场","响应免疫","旁观"]:
		var s := state()
		var p := 1 if mode == "防守" else 0
		var blade := unit(s,p,"G2-106",0,DEF if p else ATK)
		var id := "G2-04"
		if mode == "载具": id = "G2-03"
		if mode == "免疫": id = "G2-131"
		var other := unit(s,1-p,id,0,ATK if p else DEF)
		var attacker := other if p else blade
		if mode == "旁观": attacker = unit(s,p,"G2-04",1)
		if mode == "失效": blade.effects_suppressed_this_turn = true
		assert(labels(PrintDuel.activation_options(s,blade),"移出交战").is_empty())
		var battle := CombatResolver.resolve_combat(s,attacker,GUARD,0,null,false,true)
		assert(battle.success,mode)
		if mode in ["载具","免疫","失效","旁观"]:
			assert(labels(PrintDuel.activation_options(s,blade),"移出交战").is_empty())
			assert(s.removed[1-p].is_empty())
			continue
		assert(battle.get("awaiting_response",false),mode)
		if p: assert(not s.pass_response_priority(0))
		var response := RESPONSE.activated_effect_options(s,p)
		assert(response.size() == 1 and response[0].source_unit == blade)
		assert(labels(response[0].options,"移出交战").size() == 1)
		activate(s,blade,"移出交战")
		if mode == "响应离场":
			assert(s.leave_field(other,s.hand[1-p]))
			unit(s,1-p,id,0,DEF)
		if mode == "响应免疫": other.temporary_activation_immunity = true
		resolve_top(s)
		if mode.begins_with("响应"):
			assert(s.removed[1-p].is_empty() and s.boards[1-p].defense_slots[0] != null)
			continue
		assert(s.removed[1-p] == [other.card_data] and s.graveyard[1-p].is_empty())
		var continued := CombatResolver.resume_combat(s)
		if p: assert(continued.battle_cancelled)
		else:
			assert(continued.retarget.has("对方玩家"))
			pick(continued.retarget,"对方玩家")
			assert(s.player_hp[1] == 24 and blade.has_attacked_this_turn)
	print("G2-106 PASS 自由时机二，主攻及防守移出交战战魂，改选、战斗取消、载具、免疫及同位替换")

func _blade_hand() -> void:
	for mode: String in ["突袭","超圣骸起动","敌方战魂","敌方魔法","自然","己方","防止","代受","超圣骸不算圣骸","已入场","取消","展示丢失"]:
		var s := state()
		var c := card("G2-106")
		var show := card("G2-98")
		var relic := unit(s,0,"G2-105")
		var foe := unit(s,1,"G2-60",0,DEF)
		s.hand[0] = [c,card("G2-105"),show]
		if mode == "超圣骸不算圣骸": s.hand[0].erase(show)
		if mode == "已入场": unit(s,0,"G2-106",1)
		match mode:
			"突袭":
				combat(s,relic,GUARD)
				assert(s.player_hp[1] == 29)
			"超圣骸起动":
				activate(s,relic,"敌方防1")
				resolve_top(s)
				assert(foe.current_dp == 1)
			"敌方战魂": DamageResolver.from_unit_to_player(s,0,3,foe)
			"自然": s.apply_damage_to_player(0,2)
			"己方": s.apply_damage_to_player(0,2,false,0)
			"防止":
				foe.temporary_prevent_all_damage = true
				assert(not DamageResolver.deal(s,foe,3,relic))
			"代受":
				DamageResolver.set_redirect(s,0,relic)
				DamageResolver.from_unit_to_player(s,0,2,foe)
				assert(relic.current_dp == 4 and s.player_hp[0] == 30)
			_: s.apply_damage_to_player(0,2,false,1)
		var options := events(s)
		if mode in ["自然","己方","防止","代受","超圣骸不算圣骸","已入场"]:
			assert(options.is_empty(),mode)
			continue
		assert(s.pending_leave_triggers.size() == 1 and s.pending_leave_triggers[0].effect_kind == "rule",mode)
		assert(labels(options,"不破").size() == 1 and labels(options,"真破苍").is_empty())
		if mode == "取消":
			take(s,"不发动")
			assert(s.hand[0].size() == 3)
			continue
		if mode == "展示丢失":
			s.hand[0].erase(show)
			assert(pick(options,"展示").is_empty() and c in s.hand[0])
			continue
		var place := pick(options,"展示")
		assert(place.size() == 5)
		pick(place,"防守区2")
		assert(s.boards[0].defense_slots[1].card_data == c)
		assert(s.hand[0] == [card("G2-105"),show] and not s.spirit_used(0))
	print("G2-106 PASS 超圣骸战魂、对手实伤两类规则，突袭去重、展示圣骸、代受和防止、放置与通常部署分开")

func _fall() -> void:
	for mode: String in ["战斗","对方效果","己方效果","移回手牌","转石","封印三","取消","旧印","伪同名"]:
		var s := state()
		var c := card("G2-113")
		var id := "M3-62" if mode == "旧印" else ("G2-105" if mode == "伪同名" else "G2-112")
		var old := unit(s,1,id,0,DEF)
		var foe := unit(s,0,"G2-105")
		s.extra_deck[1] = [c]
		if mode == "封印三": s.used["g2_seal_iii_1"] = true
		match mode:
			"战斗": combat(s,foe,GUARD)
			"己方效果": assert(s.leave_field(old,s.graveyard[1],old,false,true,1))
			"移回手牌": assert(s.leave_field(old,s.hand[1],foe))
			"转石": assert(s.leave_field(old,s.stones[1],foe))
			_: assert(s.leave_field(old,s.graveyard[1],foe,false,true,0))
		if mode in ["己方效果","转石","封印三","伪同名"]:
			assert(events(s).is_empty(),mode)
			continue
		assert(not events(s).is_empty() and s.pending_leave_triggers[0].effect_kind == "rule",mode)
		if mode == "取消":
			take(s,"不发动")
			assert(s.extra_deck[1] == [c])
			continue
		take(s,"攻击区3")
		assert(s.boards[1].attack_slots[2].card_data == c and s.extra_deck[1].is_empty())
		assert(not s.spirit_used(1))
	print("G2-113 PASS 神落两版战斗、破坏和非破坏离场，排除己方效果、转石、封印三与其他卡，额外卡组可选放置")

func _doom() -> void:
	for mode: String in ["战魂","魔法","法力石","圣域","失效","无对象","对象丢失","来源离场","对方回合"]:
		var s := state()
		var p := 1 if mode == "对方回合" else 0
		var q := 1-p
		var u := unit(s,p,"G2-113")
		var foe: UnitInstance
		if mode == "失效": u.effects_suppressed_this_turn = true
		match mode:
			"法力石": s.add_stone(q,card("G2-04"))
			"魔法": assert(s.boards[q].place_magic(card("G2-224"),0))
			"无对象": unit(s,q,"G2-131")
			"圣域": assert(s.boards[q].place_magic(card("G2-200"),0))
			_: foe = unit(s,q,"G2-60")
		end_turn(s)
		var options := events(s)
		if mode in ["失效","无对象","圣域"]:
			assert(options.is_empty() and u in s.boards[p].face_up_units())
			continue
		assert(labels(options,"破坏").size() == 1,mode)
		if mode == "对象丢失": assert(s.leave_field(foe,s.hand[q]))
		if mode == "来源离场": assert(s.leave_field(u,s.graveyard[p]))
		pick(options,"破坏")
		if mode in ["对象丢失","来源离场"]:
			assert(s.removed[p].is_empty() and s.graveyard[q].is_empty())
			continue
		assert(s.removed[p] == [u.card_data] and not u in s.boards[p].face_up_units())
		assert(s.graveyard[q] == [card("G2-224" if mode == "魔法" else ("G2-04" if mode == "法力石" else "G2-60"))],mode)
	print("G2-113 PASS 双方回合末，移出自身后破坏战魂、魔法或法力石，双方实例丢失、全免疫及失效对照")
