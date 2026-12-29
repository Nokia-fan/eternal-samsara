extends SceneTree

const ATK := Enums.ZoneType.ATTACK_ZONE
const DEF := Enums.ZoneType.DEFENSE_ZONE
const BULL := "M10-42"
const FIRE := "SP-152"
const STONE_BREAK := "M9-45"
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	CardDatabase.initialize()
	for p in 2:
		field_return(p,ATK)
		field_return(p,DEF)
		stone_return(p,2)
		stone_return(p,1)
		negative_cases(p)
	print("BULL RETURN · 双席 · ",failures," 项失败")
	quit(1 if failures else 0)

func expect(value: bool,message: String) -> bool:
	if not value:
		failures += 1
		push_error(message)
	return value

func c(id: String) -> CardData:
	return CardDatabase.get_card(id)

func state(p: int,earth: int = 2) -> GameState:
	var s := GameState.new()
	s.print_mode = true
	s.current_phase = Enums.Phase.ACTION
	s.current_turn = 8+p
	s.active_player_id = p
	for q in 2:
		for _i in earth: s.add_stone(q,c("MS-EARTH"))
		for _i in 2: s.add_stone(q,c("MS-FIRE"))
		s.hand[q].append(c("M1-65"))
	return s

func unit(s: GameState,p: int,id: String,zone: Enums.ZoneType,i: int) -> UnitInstance:
	var u := UnitInstance.new(c(id),p,i,zone)
	expect(s.boards[p].place_unit(u,zone,i),"测试战位可以使用 · "+id)
	return u

func choose(options: Dictionary,phrase: String) -> Dictionary:
	for title: String in options:
		if phrase in title: return PrintDuel.resolve(options[title])
	expect(false,"缺少选项 · "+phrase)
	return {}

func fire(s: GameState,caster: UnitInstance) -> void:
	var options := PrintDuel.activation_options(s,caster)
	if not expect(not options.is_empty(),"SP-152 真实起动入口存在"): return
	var title: String = options.keys()[0]
	if not expect(s.queue_chain_effect(caster.owner_id,caster.card_data,"field",title,options[title],false,caster),"SP-152 起动可入链"): return
	var passed := not s.pass_response_priority(s.response_player) and s.pass_response_priority(s.response_player)
	if not expect(passed,"双席让过开始结算"): return
	var follow := PrintDuel.resolve(s.pop_chain_effect().effect)
	while not follow.is_empty():
		follow = PrintDuel.resolve(follow.values()[0])
	s.finish_chain_resolution()

func field_return(p: int,zone: Enums.ZoneType) -> void:
	var s := state(1-p)
	var bull := unit(s,p,BULL,zone,1)
	bull.current_ap = 6
	bull.current_dp -= 1
	var caster := unit(s,1-p,FIRE,ATK,0)
	var old_copy := c(BULL)
	s.graveyard[p].append(old_copy)
	fire(s,caster)
	if not expect(s.graveyard[p].size() == 2 and s.graveyard[p][1] != old_copy and s.graveyard[p][1].id == BULL,"L447 真实夜月火焰效果破坏后，记录刚送墓的实体"): return
	var departed := s.graveyard[p][1] as CardData
	if not expect(s.pending_leave_triggers.size() == 1,"L447 夜月火焰破坏后登记触发"): return
	var triggered := PrintDuel.leave_trigger_options(s)
	var discard := choose(triggered,"放回原区域")
	var placement := choose(discard,"舍弃手牌")
	var right_zone := "攻击区" if zone == ATK else "防守区"
	expect(placement.size() == 3 and placement.keys().all(func(label: String) -> bool: return right_zone in label),"L447 只提供原战区的可用格")
	choose(placement,right_zone+"3")
	var row := s.boards[p].attack_slots if zone == ATK else s.boards[p].defense_slots
	var returned: UnitInstance = row[2]
	expect(returned != null and returned.card_data == departed and returned != bull,"L447 实体回到原区域中的所选空位")
	expect(s.graveyard[p] == [old_copy,c("M1-65")] and s.hand[p].is_empty(),"L447 仅移动本次送墓的副本并实际舍弃手牌")

func _stone_destruction(s: GameState,p: int,index: int) -> Dictionary:
	s.move_stone_out(p,index,"grave")
	return {}

func stone_return(p: int,earth: int) -> void:
	var s := state(p,earth)
	var bull := c(BULL)
	s.add_stone(p,bull)
	var stone_index: int = s.stones[p].find(bull)
	var old_id := s.stone_id(p,stone_index)
	# M9-45 实卡触发允许破坏己方法力石。以该来源通过通用破坏入口验证区域事件。
	s.with_effect_scope("trigger",p,_stone_destruction.bind(s,p,stone_index),false,c(STONE_BREAK))
	var triggered := PrintDuel.leave_trigger_options(s)
	if earth == 1:
		expect(triggered.is_empty() and s.hand[p].size() == 1,"L447 被破坏的灵石不再计入二地门槛")
		return
	var discard := choose(triggered,"放回原区域")
	expect(choose(discard,"舍弃手牌").is_empty(),"L447 原位为法力区，舍弃后直接放回法力区")
	var returned: CardData = s.stones[p].back()
	expect(returned.id == BULL and s.stone_id(p,s.stones[p].size()-1) != old_id,"L447 回到法力区取得新编号")
	expect(s.graveyard[p] == [c("M1-65")] and s.hand[p].is_empty(),"L447 灵石回归后仅舍弃牌留墓")

func _field_departure(s: GameState,u: UnitInstance,source: UnitInstance,to_hand: bool = false) -> Dictionary:
	s.leave_field(u,s.hand[u.owner_id] if to_hand else s.graveyard[u.owner_id],source,false,not to_hand)
	return {}

func negative_cases(p: int) -> void:
	var s := state(1-p)
	var bull := unit(s,p,BULL,DEF,0)
	var attacker := unit(s,1-p,FIRE,ATK,0)
	var attacked := CombatResolver.resolve_combat(s,attacker,Enums.TargetType.DEFENSE_ZONE,0,null,false)
	expect(attacked.get("defender_destroyed",false) and s.pending_leave_triggers.is_empty(),"L447 夜月共鸣的普通战斗破坏不触发")
	s = state(1-p)
	bull = unit(s,p,BULL,DEF,0)
	attacker = unit(s,1-p,"M1-07",ATK,0)
	s.with_effect_scope("activation",1-p,_field_departure.bind(s,bull,attacker),false,attacker.card_data)
	expect(s.pending_leave_triggers.is_empty() and bull.card_data in s.graveyard[p],"L447 无夜月共鸣名称的效果破坏不触发")
	s = state(1-p)
	bull = unit(s,p,BULL,DEF,0)
	attacker = unit(s,1-p,FIRE,ATK,0)
	s.with_effect_scope("activation",1-p,_field_departure.bind(s,bull,attacker,true),false,attacker.card_data)
	expect(s.pending_leave_triggers.is_empty() and bull.card_data in s.hand[p],"L447 回手不触发")
	s = state(1-p)
	bull = unit(s,p,BULL,DEF,0)
	attacker = unit(s,1-p,FIRE,ATK,0)
	s.exile_on_leave[bull] = true
	s.with_effect_scope("activation",1-p,_field_departure.bind(s,bull,attacker),false,attacker.card_data)
	expect(s.pending_leave_triggers.is_empty() and bull.card_data in s.removed[p],"L447 破坏后改为移出不触发")
	s = state(1-p)
	bull = unit(s,p,BULL,DEF,0)
	attacker = unit(s,1-p,FIRE,ATK,0)
	s.with_effect_scope("activation",1-p,_field_departure.bind(s,bull,attacker),false,attacker.card_data)
	choose(PrintDuel.leave_trigger_options(s),"不发动")
	expect(s.hand[p].size() == 1 and s.graveyard[p].size() == 1,"L447 可以放弃，手牌及墓地状态不变")
