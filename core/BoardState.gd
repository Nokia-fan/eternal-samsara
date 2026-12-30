class_name BoardState
extends RefCounted

const Enums = preload("res://core/Enums.gd")
const CardData = preload("res://core/CardData.gd")
const UnitInstance = preload("res://core/UnitInstance.gd")

## 只在战位/魔法实际改变后重新检定场上自动效果。
signal layout_changed
var magic_counters: Dictionary[int,int] = {}
## 828。兼容旧卡原生指示物计数。命名和战斗修正另以实物序号逐枚存储。
var magic_marks: Dictionary[int,Array] = {}
var formation_marks: Array[Dictionary] = []

## 攻击区（3 个槽位）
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

## 效果明置战魂或载具时，同样检查区域限制。盖放跳过这些限制。
var forbidden_names: Dictionary = {}
## 凶暴锁杀仅禁止进入战区。同名的魔法区使用、置石和场内移动仍可进行。
var forbidden_unit_names: Dictionary = {}
var sea_replaces_magic := false

func forbids_unit(card: CardData) -> bool:
	return card and (card.card_name in forbidden_names or card.card_name in forbidden_unit_names or preload("res://core/Activation13.gd").blocks_entry(self,card))

func allows_unit(card: CardData, leaving_arm: Dictionary = {}) -> bool:
	if forbids_unit(card): return false
	if not card or card.card_type not in [Enums.CardType.BATTLE_SPIRIT,Enums.CardType.VEHICLE] or card.defense_power <= 0: return false
	if card.is_unique_on_field and has_unit_named(card.card_name,leaving_arm): return false
	if not card.unique_group.is_empty() and has_card_name_containing(card.unique_group): return false
	return not card.is_sanctuary or sanctuary_available()

## 检查战场上是否存在同名战魂/载具 (用于【场上唯一】判定)
func has_unit_named(card_name: String, leaving_arm: Dictionary = {}) -> bool:
	# 801.4、907.2。等待破坏无效的单位及它的附属牌仍在战区。
	for host: UnitInstance in attack_slots + defense_slots:
		if not host or host.face_down: continue
		if host.card_data.card_name == card_name or _has_arm_named(host,card_name,leaving_arm): return true
		for rider: CardData in host.mounted_spirits:
			if rider.card_name == card_name: return true
		for rider: UnitInstance in host.mounted_units.values():
			if _has_arm_named(rider,card_name,leaving_arm): return true
	return false

func _has_arm_named(host: UnitInstance, card_name: String, leaving_arm: Dictionary) -> bool:
	for arm: Dictionary in host.attached_arms:
		# 827.2。只排除正要解放的那一份。
		if not is_same(arm,leaving_arm) and arm.card.is_unique_on_field and arm.card.card_name == card_name: return true
	return false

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

## 保留选位操作。已有空位时只列空位，最后一格也满时开放新位置。
func magic_destinations() -> Array[int]:
	var slots: Array[int] = []
	if sea_replaces_magic: return slots
	for i in magic_slots.size():
		if not magic_slots[i]: slots.append(i)
	if slots.is_empty(): slots.append(magic_slots.size())
	return slots

## 魔法区没有位置上限。回应期间原本空着的格被占据，不影响本次部署。
func placement_slot(preferred: int) -> int:
	if is_slot_empty(Enums.ZoneType.MAGIC_ZONE,preferred): return preferred
	return next_magic_slot()

func magic_count() -> int:
	return magic_slots.size() - magic_slots.count(null)

func matches_magic(slot: int, card: CardData, generation: int) -> bool:
	return slot >= 0 and slot < magic_slots.size() and magic_generation[slot] == generation and magic_slots[slot] == card

func add_magic(card: CardData) -> bool:
	return place_magic(card,next_magic_slot())

func place_magic(card: CardData, slot: int) -> bool:
	if card and card.is_sanctuary and not sanctuary_available(): return false
	if not card or not is_slot_empty(Enums.ZoneType.MAGIC_ZONE,slot): return false
	var duel: GameState = duel_ref.get_ref() if duel_ref else null
	const Galaxy := preload("res://core/GalaxyExtra.gd")
	if duel and duel.print_mode and not Galaxy.can_enter(duel,duel.boards.find(self),card): return false
	_magic_serial += 1
	if slot == magic_slots.size():
		magic_slots.append(card)
		magic_generation.append(_magic_serial)
	else:
		magic_slots[slot] = card
		magic_generation[slot] = _magic_serial
	magic_counters.erase(slot)
	magic_marks.erase(slot)
	layout_changed.emit()
	if duel and duel.print_mode:
		Galaxy.entered(duel,duel.boards.find(self),card)
		preload("res://core/WesternEntryEvents.gd").card_entered(duel,duel.boards.find(self),card)
		preload("res://core/M1Field.gd").arrive(duel,duel.boards.find(self),card)
		if card.id == "SP-166": preload("res://core/DiyLuBu.gd").queue_magic_entry(duel,duel.boards.find(self),card)
	return true

## 只在卡牌效果选择和结算时过滤免疫。规则放置、占位与离场清理仍读取真实槽位。
func magic_effect_target(slot: int, source: CardData = null, opposing: bool = false) -> CardData:
	if slot < 0 or slot >= magic_slots.size(): return null
	var c: CardData = magic_slots[slot]
	# 911.4。对手不能以圣域为对象，控制者仍可用己方效果移走。
	if c and opposing and c.is_sanctuary: return null
	if c and (source or opposing) and preload("res://core/G2Silo.gd").magic_protected(self,slot): return null
	if c and source and source.card_type == Enums.CardType.BATTLE_SPIRIT:
		var state := duel_ref.get_ref() as GameState if duel_ref else null
		if state and state.used.has(preload("res://core/Activation13.gd").magic_ward_key(self,magic_generation[slot])): return null
		if c.id in ["M2-91","G2-201"] or CardDatabase.canonical_id(c) == "M6-87": return null
		if opposing and CardDatabase.canonical_id(c) in ["M1-106","M6-78"]: return null
	if c and c.id == "M4-69" and duel_ref:
		var state := duel_ref.get_ref() as GameState
		var side := state.boards.find(self) if state else -1
		if side >= 0 and state.mana_count(1-side) < 5: return null
	return null if c and c.id == "M14-70" else c

## 移除持续魔法
func remove_magic(slot: int, actor: int = -1, notify_leave: bool = true) -> CardData:
	if slot < 0 or slot >= magic_slots.size():
		return null
	var removed: CardData = magic_slots[slot]
	if notify_leave and removed and duel_ref:
		var state := duel_ref.get_ref() as GameState
		if state: preload("res://core/JianxiaAdjustments.gd").magic_leaving(state,state.boards.find(self),removed,actor)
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
	magic_counters.erase(slot)
	magic_marks.erase(slot)
	layout_changed.emit()
	return removed

## 206.5.e。返回旧阵型，由使用命令送回额外卡组。
func deploy_formation(card: CardData) -> CardData:
	if sea_replaces_magic: return card
	var old_formation: CardData = formation_slot
	formation_slot = card
	formation_generation += 1
	formation_marks.clear()
	preload("res://core/M23Formation.gd").update_riders(self)
	layout_changed.emit()
	return old_formation

## Remove the current formation card from the field.
func remove_formation() -> CardData:
	var old_formation: CardData = formation_slot
	formation_slot = null
	formation_marks.clear()
	preload("res://core/M23Formation.gd").update_riders(self)
	layout_changed.emit()
	return old_formation

## 由对局同步。所有新进场路径共用，场内移动和预设的进场时间保持不变。
var current_turn := 0

## 仅用于由当下局面决定的自动效果。允许重新载入战场及同进程多局并行。
var duel_ref: WeakRef

func bind_duel(s: GameState) -> void:
	duel_ref = weakref(s) if s else null
	for host: UnitInstance in attack_slots + defense_slots:
		if host:
			host.duel_ref = duel_ref
			for i in host.mounted_spirits.size():
				preload("res://core/VehicleGroups.gd").passenger(host,i).duel_ref = duel_ref

## 放置单位进槽位
func place_unit(unit: UnitInstance, zone: Enums.ZoneType, slot: int) -> bool:
	if unit and not unit.face_down and forbids_unit(unit.card_data): return false
	if not is_slot_empty(zone, slot):
		return false
	unit.duel_ref = duel_ref
	if unit.entered_turn == 0: unit.entered_turn = current_turn
	unit.current_zone = zone
	unit.slot_index = slot
	if zone == Enums.ZoneType.ATTACK_ZONE:
		attack_slots[slot] = unit
	elif zone == Enums.ZoneType.DEFENSE_ZONE:
		defense_slots[slot] = unit
	preload("res://core/VehicleGroups.gd").refresh_board(self)
	layout_changed.emit()
	return true

## 601.1、603.1。场内换区不重新进场，同名进场封锁不影响场上已有单位。
func move_between_zones(unit: UnitInstance, destination: Enums.ZoneType, slot: int) -> bool:
	if not unit or unit.face_down or not unit.card_data or unit.temporary_move_prohibition: return false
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
	preload("res://core/VehicleGroups.gd").refresh_board(self)
	layout_changed.emit()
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
	if removed:
		preload("res://core/VehicleGroups.gd").refresh_board(self)
		layout_changed.emit()
	return removed

func prevents_special_damage(unit: UnitInstance) -> bool:
	if unit and not unit.face_down and (unit.enchanted_special_ward or unit.get_meta("m23_no_special",false)): return true
	if unit == null or unit.face_down or unit.card_data == null or unit.card_data.card_type != Enums.CardType.BATTLE_SPIRIT:
		return false
	for entry: Dictionary in unit.attached_enchantments:
		if entry.card.id == "S11-C06" and unit.allows_effect(entry.owner_id,entry.card): return true
	if CardDatabase.canonical_id(unit.card_data) == "M1-45" and not unit.effects_suppressed_this_turn:
		return true
	if unit.duel_state(): return false
	if "黄道卫士" not in unit.card_data.card_name:
		return false
	for ally: UnitInstance in face_up_units():
		if ally.card_data.id == "M2-13" and not ally.effects_suppressed_this_turn: return true
	return false

func shield_value_for(unit: UnitInstance) -> int:
	if unit == null or unit.face_down or unit.card_data == null or unit.effects_suppressed_this_turn or unit.temporary_keyword_loss: return 0
	var value := unit.card_data.shield_value + unit.enchanted_shield
	for model: CardData in unit.acquired_effects: value += model.shield_value
	if unit.card_data.card_type == Enums.CardType.VEHICLE:
		return value + preload("res://core/G2Fleet.gd").shield(self,unit)
	if unit.card_data.card_type != Enums.CardType.BATTLE_SPIRIT: return 0
	for magic: CardData in magic_slots:
		if magic and magic.id == "S11-C07" and unit.allows_effect(unit.owner_id,magic): value += 1
	return value + preload("res://core/M1Light.gd").shield_bonus(self,unit)

## 白皮书 922：「A」唯一——检查战区或魔法区中是否存在名称含有 substr 的卡牌
func has_card_name_containing(substr: String, include_magic: bool = false) -> bool:
	if substr.is_empty():
		return false
	for u: UnitInstance in attack_slots + defense_slots:
		if u != null and not u.face_down and u.card_data != null and u.card_data.card_name.contains(substr):
			return true
		if u != null and not u.face_down:
			for passenger: CardData in u.mounted_spirits:
				if passenger.card_name.contains(substr): return true
	if include_magic:
		for m: CardData in magic_slots:
			if m != null and m.card_name.contains(substr):
				return true
	return false

## 911.2。已在场和正在使用的圣域都会占位。法力区和手牌充能不占位。
func sanctuary_available() -> bool:
	if has_sanctuary(): return false
	var duel: GameState = duel_ref.get_ref() if duel_ref else null
	if not duel or not duel.print_mode or not duel.effect_chain: return true
	var p := duel.boards.find(self)
	for link: Dictionary in duel.effect_chain.items:
		if link.controller != p or link.source_zone != "hand" or link.face_down: continue
		var pending: CardData = link.card
		if pending and pending.is_sanctuary: return false
	return true

## 仅统计在场卡牌。
func has_sanctuary() -> bool:
	for u: UnitInstance in attack_slots + defense_slots:
		if not u or u.face_down or not u.card_data: continue
		for member: UnitInstance in preload("res://core/M1Units.gd").instances(u):
			for entry: Dictionary in member.attached_enchantments:
				if entry.card.is_sanctuary: return true
		if u.card_data.is_sanctuary: return true
		for c: CardData in u.mounted_spirits:
			if c.is_sanctuary: return true
		for arm: Dictionary in u.attached_arms:
			if arm.card.is_sanctuary: return true
	for m: CardData in magic_slots:
		if m != null and m.is_sanctuary:
			return true
	if formation_slot != null and formation_slot.is_sanctuary:
		return true
	return false

func accepts_effect(unit: UnitInstance, controller: int, source: CardData) -> bool:
	if not unit or unit.face_down: return false
	if controller != unit.owner_id and source and source.card_type in [Enums.CardType.SPELL,Enums.CardType.CONTINUOUS_SPELL]:
		return not immune_to_opponent_magic_effects(unit,source)
	return unit.allows_effect(controller,source)

func _ignores_resistance(unit: UnitInstance, source: CardData, resist: int) -> bool:
	if source.id in ["SP-150","M11-73","M12-73","M13-64"]: return true
	if source.id == "SP-141" and resist <= 5: return true
	var s := unit.duel_state()
	if not s: return false
	var p := 1-unit.owner_id
	if resist <= 5 and "星武技" in source.subtypes and s.mana_count(p,Enums.Element.LIGHT) >= 1:
		for stone: CardData in s.stones[p]:
			if stone and stone.id == "SP-147": return true
	for ally: UnitInstance in s.boards[p].face_up_units():
		if source.id == "M14-42" and "F·J" in ally.card_data.subtypes: return true
		if ally.effects_suppressed_this_turn: continue
		if ally.card_data.id == "M14-34" and source.total_cost == 1: return true
		if ally.card_data.id == "M12-63" and "法器" in source.subtypes: return true
	return false

func immune_to_opponent_magic_effects(unit: UnitInstance, source_card: CardData = null) -> bool:
	if unit and not unit.face_down and source_card and source_card.id in ["P3-X35","SP-124"]: return false
	if unit and (unit.untargetable_magic or not unit.allows_effect(1-unit.owner_id,source_card)): return true
	if unit == null or unit.card_data == null or unit.card_data.card_type != Enums.CardType.BATTLE_SPIRIT:
		return false
	if unit.card_data.is_sanctuary: return true
	if unit.immune_to_opponent_magic_effects(): return true
	if preload("res://core/M23Formation.gd").magic_immune(self,unit,source_card): return true
	var resist := maxi(unit.card_data.magic_resist,unit.temporary_magic_resist)
	for model: CardData in unit.acquired_effects: resist = maxi(resist,model.magic_resist)
	if unit.get_meta("m23_resist_four",false): resist = maxi(4,resist)
	if source_card and not unit.effects_suppressed_this_turn and resist > 0:
		# 818.2 他效参照 X 视为零。非 X 的固定费用仍计入。
		if source_card.total_cost <= resist and not _ignores_resistance(unit,source_card,resist):
			return true
	return preload("res://core/M1Light.gd").magic_immune(self,unit)
