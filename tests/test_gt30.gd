extends "res://tools/audit_priority_rules.gd"

const PRINT := "GT-30"
const BOAT := "M2-15"
const SKILL := "从手牌放置水属性载具"

func run() -> void:
	CardDatabase.initialize()
	for p in 2:
		placement(p)
		threshold(p)
		source_leaves(p)
		slot_changes(p)
		combat_print(p)
	print("GT30 ",checked," 差异 ",failed)
	quit(1 if checked != 10 or failed else 0)

func find(options: Dictionary,text: String) -> String:
	for title: String in options:
		if text in title: return title
	return ""

func fire(s: GameState,u: UnitInstance) -> bool:
	var choices := PrintDuel.activation_options(s,u)
	var title := find(choices,SKILL)
	return not title.is_empty() and s.queue_chain_effect(u.owner_id,u.card_data,"field",title,choices[title],false,u)

func resolve_link(s: GameState) -> Dictionary:
	assert(not s.pass_response_priority(s.response_player))
	assert(s.pass_response_priority(s.response_player))
	var link := s.pop_chain_effect()
	return PrintDuel.resolve(link.effect)

func placement(p: int) -> void:
	var s := state(p)
	var ship := unit(s,p,PRINT)
	var other := c(BOAT)
	unit(s,p,"M1-04",1)
	s.hand[p] = [c("M1-38"),c("M1-08"),other]
	var stock := s.available_mana(p).duplicate()
	s.used["vehicle_%d" % p] = true
	var pay := ActionValidator.can_play_card(s,p,other,DEF,1) == Enums.ActionResult.FAIL_LIMIT_REACHED
	var record := ship.card_data.is_instant and ship.card_data.has_piercing and ship.card_data.boarding_capacity == 2
	record = record and ship.card_data.boarding_trait == "海盗" and CardDatabase.canonical_id(ship.card_data) == PRINT
	assert(fire(s,ship))
	var secret: bool = s.effect_chain.items[0].label == "从手牌放置水属性载具 · 支付通常法力费用"
	var menu := resolve_link(s)
	var title := find(menu,other.card_name)
	var hidden := not title.is_empty() and other.card_name not in EffectChain.public_label(title)
	assert(menu.size() == 1)
	var positions := PrintDuel.resolve(menu[title])
	var slot := find(positions,"防守区2")
	assert(not slot.is_empty())
	PrintDuel.resolve(positions[slot])
	s.finish_chain_resolution()
	var placed := s.boards[p].defense_slots[1] as UnitInstance
	var exhausted := find(PrintDuel.activation_options(s,ship),SKILL).is_empty()
	check(p,"奋进号检视手牌、按通常门槛选位且不占通常使用次数",record and pay and secret and hidden and exhausted and placed and placed.card_data == other and other not in s.hand[p] and s.available_mana(p) == stock,[record,pay,hidden,exhausted])

func threshold(p: int) -> void:
	var s := state(p)
	var ship := unit(s,p,PRINT)
	var other := c(BOAT)
	s.hand[p] = [other]
	var enough := not find(PrintDuel.activation_options(s,ship),SKILL).is_empty()
	while s.stones[p].size() > 0: s.take_stone(p,0)
	for i in 8: s.add_stone(p,c("MS-FIRE"))
	s.add_stone(p,c("MS-WATER"))
	var blocked := find(PrintDuel.activation_options(s,ship),SKILL).is_empty()
	s.add_stone(p,c("MS-WATER"))
	s.add_stone(p,c("MS-WATER"))
	assert(fire(s,ship))
	for i in 3: s.take_stone(p,s.stones[p].size()-1)
	var menu := resolve_link(s)
	s.finish_chain_resolution()
	var exhausted := find(PrintDuel.activation_options(s,ship),SKILL).is_empty()
	check(p,"满足通常费用才可选，响应间缺水时手牌仍在原处",enough and blocked and menu.is_empty() and other in s.hand[p] and exhausted,s.hand[p].size())

func source_leaves(p: int) -> void:
	var q := 1-p
	var s := state(q)
	var ship := unit(s,p,PRINT)
	s.hand[p] = [c(BOAT)]
	unit(s,q,"M1-28")
	s.hand[q] = [c("M1-110")]
	assert(s.begin_priority_window(p) and fire(s,ship))
	var options := play(s,q,"M1-110")
	var key := find(options,ship.card_data.card_name)
	assert(not key.is_empty() and queue(s,q,"M1-110",{key:options[key]}))
	settle(s)
	var placed := s.boards[p].defense_slots[0] as UnitInstance
	check(p,"奋进号离场后已宣言的能力仍能放置水载具",ship.card_data in s.hand[p] and placed and placed.card_data == c(BOAT) and not s.used.has("vehicle_%d" % p),s.hand[p].size())

func slot_changes(p: int) -> void:
	var s := state(p)
	var ship := unit(s,p,PRINT)
	s.hand[p] = [c(BOAT)]
	assert(fire(s,ship))
	var menu := resolve_link(s)
	var places := PrintDuel.resolve(menu.values()[0])
	var key := find(places,"防守区2")
	assert(not key.is_empty())
	unit(s,p,"M1-04",1,DEF)
	PrintDuel.resolve(places[key])
	s.finish_chain_resolution()
	check(p,"原战位被占时保留手牌",c(BOAT) in s.hand[p] and s.boards[p].defense_slots[1].card_data == c("M1-04"),s.hand[p].size())

func combat_print(p: int) -> void:
	var q := 1-p
	var s := state(p)
	var ship := unit(s,p,PRINT)
	assert(PrintDuel.Groups.attach(s,ship,c("GT-29")))
	var hit := CombatResolver.resolve_combat(s,ship,FACE,0,null,false)
	var no_bonus: bool = hit.success and s.player_hp[q] == 26 and s.deck[q].size() == 10 and s.pending_leave_triggers.is_empty()
	for id: String in ["G2-54",BOAT]:
		var comparison := state(p)
		var flagship := unit(comparison,p,id)
		assert(PrintDuel.Groups.attach(comparison,flagship,c("GT-29")))
		var report := CombatResolver.resolve_combat(comparison,flagship,FACE,0,null,false)
		no_bonus = no_bonus and report.success and not comparison.pending_leave_triggers.is_empty()
		no_bonus = no_bonus and find(PrintDuel.activation_options(comparison,flagship),SKILL).is_empty()
	check(p,"奋进号与两版突击奋进号的起动和战伤触发各归其印",no_bonus,s.player_hp[q])
