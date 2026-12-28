extends RefCounted
## 单局关卡状态。普通战场、战斗响应和伤害仍由 GameState / CombatResolver 处理。
const Campaign := preload("res://core/StarCampaign.gd")
const Stage := preload("res://core/StarStage.gd")
const PLAYER := Enums.TargetType.PLAYER
const DEF := Enums.TargetType.DEFENSE_ZONE
const ATK := Enums.TargetType.ATTACK_ZONE
const FORMS := {
	"student":["星轮", "M8-02", 2, 4],
	"tiankui":["天魁", "M8-04", 5, 5],
	"baize":["白泽", "M8-05", 8, 3],
	"kunpeng":["鲲鹏", "M8-06", 5, 8]
}

var stage: Stage
var state: GameState
var setup: Dictionary
var round_no := 0
var charged := false
var last_sortie := -1
var rest_round := -1
var form := ""
var aid: CardData
var aid_spent := false
var intercepted := 0
var covered_round := -1
var engaged_round := -1
var last_alarm := ""
var _checkpoint := -1

func start(s: GameState, request: Dictionary) -> bool:
	if state or not s or not request.has("stage") or not request.has("name"): return false
	stage = Campaign.find_stage(request.stage)
	if not stage or not Campaign.legal(request) or not Campaign.legal(Campaign.opponent(stage)): return false
	setup = request.duplicate(true)
	state = s
	state.action_began.connect(_on_action)
	state.mana_committed.connect(_on_charge)
	state.end_effects_completed.connect(_on_end)
	state.life_reduced.connect(_on_damage)
	if stage.key == "pages": form = "tiankui"
	# 先验证整套 50 张，再从副本里取走关卡预置牌。它们不在手牌或牌库中重复出现。
	var rival := Campaign.opponent(stage).duplicate(true)
	if not _formation(rival.main,stage.guards,Enums.ZoneType.DEFENSE_ZONE): return false
	if not _formation(rival.main,stage.attackers,Enums.ZoneType.ATTACK_ZONE): return false
	PrintDuel.start(state, setup.main, rival)
	for id: String in setup.extra:
		state.extra_deck[0].append(CardDatabase.get_card(id))
	PrintDuel.activate_destiny_sea(state, 0)
	return true

func _formation(ids: Array, units: Array[String], zone: Enums.ZoneType) -> bool:
	var board := state.boards[1]
	for i in units.size():
		var id := units[i]
		var card := CardDatabase.get_card(id)
		if id not in ids or not board.allows_unit(card): return false
		var slot := 1 if units.size() == 1 else i
		if not board.place_unit(UnitInstance.new(card,1),zone,slot): return false
		ids.erase(id)
	return true

func _on_action(s: GameState) -> void:
	if s != state or s.active_player_id != 0: return
	round_no += 1
	if stage.key == "descent" and round_no == 2:
		form = "tiankui"
		_offer()

func _on_charge(s: GameState) -> void:
	if s != state or s.active_player_id != 0: return
	charged = true
	if stage.key == "coffee" or (stage.key == "pages" and last_sortie > 0): _offer()

func _on_damage(s: GameState, side: int) -> void:
	if s != state or s.is_game_over: return
	if stage.key == "coffee" and s.player_hp[side] <= 24:
		s.trigger_loss(side, "切磋结束 · %s先降到 24 生命或以下" % ("我方" if side == 0 else "对方"))
	elif stage.key == "pages":
		_check_morph()

func _check_morph() -> void:
	if not state.is_game_over and aid_spent and state.player_hp[1] <= 18:
		state.trigger_loss(1,"完成%s拟态，对方生命已降至 18 或以下" % companion_name())

func _on_end(s: GameState) -> void:
	if s != state or s.active_player_id != 0 or _checkpoint == round_no: return
	_checkpoint = round_no
	if stage.key == "pages" and round_no >= 6:
		s.trigger_loss(0,"演练时间到 · 未能同时完成拟态和突破目标")
	if stage.key != "descent" or round_no < 2: return
	var blocked := alarm_secured()
	if blocked: intercepted += 1
	last_alarm = "第 %d 次警报 · %s" % [round_no-1, "已拦截" if blocked else "失守"]
	if intercepted >= 2:
		s.trigger_loss(1, "已挡住两次警报，星轮安全")
	elif round_no >= 4:
		s.trigger_loss(0, "三次警报结束 · 仅拦截 %d 次" % intercepted)

func alarm_secured() -> bool:
	return covered_round == round_no or engaged_round == round_no or state.boards[0].has_guard_units()

func can_intercept(unit: UnitInstance) -> bool:
	return (stage.key == "descent" and state.has_placed_mana_this_turn and unit != null
		and not unit.face_down and unit.card_data.id == "M10-41")

func _offer() -> void:
	if aid or aid_spent or state.is_game_over: return
	aid = CardData.new("STORY-" + stage.key, stage.aid_title, Enums.CardType.SPELL, Enums.Element.NEUTRAL)
	aid.effect_text = stage.aid_effect

func idle() -> bool:
	return (not state.is_game_over and state.active_player_id == 0 and state.current_phase == Enums.Phase.ACTION
		and not state.effect_chain.is_open and not state.effect_chain.is_resolving and state.response_player < 0
		and state.pending_combat.is_empty() and state.guest_attacker == null and state.pending_turn_start.is_empty()
		and state.pending_leave_triggers.is_empty() and state.pending_unit_damage_triggers.is_empty()
		and state.pending_damage_prevention_triggers.is_empty())

## 剧情行动只在己方无待处理效果时开放，不进入手牌使用区或实际卡组。
func play_aid(choice: String = "") -> bool:
	if not aid or not idle(): return false
	if stage.key == "descent" and engaged_round == round_no: return false
	if stage.key == "pages" and choice not in ["baize","kunpeng"]: return false
	if stage.key != "pages" and not choice.is_empty(): return false
	PrintDuel.resolve(_resolve_aid.bind(choice))
	return aid_spent

func _resolve_aid(choice: String) -> void:
	aid_spent = true
	aid = null
	match stage.key:
		"coffee": form = "student"
		"descent": covered_round = round_no
		"pages":
			form = choice
			_check_morph()

func companion_name() -> String:
	return FORMS[form][0] if not form.is_empty() else "星轮"

func epilogue() -> String:
	var action := "cover" if covered_round > 0 else form
	return stage.endings.get(action,stage.ending)

func image_id() -> String:
	return FORMS[form][1] if not form.is_empty() else ("M8-02" if stage.key == "coffee" else "M8-03")

func stats() -> Vector2i:
	if form.is_empty(): return Vector2i.ZERO
	return Vector2i(FORMS[form][2], FORMS[form][3])

func can_sortie() -> bool:
	return idle() and not form.is_empty() and round_no > 1 and last_sortie != round_no and rest_round != round_no

func _proxy() -> UnitInstance:
	var power := stats()
	var card := CardData.new("STORY-" + form, "同行 · " + companion_name(),
		Enums.CardType.BATTLE_SPIRIT, Enums.Element.NEUTRAL, 0, power.x, power.y)
	return UnitInstance.new(card, 0)

func targets() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if not can_sortie(): return result
	var unit := _proxy()
	for kind: Enums.TargetType in [DEF, PLAYER, ATK]:
		for i in (1 if kind == PLAYER else 3):
			var preview := CombatResolver.preview_attack(state, unit, kind, i)
			if not preview.success: continue
			var target: UnitInstance = null
			if kind == ATK: target = state.boards[1].attack_slots[i]
			if kind == DEF: target = state.boards[1].defense_slots[i]
			result.append({"kind":kind,"slot":i,"unit":target,"preview":preview,
				"redirect":CombatResolver.defense_redirect(state,unit,kind,i) != null})
	return result

## 目标选择与实际宣言之间再次核对实例，杜绝过期选项穿过护卫或误打换入的牌。
func begin_sortie(option: Dictionary, interactive: bool = true) -> Dictionary:
	var invalid := {"success":false}
	if not can_sortie(): return invalid
	for valid: Dictionary in targets():
		if valid.kind != option.get("kind") or valid.slot != option.get("slot") or valid.unit != option.get("unit"): continue
		state.guest_attacker = _proxy()
		var report := CombatResolver.resolve_combat(state, state.guest_attacker, valid.kind, valid.slot, null, true, interactive)
		if not report.get("awaiting_response",false): finish_sortie(report)
		return report
	return invalid

func finish_sortie(report: Dictionary) -> void:
	if not state.guest_attacker or not state.pending_combat.is_empty(): return
	var guest := state.guest_attacker
	state.guest_attacker = null
	if not report.get("success",false): return
	last_sortie = round_no
	if not report.get("battle_cancelled",false) and can_intercept(report.get("defender")):
		engaged_round = round_no
	if guest.is_destroyed(): rest_round = round_no + 1
	if stage.key == "pages" and charged: _offer()
