extends "res://tools/audit_priority_rules.gd"

func run() -> void:
	CardDatabase.initialize()
	for p in 2:
		lost_unit_target(p)
		controlled_spell_target(p)
		lost_shield_target(p)
		controlled_shield_target(p)
		for stolen: bool in [false,true]:
			source_control(p,stolen,false)
			source_control(p,stolen,true)
	print("THEN TARGETS ",checked," 差异 ",failed)
	quit(1 if checked != 16 or failed else 0)

func option(choices: Dictionary,fragment: String) -> Dictionary:
	for label: String in choices:
		if fragment in label: return {label:choices[label]}
	return {}

func lost_unit_target(p: int) -> void:
	var q := 1-p
	var s := state(p)
	var source := unit(s,p,"M4-05")
	var target := unit(s,q,"M1-65")
	var options := option(PrintDuel.activation_options(s,source),target.card_data.card_name)
	assert(not options.is_empty())
	assert(s.queue_chain_effect(p,source.card_data,"field",options.keys()[0],options.values()[0],false,source))
	s.hand[q] = [c("G1-27")]
	assert(queue(s,q,"G1-27",option(play(s,q,"G1-27"),target.card_data.card_name)))
	settle(s)
	check(p,"真红的唯一指定战魂先回手，原效果应失败",target.card_data in s.hand[q] and source in s.boards[p].face_up_units() and source.card_data not in s.graveyard[p],
		[target.card_data in s.hand[q],source in s.boards[p].face_up_units(),source.card_data in s.graveyard[p]])

func controlled_spell_target(p: int) -> void:
	var q := 1-p
	var s := state(p)
	var target := unit(s,p,"M1-77")
	var before := target.current_dp
	s.hand[p] = [c("KS-81")]
	assert(queue(s,p,"KS-81",option(play(s,p,"KS-81"),target.card_data.card_name)))
	s.hand[q] = [c("M12-54")]
	assert(queue(s,q,"M12-54",option(play(s,q,"M12-54"),target.card_data.card_name)))
	settle(s)
	var shield := s.used.has("M1-106:%d" % p)
	check(p,"苦肉计目标先被金钵夺取，原效果应失败",target.owner_id == q and target in s.boards[q].face_up_units() and target.current_dp == before and not shield,
		[target.owner_id,target.current_dp,before,shield])


func strategy(s: GameState,p: int,hurt: UnitInstance,shield: UnitInstance) -> bool:
	s.hand[p] = [c("KS-81")]
	var opts := option(play(s,p,"KS-81"),"计谋 · 伤害"+PrintDuel.M1Units.label(p,hurt))
	assert(not opts.is_empty())
	var stage := EffectChain.additional_choices(opts.values()[0])
	return queue(s,p,"KS-81",option(stage,PrintDuel.M1Units.label(p,shield)))

func lost_shield_target(p: int) -> void:
	var q := 1-p
	var s := state(p)
	var hurt := unit(s,p,"M1-11")
	var shield := unit(s,p,"M1-65",1)
	unit(s,p,"M1-33",2)
	var before := hurt.current_dp
	assert(strategy(s,p,hurt,shield))
	s.hand[q] = [c("G1-27")]
	assert(queue(s,q,"G1-27",option(play(s,q,"G1-27"),shield.card_data.card_name)))
	settle(s)
	var protection := preload("res://core/M23Protection.gd").latest(s,"absorb",shield)
	check(p,"计谋只丢失防伤对象，原伤害仍结算",hurt.current_dp == before-3 and shield.card_data in s.hand[p] and protection.is_empty(),
		[hurt.current_dp,before,shield.card_data in s.hand[p],protection])

func controlled_shield_target(p: int) -> void:
	var q := 1-p
	var s := state(p)
	var hurt := unit(s,p,"M1-11")
	var shield := unit(s,p,"M1-65",1)
	unit(s,p,"M1-33",2)
	var before := hurt.current_dp
	assert(strategy(s,p,hurt,shield))
	s.hand[q] = [c("M12-54")]
	assert(queue(s,q,"M12-54",option(play(s,q,"M12-54"),shield.card_data.card_name)))
	settle(s)
	var protection := preload("res://core/M23Protection.gd").latest(s,"absorb",shield)
	check(p,"计谋的防伤对象换控制方后仍可合法获得防伤",hurt.current_dp == before-3 and shield.owner_id == q and protection.get("value",0) == 3,
		[hurt.current_dp,before,shield.owner_id,protection.get("value",0)])

func source_control(p: int,stolen: bool,automatic: bool) -> void:
	var q := 1-p
	var s := state(p)
	var source := unit(s,p,"FH-114")
	var target := unit(s,q,"M1-65")
	var guard := unit(s,q,"G1-42" if automatic else "M14-18",0,DEF)
	guard.face_down = not automatic
	var before := target.current_dp
	var options := option(PrintDuel.activation_options(s,source),target.card_data.card_name)
	assert(not options.is_empty())
	assert(s.queue_chain_effect(p,source.card_data,"field",options.keys()[0],options.values()[0],false,source))
	if stolen:
		s.hand[q] = [c("M12-54")]
		assert(queue(s,q,"M12-54",option(play(s,q,"M12-54"),source.card_data.card_name)))
	settle(s)
	var choice := option(PrintDuel.leave_trigger_options(s),"洛克·内斯")
	if not choice.is_empty(): PrintDuel.resolve(choice.values()[0])
	var ownership_ok: bool = source.owner_id == (q if stolen else p) and source.card_data in s.graveyard[p]
	var protection_ok: bool = choice.is_empty() == automatic and target.current_dp == before and not guard.face_down
	check(p,"撼天雷原发动方不变（金钵夺走来源 %s），%s防伤" % [stolen,guard.card_data.card_name],ownership_ok and protection_ok,
		[source.owner_id,source.card_data in s.graveyard[p],target.current_dp,before,guard.face_down,choice.keys()])
