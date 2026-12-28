extends SceneTree

const ATK := Enums.ZoneType.ATTACK_ZONE
const DEF := Enums.ZoneType.DEFENSE_ZONE
const Shift := preload("res://core/PrintShift.gd")
const Magic := preload("res://core/FieldMagic.gd")
const Groups := preload("res://core/VehicleGroups.gd")
const ARM := "GG2015-01"
const ENCHANTMENT := "M4-84"
const RUNE := "S11-C03"

var failed := false

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	CardDatabase.initialize()
	for p in 2:
		_round_trip(p)
		_shift_ejects_rider(p)
		for departure: String in ["破坏","回手","蓝海豚救援"]:
			_leave(p,departure)
		_legacy_rider(p)
	if not failed: print("PASS 双座搭载 · 原实例、武装、双方结界、唯一占位、变幻与解放、一次性离场清理、旧牌表")
	quit(int(failed))

func _check(ok: bool, label: String) -> bool:
	if not ok:
		failed = true
		push_error(label)
	return ok

func _state(p: int) -> GameState:
	var s := GameState.new()
	s.print_mode = true
	s.active_player_id = p
	s.current_phase = Enums.Phase.ACTION
	s.current_turn = 3 + p
	for side in 2:
		for id: String in ["MS-WATER","MS-WATER","MS-EARTH","MS-LIGHT","MS-WIND","MS-DARK"]:
			s.add_stone(side,CardDatabase.get_card(id))
		for i in 5: s.deck[side].append(CardDatabase.get_card("M1-04"))
	return s

func _place(s: GameState, p: int, id: String, zone: Enums.ZoneType, slot: int) -> UnitInstance:
	var unit := UnitInstance.new(CardDatabase.get_card(id),p,slot,zone)
	_check(s.boards[p].place_unit(unit,zone,slot),"预置实卡 " + id)
	return unit

func _find(options: Dictionary, fragment: String) -> Callable:
	for label: String in options:
		if fragment in label: return options[label]
	return Callable()

func _settle(s: GameState) -> void:
	var p := s.response_player
	if not s.pass_response_priority(p):
		if not _check(s.pass_response_priority(1-p),"双方让过后结算连锁"): return
	while not s.effect_chain.items.is_empty():
		PrintDuel.resolve(s.pop_chain_effect().effect)
	s.finish_chain_resolution()

func _activate(s: GameState, unit: UnitInstance, label: String) -> bool:
	var action := _find(PrintDuel.activation_options(s,unit),label)
	if not _check(action.is_valid() and s.queue_chain_effect(unit.owner_id,unit.card_data,"field",label,action,false,unit),"声明 " + label):
		return false
	_settle(s)
	return true

func _enchant(s: GameState, p: int, rider: UnitInstance, card: CardData) -> bool:
	s.hand[p].append(card)
	var action := _find(PrintDuel.player_choices(s,p,card,rider),rider.card_data.card_name)
	if not _check(action.is_valid() and s.queue_chain_effect(p,card,"hand","结界",action,false),"结界 " + card.card_name):
		return false
	_settle(s)
	return _check(_has_enchant(s,p,rider,card),"结界确实落在所选战魂")

func _has_enchant(s: GameState, p: int, rider: UnitInstance, card: CardData) -> bool:
	for item: Dictionary in Magic.entries(s,p,false):
		if item.card != card: continue
		if item.zone == "enchant" and item.host == rider: return true
		if item.zone == "magic" and s.boards[p].shield_targets.get(item.index) == rider: return true
	return false

func _round_trip(p: int) -> void:
	var s := _state(p)
	var carrier := _place(s,p,"M1-29",ATK,0)
	var first := _place(s,p,"M1-32",DEF,0)
	var rider := _place(s,p,"G1-13",DEF,1)
	var arm := _place(s,p,ARM,DEF,2)
	if not _activate(s,carrier,"搭载战魂 · 铁血队长"): return
	for i in 2:
		TurnSteps.end_turn(s)
		TurnSteps.pass_start(s)
	if not _activate(s,arm,"灵魂武装结界 → 防区2"): return
	var enchantment := CardDatabase.get_card(ENCHANTMENT)
	if not _enchant(s,p,rider,enchantment): return
	rider.take_damage(1)
	rider.record_attack()
	var defense := rider.current_dp
	if not _activate(s,carrier,"搭载战魂 · 天才领航员"): return
	var board := s.boards[p]
	_check(Groups.passenger(carrier,0) == first and Groups.passenger(carrier,1) == rider,"搭载保留两个战魂实例")
	_check(not board.allows_unit(arm.card_data),"乘员身上的唯一武装仍占位")
	carrier.rider_bonuses[1] = 2
	var hidden := CardDatabase.get_card("M2-19")
	s.hand[p].append(hidden)
	var change := _find(Shift.choices(s,p,hidden),"变幻")
	if not _check(change.is_valid(),"载具可变幻"): return
	PrintDuel.resolve(change)
	var transformed := carrier.current_target()
	_check(Groups.passenger(transformed,0) == first and Groups.passenger(transformed,1) == rider,"变幻转移原乘员")
	_check(transformed.rider_bonuses.get(1) == 2 and _has_enchant(s,p,rider,enchantment),"变幻保留乘员修正和结界")
	var stale := _find(PrintDuel.activation_options(s,transformed),"乘员1 → 防区1")
	if not _check(stale.is_valid(),"能指定第一名乘员及空余防守位"): return
	if not _activate(s,transformed,"解放乘员 · 铁血队长"): return
	PrintDuel.resolve(stale)
	_check(board.defense_slots[0] == null and transformed.mounted_spirits.size() == 1,"已失效的解放选择不能改选挪到同一序号的另一名乘员")
	_check(first in board.face_up_units() and Groups.passenger(transformed,0) == rider and transformed.rider_bonuses.get(0) == 2,"先解放第一名后正确重排")
	if not _activate(s,transformed,"解放乘员 · 天才领航员"): return
	_check(rider in board.face_up_units() and rider.attached_arms.size() == 1 and _has_enchant(s,p,rider,enchantment),"解放恢复同一乘员及两种附属")
	_check(rider.has_attacked_this_turn and rider.attacks_performed_this_turn == 1 and rider.current_dp == defense + 2,"解放保留伤害与攻击次数，额外修正只应用一次")

func _shift_ejects_rider(p: int) -> void:
	var s := _state(p)
	var carrier := _place(s,p,"M1-29",ATK,0)
	var first := _place(s,p,"G1-13",DEF,0)
	var second := _place(s,p,"G1-13",DEF,1)
	var arm := _place(s,p,ARM,DEF,2)
	if not _activate(s,carrier,"· 防1 ("): return
	for i in 2:
		TurnSteps.end_turn(s)
		TurnSteps.pass_start(s)
	if not _activate(s,arm,"灵魂武装结界 → 防区2"): return
	var enchantment := CardDatabase.get_card(ENCHANTMENT)
	if not _enchant(s,p,second,enchantment): return
	if not _activate(s,carrier,"搭载战魂"): return
	var menu := PrintDuel.activation_options(s,carrier)
	_check(_find(menu,"乘员1 → 攻区2").is_valid() and _find(menu,"乘员2 → 攻区2").is_valid(),"同名乘员分别对应两个解放选项")
	# 以铁鳍的副本制造容量缩小的边界，不修改任何实卡定义。
	var limited := CardDatabase.get_card("M2-19").duplicate() as CardData
	limited.boarding_capacity = 1
	s.hand[p].append(limited)
	var change := _find(Shift.choices(s,p,limited),"变幻")
	if not _check(change.is_valid(),"可用缩小容量的变幻夹具"): return
	PrintDuel.resolve(change)
	var transformed := carrier.current_target()
	_check(transformed.mounted_spirits.size() == 1 and Groups.passenger(transformed,0) == first,"缩小容量只保留第一名同号乘员")
	for card: CardData in [second.card_data,arm.card_data,enchantment]:
		_check(s.graveyard[p].count(card) == 1,"失去搭载条件的第二名乘员及结界各送墓一次")
	_check(second.attached_arms.is_empty() and not _has_enchant(s,p,second,enchantment),"失去搭载条件后的武装和结界索引被清理")

func _leave(p: int, departure: String) -> void:
	var s := _state(p)
	var carrier := _place(s,p,"M1-29" if departure == "破坏" else "M1-28",ATK,0)
	var rider := _place(s,p,"G1-13",DEF,0)
	var arm := _place(s,p,ARM,DEF,1)
	if not _activate(s,arm,"灵魂武装结界 → 防区1"): return
	var enchantment := CardDatabase.get_card(ENCHANTMENT)
	if not _enchant(s,p,rider,enchantment): return
	var opponent := 1-p
	var rune := CardDatabase.get_card(RUNE)
	if not _check(s.begin_priority_window(opponent),"对方有瞬间结界优先权"): return
	if not _enchant(s,opponent,rider,rune): return
	if not _activate(s,carrier,"搭载战魂"): return
	_check(_has_enchant(s,opponent,rider,rune),"搭载后仍可查询对方的符文")
	var before_draw := s.deck[p].size()
	var host_destination := s.hand[p] if departure == "回手" else s.graveyard[p]
	_check(s.leave_field(carrier,host_destination,null,false,departure != "回手"),"载具离开原战位 · " + departure)
	_check(not s.leave_field(carrier,host_destination),"同一载具不会重复离场")
	if departure == "蓝海豚救援":
		var rescue := _find(PrintDuel.leave_trigger_options(s),"蓝海豚")
		if not _check(rescue.is_valid(),"蓝海豚破坏后询问回收乘员"): return
		PrintDuel.resolve(rescue)
		_check(before_draw - s.deck[p].size() == 1,"蓝海豚救援后只抽一张")
	else:
		_check(s.pending_leave_triggers.is_empty() and s.deck[p].size() == before_draw,"普通离场不会触发蓝海豚救援")
	var piles := s.graveyard if departure == "破坏" else s.hand
	for card: CardData in [rider.card_data,arm.card_data,enchantment]:
		_check(piles[p].count(card) == 1,"乘员和己方结界各自落区一次 · " + card.card_name)
	_check(piles[opponent].count(rune) == 1,"对方的符文按拥有者落区一次")
	_check(rider.attached_arms.is_empty() and rider.attached_enchantments.is_empty() and s.boards[p].shield_targets.is_empty(),"离场清除两类结界索引")
	_check(carrier.mounted_spirits.is_empty() and carrier.mounted_units.is_empty(),"载具不保留已离场乘员")

func _legacy_rider(p: int) -> void:
	var s := _state(p)
	var carrier := _place(s,p,"M1-29",ATK,0)
	var rider := CardDatabase.get_card("G1-13")
	carrier.mounted_spirits = [rider]
	carrier.rider_bonuses[0] = 2
	if not _activate(s,carrier,"解放乘员"): return
	var restored: UnitInstance = s.boards[p].attack_slots[1]
	_check(restored and restored.card_data == rider and restored.max_dp == rider.defense_power + 2,"只写入 CardData 的旧入口仍可正常解放")
