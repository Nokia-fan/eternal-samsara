class_name BoardState
extends RefCounted

const Enums = preload("res://core/Enums.gd")
const CardData = preload("res://core/CardData.gd")
const UnitInstance = preload("res://core/UnitInstance.gd")

## 攻击区（3 个槽位）
var duel: WeakRef
var side := -1
var attack_slots: Array = [null, null, null]

## 防守区（3 个槽位）
var defense_slots: Array = [null, null, null]

## 持续魔法及旧版结界共用稳定索引。保留旧局初始索引，按需增长，离场不移动其他副本。
var shield_targets: Dictionary[int, UnitInstance] = {}
var shield_stones: Dictionary[int, int] = {}
var shield_stat_applied: Dictionary[int, bool] = {}
var enchant_bonuses: Dictionary[int, Vector2i] = {}
var magic_slots: Array = [null, null, null]
## 入场序号既用于区分同一份 CardData 的副本，也给展示层提供先后顺序。
var magic_generation: Array[int] = [0, 0, 0]
var _magic_serial := 0

## 阵型区（1 个专属阵型槽位）
var formation_slot: CardData = null
var formation_generation := 0

func _init() -> void:
	attack_slots = [null, null, null]
	defense_slots = [null, null, null]
	formation_slot = null

## ST3-08 效果只改变战区用途，保留槽位地址、入场时间、移动与攻击记录。
var defense_is_attack := false

func in_attack_zone(u: UnitInstance) -> bool:
	return u.current_zone == Enums.ZoneType.ATTACK_ZONE or (defense_is_attack and u.current_zone == Enums.ZoneType.DEFENSE_ZONE)

func convert_defense() -> void:
	defense_is_attack = true

## 核心护卫查询：防守区是否存在至少一个存活单位
func has_guard_units() -> bool:
	if defense_is_attack: return false
	for unit in defense_slots:
		if unit != null and not unit.is_destroyed():
			return true
	return false

## 获取所有防守区存活单位
func get_guard_units(include_face_down: bool = true) -> Array:
	if defense_is_attack: return []
	var result: Array = []
	for unit in defense_slots:
		if unit != null and not unit.is_destroyed() and (include_face_down or not unit.face_down):
			result.append(unit)
	return result

## 获取所有攻击区存活单位
func get_attack_units(include_face_down: bool = true) -> Array:
	var result: Array = []
	for unit in (attack_slots + defense_slots if defense_is_attack else attack_slots):
		if unit != null and not unit.is_destroyed() and (include_face_down or not unit.face_down):
			result.append(unit)
	return result

## 925.13 卡牌效果仅枚举公开目标。战斗和格位占用继续看全部单位。
func face_up_units(attack_first: bool = false) -> Array:
	if attack_first: return get_attack_units(false) + get_guard_units(false)
	return get_guard_units(false) + get_attack_units(false)

## 在场回合状态与结界查询包括乘员，战位和通常单位目标仍使用 face_up_units。
func units_with_mounted(standing: Array) -> Array[UnitInstance]:
	var units: Array[UnitInstance] = []
	for unit: UnitInstance in standing:
		if not unit: continue
		units.append(unit)
		for i in unit.mounted_spirits.size():
			var rider := unit.mounted_unit(i)
			if rider: units.append(rider)
	return units

## 效果明置战魂或载具时，同样检查区域限制。盖放跳过这些限制。
var forbidden_names: Dictionary = {}
var sea_replaces_magic := false

func allows_unit(card: CardData, releasing: Dictionary = {}) -> bool:
	if card and card.card_name in forbidden_names: return false
	if not card or card.card_type not in [Enums.CardType.BATTLE_SPIRIT,Enums.CardType.VEHICLE] or card.defense_power <= 0: return false
	if card.is_unique_on_field and has_unit_named(card.card_name,releasing): return false
	if not card.unique_group.is_empty() and has_card_name_containing(card.unique_group): return false
	return not card.is_sanctuary or not has_sanctuary()

## 检查战场上是否存在同名战魂/载具 (用于【场上唯一】判定)
func has_unit_named(card_name: String, releasing: Dictionary = {}) -> bool:
	# 801.4、907.2。等待破坏无效的单位仍在战区。
	for unit: UnitInstance in attack_slots + defense_slots:
		if not unit or unit.face_down: continue
		if unit.card_data.card_name == card_name: return true
		# 907.2。附在该单位上的唯一灵魂武装同样仍在战区。
		if _has_arm_named(unit,card_name,releasing): return true
		for i in unit.mounted_spirits.size():
			if unit.mounted_spirits[i].card_name == card_name and not _releasing_rider(unit,i,releasing): return true
			var rider := unit.mounted_unit(i)
			if rider and _has_arm_named(rider,card_name,releasing): return true
	return false

func _has_arm_named(unit: UnitInstance, card_name: String, releasing: Dictionary) -> bool:
	for arm: Dictionary in unit.attached_arms:
		# 解放时仅排除正在变回战魂的这一件武装，其他同名副本仍参与检查。
		if is_same(arm,releasing): continue
		if arm.card.is_unique_on_field and arm.card.card_name == card_name: return true
	return false

func _releasing_rider(carrier: UnitInstance, index: int, releasing: Dictionary) -> bool:
	return releasing.get("carrier") == carrier and releasing.get("rider_index",-1) == index

## 白皮书 907.3：检查魔法区是否已存在同名持续魔法
func has_magic_named(card_name: String) -> bool:
	for magic: CardData in magic_slots:
		if magic != null and magic.card_name == card_name:
			return true
	return false

## 检查指定槽位是否为空
func is_slot_empty(zone: Enums.ZoneType, slot: int) -> bool:
	if zone == Enums.ZoneType.ATTACK_ZONE:
		if slot < 0 or slot > 2: return false
		return attack_slots[slot] == null
	elif zone == Enums.ZoneType.DEFENSE_ZONE:
		if slot < 0 or slot > 2: return false
		return defense_slots[slot] == null
	elif zone == Enums.ZoneType.MAGIC_ZONE:
		if sea_replaces_magic or slot < 0 or slot > magic_slots.size(): return false
		return slot == magic_slots.size() or magic_slots[slot] == null
	return false

## 查询不扩容。使用动作入链后，结算时再找位置，不能提前抢占空位。
func next_magic_slot() -> int:
	if sea_replaces_magic: return -1
	var free := magic_slots.find(null)
	return free if free >= 0 else magic_slots.size()

func magic_count() -> int:
	return magic_slots.size() - magic_slots.count(null)

func matches_magic(slot: int, card: CardData, generation: int) -> bool:
	return slot >= 0 and slot < magic_slots.size() and magic_generation[slot] == generation and magic_slots[slot] == card

func add_magic(card: CardData) -> bool:
	return place_magic(card,next_magic_slot())

func place_magic(card: CardData, slot: int) -> bool:
	if not card or not is_slot_empty(Enums.ZoneType.MAGIC_ZONE,slot): return false
	_magic_serial += 1
	if slot == magic_slots.size():
		magic_slots.append(card)
		magic_generation.append(_magic_serial)
	else:
		magic_slots[slot] = card
		magic_generation[slot] = _magic_serial
	return true

## 只在卡牌效果选择和结算时过滤免疫。规则放置、占位与离场清理仍读取真实槽位。
func magic_effect_target(slot: int) -> CardData:
	if slot < 0 or slot >= magic_slots.size(): return null
	var c: CardData = magic_slots[slot]
	if c and c.id == "M4-69" and duel:
		var s := duel.get_ref() as GameState
		if s and s.mana_zone[1-side].size() < 5: return null
	return null if c and c.id == "M14-70" else c

## 移除持续魔法
func remove_magic(slot: int) -> CardData:
	if slot < 0 or slot >= magic_slots.size():
		return null
	var removed: CardData = magic_slots[slot]
	if shield_stones.has(slot):
		shield_stones.erase(slot)
		shield_stat_applied.erase(slot)
	if shield_targets.has(slot):
		var target := shield_targets[slot]
		if removed and removed.id == "M9-97": target.remove_pi_seal()
		if shield_stat_applied.get(slot, true):
			var bonus: Vector2i = enchant_bonuses.get(slot, Vector2i(1, 1))
			target.current_ap -= bonus.x
			target.current_dp -= bonus.y
			target.max_dp -= bonus.y
		shield_targets.erase(slot)
		shield_stat_applied.erase(slot)
		enchant_bonuses.erase(slot)
	magic_slots[slot] = null
	return removed

## 展开阵型 (替换已有阵型，旧阵型返回额外卡组)
func deploy_formation(card: CardData) -> CardData:
	if sea_replaces_magic: return card
	var old_formation: CardData = formation_slot
	formation_generation += 1
	formation_slot = card
	return old_formation

## Remove the current formation card from the field.
func remove_formation() -> CardData:
	var old_formation: CardData = formation_slot
	formation_slot = null
	return old_formation

## 由对局同步。所有新进场路径共用，场内移动和预设的进场时间保持不变。
var current_turn := 0

## 放置单位进槽位
func place_unit(unit: UnitInstance, zone: Enums.ZoneType, slot: int) -> bool:
	if unit and not unit.face_down and unit.card_data and unit.card_data.card_name in forbidden_names: return false
	if not is_slot_empty(zone, slot):
		return false
	unit.duel = duel
	if unit.entered_turn == 0: unit.entered_turn = current_turn
	unit.current_zone = zone
	unit.slot_index = slot
	unit.sync_mounted_positions()
	if zone == Enums.ZoneType.ATTACK_ZONE:
		attack_slots[slot] = unit
	elif zone == Enums.ZoneType.DEFENSE_ZONE:
		defense_slots[slot] = unit
	return true

## 601.1、603.1。场内换区不重新进场，同名进场封锁不影响场上已有单位。
func move_between_zones(unit: UnitInstance, destination: Enums.ZoneType, slot: int) -> bool:
	if not unit or unit.face_down or not unit.card_data: return false
	if unit.current_zone not in [Enums.ZoneType.ATTACK_ZONE, Enums.ZoneType.DEFENSE_ZONE]: return false
	if destination not in [Enums.ZoneType.ATTACK_ZONE, Enums.ZoneType.DEFENSE_ZONE] or destination == unit.current_zone: return false
	var source := attack_slots if unit.current_zone == Enums.ZoneType.ATTACK_ZONE else defense_slots
	if unit.slot_index < 0 or unit.slot_index >= source.size() or source[unit.slot_index] != unit: return false
	if not is_slot_empty(destination,slot): return false
	var target := attack_slots if destination == Enums.ZoneType.ATTACK_ZONE else defense_slots
	source[unit.slot_index] = null
	target[slot] = unit
	unit.current_zone = destination
	unit.slot_index = slot
	unit.sync_mounted_positions()
	return true

## 移除单位 (例如击破进墓或回手)
func remove_unit(zone: Enums.ZoneType, slot: int) -> UnitInstance:
	if slot < 0 or slot > 2:
		return null
	var removed: UnitInstance = null
	if zone == Enums.ZoneType.ATTACK_ZONE:
		removed = attack_slots[slot]
		attack_slots[slot] = null
	elif zone == Enums.ZoneType.DEFENSE_ZONE:
		removed = defense_slots[slot]
		defense_slots[slot] = null
	return removed

func prevents_special_damage(unit: UnitInstance) -> bool:
	if unit == null or unit.face_down or unit.card_data == null or unit.card_data.card_type != Enums.CardType.BATTLE_SPIRIT:
		return false
	for entry: Dictionary in unit.attached_enchantments:
		if entry.card.id == "S11-C06" and unit.allows_effect(entry.owner_id,entry.card): return true
	if unit.card_data.id == "M1-45" and not unit.effects_suppressed_this_turn:
		return true
	if "黄道卫士" not in unit.card_data.card_name:
		return false
	for ally: UnitInstance in face_up_units():
		if ally.card_data.id == "M2-13" and not ally.effects_suppressed_this_turn: return true
	return false

func shield_value_for(unit: UnitInstance) -> int:
	if unit == null or unit.face_down or unit.card_data == null or unit.card_data.card_type != Enums.CardType.BATTLE_SPIRIT:
		return 0
	var value := unit.card_data.shield_value if not unit.effects_suppressed_this_turn else 0
	for magic: CardData in magic_slots:
		if magic and magic.id == "S11-C07" and unit.allows_effect(unit.owner_id,magic): value += 1
	for source: UnitInstance in face_up_units():
		if source.effects_suppressed_this_turn: continue
		if source.card_data.id == "M1-70": value += 1
		elif source.card_data.id == "M1-73": value += 2
	return value

## 白皮书 922：「A」唯一——检查战区或魔法区中是否存在名称含有 substr 的卡牌
func has_card_name_containing(substr: String, include_magic: bool = false) -> bool:
	if substr.is_empty():
		return false
	for u: UnitInstance in attack_slots + defense_slots:
		if u != null and not u.face_down and u.card_data != null and u.card_data.card_name.contains(substr):
			return true
	if include_magic:
		for m: CardData in magic_slots:
			if m != null and m.card_name.contains(substr):
				return true
	return false

## 白皮书 911：圣域——检查我方场上是否已存在圣域卡牌
func has_sanctuary() -> bool:
	for u: UnitInstance in attack_slots + defense_slots:
		if u != null and not u.face_down and u.card_data != null and u.card_data.is_sanctuary:
			return true
	for m: CardData in magic_slots:
		if m != null and m.is_sanctuary:
			return true
	if formation_slot != null and formation_slot.is_sanctuary:
		return true
	return false

func immune_to_opponent_magic_effects(unit: UnitInstance, source_card: CardData = null) -> bool:
	if unit and not unit.allows_effect(1-unit.owner_id,source_card): return true
	if unit == null or unit.card_data == null or unit.card_data.card_type != Enums.CardType.BATTLE_SPIRIT:
		return false
	if unit.card_data.is_sanctuary: return true
	if unit.immune_to_opponent_magic_effects(): return true
	var resist := maxi(unit.card_data.magic_resist,unit.temporary_magic_resist)
	if source_card and not unit.effects_suppressed_this_turn and resist > 0:
		if not source_card.variable_cost and source_card.total_cost <= resist:
			return true
	for source: UnitInstance in face_up_units():
		if source.card_data.id == "M1-74" and not source.effects_suppressed_this_turn:
			return true
	return false
