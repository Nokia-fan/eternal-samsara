extends Node

const Enums = preload("res://core/Enums.gd")
const CardData = preload("res://core/CardData.gd")
const UnitInstance = preload("res://core/UnitInstance.gd")

## 全局对决事件广播总线 (EventBus)
## 用于解耦 UI 渲染与规则引擎逻辑

signal turn_started(turn_number: int, active_player_id: int)
signal phase_changed(new_phase: Enums.Phase)
signal mana_charged(player_id: int, element: Enums.Element, total_mana: int)
signal card_drawn(player_id: int, card: CardData)
signal unit_deployed(player_id: int, unit: UnitInstance, zone: Enums.ZoneType, slot: int)
signal attack_declared(attacker: UnitInstance, target_type: Enums.TargetType, target_slot: int)
signal combat_resolved(report: Dictionary)
signal unit_destroyed(unit: UnitInstance, graveyard_player_id: int)
signal player_damaged(player_id: int, amount: int, current_hp: int)
signal game_over(winner_id: int, reason: String)
signal theme_changed(theme_id: String)
signal settings_changed()
