extends SceneTree

const ATK := Enums.ZoneType.ATTACK_ZONE
const EARTH := Enums.Element.EARTH
const WATER := Enums.Element.WATER
const NEUTRAL := Enums.Element.NEUTRAL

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
