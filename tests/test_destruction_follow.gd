extends SceneTree

const ATK := Enums.ZoneType.ATTACK_ZONE
const EARTH := Enums.Element.EARTH
const WATER := Enums.Element.WATER
const NEUTRAL := Enums.Element.NEUTRAL
const Groups := preload("res://core/VehicleGroups.gd")
const Enchantments := preload("res://core/M23Enchants.gd")

var failures := 0

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	CardDatabase.initialize()
	for player in 2:
		_yuefei(player, false)
		_yuefei(player, true)
		_flower(player)
		_unique_rescue(player)
		_first_strike(player, false)
		_first_strike(player, true)
		_citadel_first_strike(player, false)
		_citadel_first_strike(player, true)
		_dragonbone(player, false)
		_dragonbone(player, true)
		_fortress_release(player, false)
		_fortress_release(player, true)
		for release in 3:
			_fortress_passenger(player, release)
	if failures == 0: print("PASS destruction protection, follow-up effects and first strike for both players")
	quit(int(failures != 0))

func _check(condition: bool, message: String) -> bool:
	if not condition:
		printerr(message)
		failures += 1
	return condition

func _state(player: int) -> GameState:
	var state := GameState.new()
	state.print_mode = true
	state.current_turn = 8
	state.active_player_id = player
	state.current_phase = Enums.Phase.ACTION
	return state

func _unit(state: GameState, id: String, player: int, slot: int = 0) -> UnitInstance:
	var unit := UnitInstance.new(CardDatabase.get_card(id),player,slot,ATK)
	state.boards[player].place_unit(unit,ATK,slot)
	return unit

func _pick(state: GameState, prefix: String) -> void:
	var choices := PrintDuel.leave_trigger_options(state)
	for label: String in choices:
		if label.begins_with(prefix):
			PrintDuel.resolve(choices[label])
			return
	_check(false,"缺少结算选项：%s" % prefix)

func _yuefei(player: int, protect: bool) -> void:
	var state := _state(player)
	state.mana_zone[player] = [WATER,WATER,NEUTRAL]
	var hero := _unit(state,"M8-19",player)
	var protector := _unit(state,"P3-S17",player,1)
	var recipient := _unit(state,"M10-17",1-player)
	var choices := PrintDuel.activation_options(state,hero)
	var queued := false
	for label: String in choices:
		if "我方玩家" in label:
			queued = state.queue_chain_effect(player,hero.card_data,"field",label,choices[label],false,hero)
			break
	if not _check(queued,"岳飞的起动应进入连锁"): return
	state.pass_response_priority(state.response_player)
	state.pass_response_priority(state.response_player)
	PrintDuel.resolve(state.pop_chain_effect().effect)
	_pick(state,"移出白马义从" if protect else "不发动")
	state.finish_chain_resolution()
	state.apply_damage_to_player(player,2)
	_check((hero.card_data in state.graveyard[player]) != protect,"岳飞的破坏应按保护选择结算")
	_check((protector.card_data in state.removed[player]) == protect,"仅在保护时应移出白马义从")
	_check(state.player_hp[player] == (28 if protect else 30) and recipient.current_dp == recipient.max_dp-(0 if protect else 2),"岳飞确实破坏后才转移后续伤害")

func _flower(player: int) -> void:
	var state := _state(player)
	state.mana_zone[player] = [EARTH]
	var ambush := _unit(state,"P3-S29",player)
	ambush.face_down = true
	ambush.entered_turn = state.current_turn - 1
	var target := _unit(state,"M13-07",1-player)
	DamageResolver.deal(state,target,7)
	var flip := PrintDuel.Ambush.actions(state,ambush)
	if not _check(flip.has("翻开埋伏"),"花鬘应能主动翻开"): return
	PrintDuel.resolve(flip["翻开埋伏"])
	_pick(state,"敌方攻1")
	_check(target.card_data in state.graveyard[1-player] and state.pending_leave_triggers.is_empty(),"花鬘翻开造成的破坏不能被无效")

func _unique_rescue(player: int) -> void:
	var state := _state(player)
	state.mana_zone[1-player] = [EARTH,EARTH,NEUTRAL,NEUTRAL]
	var attacker := _unit(state,"M13-07",player)
	var target := _unit(state,"M12-25",1-player)
	state.hand[1-player].append(target.card_data)
	var report := CombatResolver.resolve_combat(state,attacker,Enums.TargetType.ATTACK_ZONE,0,null,false)
	_check(report.success and target.card_data in state.graveyard[1-player] and state.hand[1-player].size() == 1 and state.pending_leave_triggers.is_empty(),"原哑忍天使仍在场时不能用手牌中的同名唯一救援")

func _first_strike(player: int, protect: bool) -> void:
	var state := _state(player)
	state.mana_zone[1-player] = [EARTH,EARTH,NEUTRAL]
	var attacker := _unit(state,"M13-40",player)
	var target := _unit(state,"M14-40",1-player)
	DamageResolver.deal(state,target,5)
	var report := CombatResolver.resolve_combat(state,attacker,Enums.TargetType.ATTACK_ZONE,0,null,false)
	if not _check(report.success,"索尔的先攻战斗应能开始"): return
	_pick(state,"无效此次破坏" if protect else "不发动")
	var attacker_destroyed := attacker.card_data in state.graveyard[player]
	var defender_destroyed := target.card_data in state.graveyard[1-player]
	_check(attacker_destroyed == protect and defender_destroyed != protect and report.counter_damage_to_attacker == (9 if protect else 0),"黑龙成功否定先攻破坏后才反击")

func _citadel_first_strike(player: int, protect: bool) -> void:
	var state := _state(player)
	state.mana_zone[1-player] = [EARTH,EARTH,NEUTRAL]
	var attacker := _unit(state,"G2-34",player)
	var caster := _unit(state,"M1-77",player,1)
	var target := _unit(state,"M14-40",1-player)
	var rider := CardDatabase.get_card("G2-28")
	if not _check(Groups.attach(state,attacker,rider),"毒浪应能搭载黑旗舰长"): return
	var choices := PrintDuel.activation_options(state,caster)
	var queued := false
	for label: String in choices:
		if rider.card_name in label:
			queued = state.queue_chain_effect(player,caster.card_data,"field",label,choices[label],false,caster)
			break
	if not _check(queued,"苍雷应能让毒浪乘员取得先攻"): return
	state.pass_response_priority(state.response_player)
	state.pass_response_priority(state.response_player)
	PrintDuel.resolve(state.pop_chain_effect().effect)
	state.finish_chain_resolution()
	var report := CombatResolver.resolve_combat(state,attacker,Enums.TargetType.ATTACK_ZONE,0,null,false)
	if not _check(report.success and report.counter_damage_to_attacker == 0,"毒浪先攻造成致死伤害时应暂缓反击"): return
	_pick(state,"不发动 · 毒浪")
	_pick(state,"无效此次破坏" if protect else "不发动")
	var attacker_destroyed := attacker.card_data in state.graveyard[player]
	var defender_destroyed := target.card_data in state.graveyard[1-player]
	_check(attacker_destroyed == protect and defender_destroyed != protect and report.counter_damage_to_attacker == (9 if protect else 0),"放弃毒浪移出后，成功无效先攻破坏的黑龙才反击")

func _dragonbone(player: int, protect: bool) -> void:
	var state := _state(player)
	var attacker := _unit(state,"M2-01",player)
	var magic := CardDatabase.get_card("M3-85")
	_unit(state,"SP-96",1-player)
	state.boards[1-player].place_magic(magic,0)
	Enchantments.attach(state,player,CardDatabase.get_card("M2-76"),attacker)
	var report := CombatResolver.resolve_combat(state,attacker,Enums.TargetType.PLAYER,0,null,false)
	if not _check(report.success,"结界龙骨枪的直击应能结算"): return
	var initial_hp: int = state.player_hp[1-player]
	_pick(state,"龙骨枪 · 破坏魔法 · 对方魔法区1")
	_check(state.player_hp[1-player] == initial_hp,"保护确认前龙骨枪的追加伤害尚未结算")
	_pick(state,"夜月共鸣" if protect else "不发动")
	_check((magic in state.graveyard[1-player]) != protect and state.player_hp[1-player] == initial_hp-(0 if protect else 3),"龙骨枪实际破坏对方魔法后才造成额外三点伤害")

func _fortress_release(player: int, protect: bool) -> void:
	var state := _state(player)
	var attacker := _unit(state,"M13-07",player)
	var fortress := _unit(state,"SP-144",1-player)
	var rider := CardDatabase.get_card("M4-40")
	if not _check(Groups.attach(state,fortress,rider),"要塞应能搭载遗迹兽"): return
	var instance := Groups.passenger(fortress,0)
	var report := CombatResolver.resolve_combat(state,attacker,Enums.TargetType.ATTACK_ZONE,0,null,false)
	if not _check(report.success,"攻击要塞应能结算"): return
	_pick(state,"解放1" if protect else "不发动")
	_check(fortress.mounted_spirits.is_empty(),"解放或要塞破坏后均不再保有乘员")
	if protect:
		_check(fortress.current_dp == fortress.max_dp and state.boards[1-player].attack_slots.has(instance),"要塞恢复满防并解放原乘员实例")
	else:
		_check(fortress.card_data in state.graveyard[1-player] and rider in state.graveyard[1-player],"放弃保护后，要塞与乘员均送墓")

func _fortress_passenger(player: int, release: int) -> void:
	var state := _state(player)
	var source := _unit(state,"M1-79",player)
	var fortress := _unit(state,"SP-144",1-player)
	var victim_card := CardDatabase.get_card("M4-40")
	var other_card := CardDatabase.get_card("M4-43")
	if not _check(Groups.attach(state,fortress,victim_card) and Groups.attach(state,fortress,other_card),"要塞应能搭载两张遗迹兽"): return
	var victim := Groups.passenger(fortress,0)
	var other := Groups.passenger(fortress,1)
	DamageResolver.deal(state,victim,2)
	var choices := PrintDuel.activation_options(state,source)
	var queued := false
	for label: String in choices:
		if victim_card.card_name in label:
			queued = state.queue_chain_effect(player,source.card_data,"field",label,choices[label],false,source)
			break
	if not _check(queued,"业火应能指定要塞的乘员"): return
	state.pass_response_priority(state.response_player)
	state.pass_response_priority(state.response_player)
	PrintDuel.resolve(state.pop_chain_effect().effect)
	_pick(state,"解放%d" % release if release else "不发动")
	state.finish_chain_resolution()
	_check(state.boards[1-player].attack_slots[0] == fortress and fortress.mounted_spirits.size() == 1,"乘员单独被破坏时要塞继续保留其余组群")
	match release:
		0:
			_check(victim_card in state.graveyard[1-player] and Groups.passenger(fortress,0) == other,"不发动时只破坏命中的乘员")
		1:
			_check(state.boards[1-player].attack_slots.has(victim) and victim.current_dp == victim.max_dp and Groups.passenger(fortress,0) == other,"可解放被命中的乘员自身并清除伤害")
		2:
			_check(state.boards[1-player].attack_slots.has(other) and victim.current_dp == victim.max_dp and Groups.passenger(fortress,0) == victim,"可解放另一乘员保护留在要塞上的被命中乘员")
