extends "res://tools/audit_priority_rules.gd"

const ID := "ST2-30"
const HAND := "放置四费以下魔装战魂"
const RETURN := "选择三张魔装回手"

func run() -> void:
	CardDatabase.initialize()
	for p in 2:
		_hand_limit(p)
		_public_grave(p)
		_attachment_targets(p)
		_lost_target(p)
		_lost_placement(p)
		_shape_count(p)
	print("ARMOR MAGIC ",checked," 差异 ",failed)
	quit(1 if failed or checked != 24 else 0)

func _find(options: Dictionary, clue: String) -> Callable:
	for label: String in options:
		if clue in label: return options[label]
	return Callable()

func _declare(s: GameState, u: UnitInstance, effect: Callable, label: String) -> bool:
	return s.queue_chain_effect(u.owner_id,u.card_data,"field",label,effect,s.effect_chain.is_open,u)

func _execute(s: GameState, placement: String = "") -> void:
	assert(not s.pass_response_priority(s.response_player))
	assert(s.pass_response_priority(s.response_player))
	while not s.effect_chain.items.is_empty():
		var item := s.pop_chain_effect()
		var options := PrintDuel.resolve(item.effect)
		if not options.is_empty():
			var next := _find(options,placement)
			assert(next.is_valid(),str(options.keys()))
			assert(PrintDuel.resolve(next).is_empty())
		s.complete_chain_card()
	s.finish_chain_resolution()

func _pick_three(s: GameState,u: UnitInstance,clues: Array[String]) -> Dictionary:
	var effect := _find(PrintDuel.activation_options(s,u),RETURN)
	if not effect.is_valid(): return {}
	var options := EffectChain.additional_choices(effect)
	for clue: String in clues:
		effect = _find(options,clue)
		if not effect.is_valid(): return {}
		options = EffectChain.additional_choices(effect)
	return options

func _hand_limit(p: int) -> void:
	var s := state(p)
	var armor := unit(s,p,ID)
	var shield := c("ST2-28")
	var sword := c("ST2-29")
	var crossbow := c("ST3-30")
	var other := c("M1-65")
	s.hand[p] = [crossbow,other]
	var blocked := not _find(PrintDuel.activation_options(s,armor),HAND).is_valid()
	s.hand[p].append_array([shield,sword,shield])
	var declared := _declare(s,armor,_find(PrintDuel.activation_options(s,armor),HAND),HAND)
	var stayed: bool = shield in s.hand[p] and s.player_hp[p] == 30
	_execute(s,"盾魔")
	declared = _declare(s,armor,_find(PrintDuel.activation_options(s,armor),HAND),HAND) and declared
	_execute(s,"剑魔")
	var third := _find(PrintDuel.activation_options(s,armor),HAND).is_valid()
	check(p,"L033 ST2-30 手牌放置在结算、四费限制、两次用满",blocked and declared and stayed and not third and s.player_hp[p] == 28 and s.hand[p] == [crossbow,other,shield],s.hand[p])
	check(p,"L033 ST2-30 两段起动独立且通常部署次数未占用",_find(PrintDuel.activation_options(s,armor),RETURN).is_valid() and not s.spirit_used(p),s.spirit_used(p))

func _public_grave(p: int) -> void:
	var s := state(p)
	var armor := unit(s,p,ID,0)
	unit(s,p,"ST2-28",1)
	unit(s,p,"ST2-29",2)
	for i in 3: unit(s,p,"M1-07",i,DEF)
	var crossbow := c("ST3-30")
	s.graveyard[p] = [crossbow,c("M1-65")]
	var opts := _pick_three(s,armor,["盾魔","剑魔","铠魔"])
	var declared := _declare(s,armor,_find(opts,"墓地1"),RETURN)
	var untouched: bool = s.hand[p].is_empty() and s.boards[p].face_up_units().size() == 6
	_execute(s,"弩魔")
	var back := [c("ST2-28"),c("ST2-29"),c(ID)]
	var returned: bool = s.hand[p] == back
	check(p,"L033 ST2-30 满场三张先回手，墓地五费战魂入场且自伤",declared and untouched and returned and s.graveyard[p] == [c("M1-65")] and s.player_hp[p] == 29,[returned,s.graveyard[p],opts.keys()])
	var entry := PrintDuel.leave_trigger_options(s)
	check(p,"L033 ST2-30 效果放置仍登记弩魔的进场触发",not entry.is_empty() and (s.boards[p].attack_slots[0] or s.boards[p].attack_slots[1] or s.boards[p].attack_slots[2]),entry.keys())

func _attachment_targets(p: int) -> void:
	var s := state(p)
	var armor := unit(s,p,ID,0)
	var guard := unit(s,p,"ST2-28",1)
	var host := unit(s,p,"M1-65",2)
	var sword := c("ST2-29")
	PrintDuel.attach_arm(host,sword,p,null,s)
	var stone := c("ST3-30")
	s.add_stone(p,stone)
	var opts := _pick_three(s,armor,["武装1","盾魔","铠魔"])
	var entered := _declare(s,armor,_find(opts,"从手牌放置"),RETURN)
	_execute(s,"剑魔")
	check(p,"L033 ST2-30 可回手魔装附件，不能把原为魔装的法力石当对象",
		entered and host in s.boards[p].face_up_units() and host.attached_arms.is_empty() and stone in s.stones[p] and guard.card_data in s.hand[p] and s.player_hp[p] == 29,
		[entered,host.attached_arms.size(),s.hand[p],s.player_hp[p]])
	var t := state(p)
	armor = unit(t,p,ID,0)
	guard = unit(t,p,"ST2-28",1)
	PrintDuel.attach_arm(guard,sword,p,null,t)
	opts = _pick_three(t,armor,["武装1","盾魔","铠魔"])
	entered = _declare(t,armor,_find(opts,"从手牌放置"),RETURN)
	_execute(t,"剑魔")
	check(p,"L033 ST2-30 同组群基础卡与武装分别计作两张",entered and t.hand[p].size() == 2 and t.player_hp[p] == 29,t.hand[p])

func _lost_target(p: int) -> void:
	var q := 1-p
	var s := state(p)
	var armor := unit(s,p,ID,0)
	var shield := unit(s,p,"ST2-28",1)
	unit(s,p,"ST2-29",2)
	var enemy := unit(s,q,"M1-65")
	var opts := _pick_three(s,armor,["盾魔","剑魔","铠魔"])
	assert(_declare(s,armor,_find(opts,"从手牌放置"),RETURN))
	var remove := s.leave_field.bind(shield,s.graveyard[p],enemy,false,true,q)
	assert(s.queue_chain_effect(q,enemy.card_data,"field","破坏盾魔",remove,true,enemy))
	_execute(s)
	check(p,"L033 ST2-30 失去一个公开对象仍回手余牌，无后续放置和伤害",s.hand[p] == [c("ST2-29"),c(ID)] and s.graveyard[p] == [c("ST2-28")] and s.player_hp[p] == 30,[s.hand[p],s.player_hp[p]])
	var t := state(p)
	armor = unit(t,p,ID,0)
	enemy = unit(t,q,"M1-65")
	t.hand[p].append(c("ST2-28"))
	assert(_declare(t,armor,_find(PrintDuel.activation_options(t,armor),HAND),HAND))
	remove = t.leave_field.bind(armor,t.graveyard[p],enemy,false,true,q)
	assert(t.queue_chain_effect(q,enemy.card_data,"field","破坏铠魔",remove,true,enemy))
	_execute(t,"盾魔")
	check(p,"L033 ST2-30 铠魔来源离场不撤销已宣言的起动",t.player_hp[p] == 29 and t.graveyard[p] == [c(ID)] and t.hand[p].is_empty(),t.graveyard[p])

func _shape_count(p: int) -> void:
	var s := state(p)
	var armor := unit(s,p,ID,0)
	var host := unit(s,p,"M1-65",1)
	s.hand[p] = [c("ST2-28"),c("ST2-29"),c("ST2-28")]
	assert(_declare(s,armor,_find(PrintDuel.activation_options(s,armor),HAND),HAND))
	_execute(s,"盾魔")
	PrintDuel.SoulArms._equip(s,armor,host)
	host.attached_arms[0].erase("identity")
	var ability := _find(PrintDuel.activation_options(s,host),HAND)
	assert(_declare(s,host,ability,HAND))
	var source := s.effect_chain.items[0]
	var right_source: bool = source.card.id == ID and source.source_zone == "arm"
	_execute(s,"剑魔")
	var still_used := not _find(PrintDuel.activation_options(s,host),HAND).is_valid()
	var info := host.attached_arms[0]
	assert(s.boards[p].defense_slots[2] == null)
	PrintDuel.SoulArms._liberate(s,host,0,info,DEF,2)
	var liberated: UnitInstance = s.boards[p].defense_slots[2]
	var still_shared := not _find(PrintDuel.activation_options(s,liberated),HAND).is_valid()
	check(p,"L033 ST2-30 武装起动保有来源，结界与解放不刷新次数",right_source and still_used and still_shared and s.player_hp[p] == 28,[right_source,still_used,still_shared])
	TurnSteps.end_turn(s)
	TurnSteps.pass_start(s)
	assert(s.begin_priority_window(p))
	check(p,"L033 ST2-30 次数回合间更新并可在对方自由时机起动",_find(PrintDuel.activation_options(s,liberated),HAND).is_valid(),s.response_player)

func _lost_placement(p: int) -> void:
	var q := 1-p
	var s := state(p)
	var armor := unit(s,p,ID,0)
	unit(s,p,"ST2-28",1)
	unit(s,p,"ST2-29",2)
	var enemy := unit(s,q,"M1-65")
	var crossbow := c("ST3-30")
	s.graveyard[p] = [crossbow]
	var opts := _pick_three(s,armor,["盾魔","剑魔","铠魔"])
	assert(_declare(s,armor,_find(opts,"墓地1"),RETURN))
	var exile := s.move_card_to_removed.bind(p,crossbow,"graveyard",0)
	assert(s.queue_chain_effect(q,enemy.card_data,"field","移出弩魔",exile,true,enemy))
	_execute(s)
	check(p,"L033 ST2-30 三张均回手后，失去墓地对象仍结算并列伤害",
		s.hand[p].size() == 3 and s.boards[p].face_up_units().is_empty() and s.player_hp[p] == 29 and s.removed[p] == [crossbow],s.player_hp[p])
	var t := state(p)
	armor = unit(t,p,ID)
	enemy = unit(t,q,"M1-65")
	var shield := c("ST2-28")
	t.hand[p] = [shield]
	assert(_declare(t,armor,_find(PrintDuel.activation_options(t,armor),HAND),HAND))
	exile = t.move_card_to_removed.bind(p,shield,"hand",0)
	assert(t.queue_chain_effect(q,enemy.card_data,"field","移出盾魔",exile,true,enemy))
	_execute(t)
	check(p,"L033 ST2-30 第一段放置失败时不结算然后的伤害",t.player_hp[p] == 30 and t.removed[p] == [shield],t.player_hp[p])
