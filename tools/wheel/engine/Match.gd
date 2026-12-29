extends RefCounted
## 同一时刻仅一侧有操作权。客户端只能从本步已经生成的命令中选择下标。
const View := preload("res://tools/wheel/engine/Projection.gd")
const Responses := preload("res://core/PrintResponse.gd")
const Timing := preload("res://core/BattleTiming.gd")
const ATK := Enums.ZoneType.ATTACK_ZONE
const DEF := Enums.ZoneType.DEFENSE_ZONE
const PLAYER := Enums.TargetType.PLAYER

var s: GameState:
	set(value):
		if s: s.card_revealed.disconnect(_record_reveal)
		s = value
		if s: s.card_revealed.connect(_record_reveal)
var step := 0
var actor := -1
var prompt := ""
var actions: Array[Dictionary] = []
var _commands: Array[Callable] = []
var _history: Array[Dictionary] = []
var _in_link := false
var _failed := ""
var _last_turn := 0

func _init() -> void:
	s = GameState.new()

static func validate(deck: Dictionary) -> String:
	if deck.main.is_empty() or not CardData.is_print_id(str(deck.main[0])):
		return "联机请使用实卡组。"
	var verdict := DeckManager.validate_deck(deck.main, deck.extra, deck.get("side", []))
	if not verdict.is_legal:
		return str(verdict.errors[0])
	return ""

func start(decks: Array, rules: Dictionary) -> void:
	s.manual_damage_queue = true
	var config := DuelRules.new(DuelRules.MODERN if rules.extra else DuelRules.CLASSIC)
	config.opening_count = int(rules.opening)
	config.first_draw = rules.draw
	config.hand_limit = int(rules.limit)
	s.rules = config
	# 两位玩家各带自己的主卡组与额外卡组，不经过单机预设对手选择。
	s.print_mode = true
	for p in 2:
		for code: String in decks[p].extra:
			s.extra_deck[p].append(CardDatabase.get_card(code))
		PrintDuel.activate_destiny_sea(s,p)
		for code: String in decks[p].main:
			s.deck[p].append(CardDatabase.get_card(code))
		s.deck[p].shuffle()
	s.deal_opening_hands()
	advance()

func dispose() -> void:
	_commands.clear()
	if s:
		s.is_game_over = true
		s.finish_chain_resolution()
		s.pending_leave_triggers.clear()
		s.pending_turn_start.clear()
		s.pending_combat.clear()
		s = null

func view(player: int) -> Dictionary:
	var result := {
		"actor": actor, "step": step, "turn": s.current_turn, "active": s.active_player_id,
		"over": s.is_game_over, "winner": s.winner_id, "reason": s.game_over_reason,
		"prompt": prompt, "sides": [View.side(s, 0, player), View.side(s, 1, player)],
		"history": _history.duplicate(), "chain": View.chain(s),
		"actions": actions.duplicate() if actor == player and player >= 0 else []
	}
	return result

func play(player: int, version: int, index: int) -> String:
	if player not in [0,1] or player != actor or version != step or s.is_game_over:
		return "已不是你的操作时机。"
	if index < 0 or index >= _commands.size(): return "无效指令。"
	var command := _commands[index]
	var previous_commands := _commands
	var previous_actions := actions
	_commands = []
	actions = []
	_failed = ""
	command.call()
	if not _failed.is_empty():
		# 拒绝入链时保留原选择列表和步序，重试时下标仍和客户端一致。
		_commands = previous_commands
		actions = previous_actions
		return _failed
	step += 1
	advance()
	return ""

func _record(player: int, text: String) -> void:
	_history.append({"seat": player, "text": text, "turn": s.current_turn})
	if _history.size() > 24: _history.pop_front()

func _record_reveal(player: int, card: CardData) -> void:
	_record(player, "展示 %s（%s）" % [card.card_name,card.id])

func _offer(kind: String, text: String, action: Callable, c: CardData = null,
		zone: String = "", slot: int = -1) -> void:
	if not action.is_valid(): return
	var entry := {"kind": kind, "text": text}
	if c:
		entry.id = c.id
		entry.name = c.card_name
		entry.zone = zone
		entry.slot = slot
	actions.append(entry)
	_commands.append(action)

func _choices(player: int, title: String, options: Dictionary) -> void:
	if options.is_empty(): return
	prompt = title
	# 只交接当前选择。后续步骤和连锁控制权仍沿用原控制者。
	actor = s.choice_player(options, player)
	for label: String in options:
		_offer("choose", label, _resolve.bind(player, options[label]))

func _resolve(player: int, effect: Callable) -> void:
	var follow := PrintDuel.resolve(effect)
	if not follow.is_empty(): _choices(player, "选择后续效果", follow)

## 自动推进只执行已选动作、确定的结算和无可用响应的让过，不替玩家出牌。
func advance() -> void:
	for iteration in 256:
		if s.is_game_over:
			actions.clear()
			_commands.clear()
			actor = -1
			prompt = "对局结束"
			return
		if not _commands.is_empty(): return
		if not s.pending_leave_triggers.is_empty():
			var event := s.pending_leave_triggers[0]
			var choices := PrintDuel.leave_trigger_options(s)
			if choices.is_empty():
				if not s.pending_leave_triggers.is_empty() and is_same(s.pending_leave_triggers[0], event):
					s.pending_leave_triggers.pop_front()
			else:
				_choices(event.owner_id, "选择触发效果", choices)
			continue
		if not s.pending_damage_prevention_triggers.is_empty() or not s.pending_unit_damage_triggers.is_empty():
			var queue := s.pending_damage_prevention_triggers if not s.pending_damage_prevention_triggers.is_empty() else s.pending_unit_damage_triggers
			var owner := int(queue[0].owner_id)
			_choices(owner, "选择伤害效果", DamageResolver.choices(s, owner, true))
			continue
		if s.effect_chain.is_resolving:
			_resolve_link()
			continue
		if s.current_phase == Enums.Phase.OPENING:
			actor = s.opening_player_id
			prompt = "确认起手"
			_offer("keep", "保留手牌", _opening.bind(actor, false))
			_offer("redraw", "整手重抽", _opening.bind(actor, true))
			return
		if s.current_turn != _last_turn:
			_last_turn = s.current_turn
			_record(s.active_player_id, "开始回合")
		if not s.pending_turn_start.is_empty():
			s.refresh_start_effects()
			if not s.pending_turn_start.is_empty():
				var player := s.turn_start_order_player()
				var order := player >= 0
				if not order: player = s.pending_turn_start[0].owner_id
				_choices(player, "选择结算顺序" if order else "回合开始效果", s.turn_start_options())
			continue
		if s.effect_chain.is_open:
			_responses()
			continue
		if not s.pending_combat.is_empty():
			_combat_report(CombatResolver.resume_combat(s))
			continue
		actor = s.active_player_id
		match s.current_phase:
			Enums.Phase.END_EFFECTS:
				s.complete_end_effects()
			Enums.Phase.HAND_ADJUST:
				prompt = "调整手牌至 %d 张" % s.hand_limit
				for i in s.hand[actor].size():
					var c: CardData = s.hand[actor][i]
					_offer("adjust", "送入墓地", s.adjust_hand.bind(actor, i), c, "hand", i)
			Enums.Phase.ACTION:
				prompt = "行动阶段"
				_main_actions()
			_:
				break

func _opening(player: int, redraw: bool) -> void:
	if s.choose_opening_hand(player, redraw):
		_record(player, "整手重抽" if redraw else "保留手牌")

func _resolve_link() -> void:
	if _in_link:
		_in_link = false
		var options := PrintDuel.complete_link_options(s)
		if not options.is_empty():
			options["不发动"] = _skip
			_choices(s.effect_chain.current_controller, "使用成功效果", options)
	elif not s.effect_chain.items.is_empty():
		var item := s.pop_chain_effect()
		_in_link = true
		_resolve(item.controller, item.effect)
	else:
		s.finish_chain_resolution()

func _responses() -> void:
	actor = s.response_player
	prompt = "响应连锁"
	match s.current_phase:
		Enums.Phase.TURN_START: prompt = "抽牌前响应"
		Enums.Phase.END: prompt = "回合结束响应"
		Enums.Phase.COMBAT_SUB: prompt = "交战响应"
	var timing_title := Timing.title(s) if s.pending_combat.get("stage", "") in ["before", "first", "second"] else ""
	if not timing_title.is_empty():
		prompt = timing_title
	if s.effect_chain.items.size() < EffectChain.MAX_ITEMS:
		for defender: UnitInstance in Timing.guards(s, actor):
			_offer("defend", _position(defender.current_zone, defender.slot_index) + " 拦截",
				_defend.bind(actor, defender), defender.card_data, _zone(defender.current_zone), defender.slot_index)
		_card_actions(false)
	if _commands.is_empty() and timing_title.is_empty():
		s.pass_response_priority(actor)
	else:
		_offer("pass", "让出优先权" if not timing_title.is_empty() else "让过", s.pass_response_priority.bind(actor))

func _main_actions() -> void:
	var p := actor
	if s.can_place_mana(p):
		for i in s.hand[p].size():
			var c: CardData = s.hand[p][i]
			_offer("charge", "手牌充能", _queue.bind(p, c, "hand_stone", "手牌充能", s.mana_placement(p,c), null), c, "hand", i)
		var seen := {}
		for c: CardData in s.get_extra_mana_stones(p):
			if seen.has(c) or not s.can_use_extra_stone(p,c): continue
			seen[c] = true
			_offer("charge", "额外下石", _queue.bind(p, c, "extra_stone", "额外下石", s.mana_placement(p,c,true), null), c, "extra", s.extra_deck[p].find(c))
	_card_actions(true)
	for u: UnitInstance in s.boards[p].face_up_units(true):
		_unit_actions(u)
	_offer("end", "结束回合", s.next_turn)

func _card_actions(ordinary: bool) -> void:
	var usable := Responses.options(s, actor, ordinary)
	for c: CardData in usable:
		_options(c, "hand", usable[c], false, null, s.hand[actor].find(c), "play")
	for entry: Dictionary in Responses.activated_effect_options(s, actor, ordinary):
		var unit: UnitInstance = entry.get("source_unit")
		var slot := int(entry.get("slot", -1))
		var zone := str(entry.source)
		if unit:
			slot = unit.slot_index
			zone = _zone(unit.current_zone)
		_options(entry.card, zone, entry.options, entry.get("immediate",false), unit, slot, "skill")

func _options(c: CardData, zone: String, options: Dictionary, immediate: bool, unit: UnitInstance, slot: int, kind: String) -> void:
	for label: String in options:
		var effect: Callable = options[label]
		var command := _declare.bind(actor,c,zone,label,effect,immediate,unit,slot,kind)
		# 阵型的入链来源供裁判判定，浏览器仍在额外卡组中展示使用入口。
		_offer(kind,label,command,c,"extra" if zone in ["extra_formation","extra_spell"] else zone,slot)

func _declare(p: int, c: CardData, zone: String, label: String, effect: Callable,
		immediate: bool, u: UnitInstance, slot: int, kind: String) -> void:
	var more := EffectChain.additional_choices(effect)
	if not more.is_empty():
		prompt = "选择目标"
		_options(c,zone,more,immediate,u,slot,kind)
		_offer("cancel","取消选择",_skip)
	elif immediate or EffectChain.is_immediate_rule(effect):
		s.rule_action_resolved(p)
		_record(p, "发动规则效果")
		_resolve(p, effect)
	else:
		_queue(p, c, "field" if u else zone, label, effect, u, slot if zone == "magic" else -1)

func _queue(p: int, c: CardData, zone: String, label: String, effect: Callable, u: UnitInstance, slot: int = -1) -> void:
	if not s.queue_chain_effect(p,c,zone,label,effect,s.response_player >= 0,u,slot):
		_failed = "当前无法使用该效果，请重新选择。"
		return
	var title := "放置法力石" if zone in ["hand_stone","extra_stone"] else "使用 " + EffectChain.public_name(c,label)
	_record(p, title)

static func _skip() -> void:
	pass

static func _zone(zone: Enums.ZoneType) -> String:
	return "attack" if zone == ATK else "defense"

static func _position(zone: Enums.ZoneType, i: int) -> String:
	return ("攻击区 " if zone == ATK else "防守区 ") + str(i+1)

func _unit_actions(u: UnitInstance) -> void:
	var p := u.owner_id
	var origin := _zone(u.current_zone)
	var dest := DEF if u.current_zone == ATK else ATK
	for i in 3:
		if s.voluntary_move_error(p,u,dest,i).is_empty():
			_offer("move", "移动至" + _position(dest,i), _move.bind(u,dest,i), u.card_data, origin, u.slot_index)
	for kind: Enums.TargetType in [PLAYER, Enums.TargetType.DEFENSE_ZONE, Enums.TargetType.ATTACK_ZONE]:
		for i in (1 if kind == PLAYER else 3):
			if ActionValidator.can_declare_attack(s,u,kind,i) != Enums.ActionResult.SUCCESS: continue
			var label := _target(kind,i)
			_offer("attack", "攻击" + label, _attack.bind(u,kind,i), u.card_data, origin, u.slot_index)

func _move(u: UnitInstance, dest: Enums.ZoneType, i: int) -> void:
	if s.move_voluntarily(u.owner_id,u,dest,i):
		_record(u.owner_id, u.card_data.card_name + " 移动至" + _position(dest,i))

func _target(kind: Enums.TargetType, i: int) -> String:
	if kind == PLAYER: return "对方玩家"
	var b := s.boards[1 - s.active_player_id]
	var guard := kind == Enums.TargetType.DEFENSE_ZONE
	var u: UnitInstance = (b.defense_slots if guard else b.attack_slots)[i]
	return _position(DEF if guard else ATK, i) + " · " + ("盖放卡牌" if not u or u.face_down else u.card_data.card_name)

func _attack(u: UnitInstance, kind: Enums.TargetType, slot: int) -> void:
	_record(u.owner_id, u.card_data.card_name + " 选择攻击" + _target(kind, slot))
	_combat_report(Timing.begin(s, u, kind, slot))

func _defend(player: int, defender: UnitInstance) -> void:
	if not Timing.defend(s, player, defender):
		_failed = "当前无法使用防守，请重新选择。"
		return
	_record(player, defender.card_data.card_name + " 发动防守")

func _combat_report(report: Dictionary) -> void:
	if report.has("declaration"):
		_record(s.active_player_id, "攻击宣言")
		_choices(s.active_player_id, "攻击宣言效果", report.declaration)
	elif report.has("retarget"):
		actor = s.active_player_id
		prompt = "重新选择攻击目标"
		for label: String in report.retarget:
			_offer("choose", label, _retarget.bind(report.retarget[label]))
	elif report.get("awaiting_response", false):
		return
	elif report.get("battle_cancelled",false) or not report.get("success",false):
		_record(s.active_player_id,"本次战斗中止")

func _retarget(effect: Callable) -> void:
	_combat_report(effect.call())
