class_name EffectResolver
extends RefCounted

const Enums = preload("res://core/Enums.gd")
const CardData = preload("res://core/CardData.gd")
const UnitInstance = preload("res://core/UnitInstance.gd")
const BoardState = preload("res://core/BoardState.gd")
const GameState = preload("res://core/GameState.gd")
const Damage = preload("res://core/DamageResolver.gd")

## 触发时点枚举字符串规范
## "ON_PLAY": 魔法/阵型打出瞬间
## "ON_ENTER_BOARD": 战魂/载具进入战场瞬间
## "ON_ATTACK": 选定发起攻击瞬间
## "ON_DESTROYED": 受到致命伤害送入墓地瞬间
## "ON_TURN_START": 回合开始阶段

## 触发并解析特定时点的所有卡牌效果
## 返回包含执行摘要的日志数组 Array[String]
static func resolve_triggers(
	game_state: GameState,
	trigger_name: String,
	source_card: CardData,
	source_unit: UnitInstance = null,
	context: Dictionary = {}
) -> Array[String]:
	var logs: Array[String] = []
	if source_card == null or game_state.is_game_over:
		return logs
	
	# 1. 执行声明式原子效果列表
	for fx in source_card.effects:
		var effect_trigger: String = fx.get("trigger", "")
		if effect_trigger == trigger_name:
			var log_msg: String = _execute_atomic_effect(game_state, fx, source_card, source_unit, context)
			if not log_msg.is_empty():
				logs.append(log_msg)
	
	# 2. 执行特殊脚本钩子 (若存在)
	if source_card.custom_effect_hook.is_valid():
		var hook_context: Dictionary = context.duplicate()
		hook_context["source_card"] = source_card
		hook_context["source_unit"] = source_unit
		hook_context["trigger"] = trigger_name
		source_card.custom_effect_hook.call(game_state, hook_context)
		logs.append("⚡ 触发特殊异能钩子效果！")
	
	return logs

## 执行单条原子效果指令
static func _execute_atomic_effect(
	game_state: GameState,
	effect: Dictionary,
	source_card: CardData,
	source_unit: UnitInstance,
	context: Dictionary
) -> String:
	var op: String = effect.get("op", "").to_upper()
	var target_spec: String = effect.get("target", "SELF").to_upper()
	var value: int = int(effect.get("value", 0))
	var owner_id: int = source_unit.owner_id if source_unit != null else game_state.active_player_id
	var opp_id: int = game_state.get_opponent_id(owner_id)
	
	match op:
		"DRAW_CARD":
			# 抽牌操作
			var count: int = max(1, value)
			var drawn_names: Array[String] = []
			for i in range(count):
				var card: CardData = game_state.draw_card(owner_id)
				if card != null:
					drawn_names.append(card.card_name)
				if game_state.is_game_over:
					break
			return "【%s】触发抽牌效果，抽取了 %d 张卡牌 (%s)" % [
				source_card.card_name, drawn_names.size(), ", ".join(drawn_names)
			]
		
		"HEAL_PLAYER":
			# 回复生命值
			var target_player: int = owner_id if target_spec == "OWNER_PLAYER" else opp_id
			var old_hp: int = game_state.player_hp[target_player]
			game_state.player_hp[target_player] = min(30, game_state.player_hp[target_player] + value)
			var healed: int = game_state.player_hp[target_player] - old_hp
			return "【%s】回复玩家 %d 生命值 %d 点 (当前: %d/30)" % [
				source_card.card_name, target_player, healed, game_state.player_hp[target_player]
			]
		
		"DAMAGE_PLAYER":
			# 直接对玩家造成伤害
			var target_player: int = opp_id if target_spec == "OPPONENT_PLAYER" else owner_id
			game_state.apply_damage_to_player(target_player, value, false, owner_id)
			return "【%s】对玩家 %d 造成 %d 点直击伤害！(剩余: %d/30)" % [
				source_card.card_name, target_player, value, game_state.player_hp[target_player]
			]
		
		"DAMAGE_UNIT":
			# 对战场单位造成伤害
			var target_unit: UnitInstance = context.get("target_unit")
			if target_unit != null and target_unit.owner_id != owner_id and source_card.card_type in [Enums.CardType.SPELL,Enums.CardType.CONTINUOUS_SPELL] and game_state.boards[target_unit.owner_id].immune_to_opponent_magic_effects(target_unit):
				return "【%s】未能影响具有魔法免疫的战魂" % target_unit.card_data.card_name
			if target_unit != null and not target_unit.is_destroyed():
				Damage.deal(game_state,target_unit,value)
				var msg: String = "【%s】对【%s】造成 %d 点技能伤害！" % [
					source_card.card_name, target_unit.card_data.card_name, value
				]
				if target_unit.is_destroyed():
					game_state.boards[target_unit.owner_id].remove_unit(target_unit.current_zone, target_unit.slot_index)
					game_state.graveyard[target_unit.owner_id].append(target_unit.card_data)
					msg += " 💥 目标被完全摧毁送入墓地！"
				return msg
		
		"DAMAGE_ALL_DEFENDERS":
			# 对敌方防守区全体造成 AOE 伤害 (破防神技)
			var opp_board: BoardState = game_state.boards[opp_id]
			var hit_count: int = 0
			for i in range(3):
				var def_unit: UnitInstance = opp_board.defense_slots[i]
				if def_unit != null and not def_unit.is_destroyed():
					if opp_board.immune_to_opponent_magic_effects(def_unit): continue
					Damage.deal(game_state,def_unit,value)
					hit_count += 1
					if def_unit.is_destroyed():
						opp_board.remove_unit(Enums.ZoneType.DEFENSE_ZONE, i)
						game_state.graveyard[opp_id].append(def_unit.card_data)
			return "【%s】扫荡防守区！对敌方防守区全体造成 %d 点伤害 (命中 %d 个目标)" % [
				source_card.card_name, value, hit_count
			]
		
		"BUFF_STAT":
			# 属性临时/永久增益
			var ap_buff: int = int(effect.get("ap_delta", 0))
			var dp_buff: int = int(effect.get("dp_delta", 0))
			if target_spec == "SELF" and source_unit != null:
				source_unit.current_ap += ap_buff
				source_unit.current_dp += dp_buff
				return "【%s】激发增益！AP %+d, DP %+d (现为: AP %d / DP %d)" % [
					source_card.card_name, ap_buff, dp_buff, source_unit.current_ap, source_unit.current_dp
				]
		
		_:
			return "【%s】执行了未知指令: %s" % [source_card.card_name, op]
	
	return ""
