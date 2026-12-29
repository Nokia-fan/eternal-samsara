extends RefCounted
## 209.6、405.2、803。只把本模块贡献的持续修正差额写回，不重置伤害、临时增减或指示物。
const R := preload("res://core/EarlyRules.gd")
const Groups := preload("res://core/VehicleGroups.gd")
const SPIRIT := Enums.CardType.BATTLE_SPIRIT
const ENCHANTS := ["G1-19","G1-37","G1-72","G1-73","G1-74","G1-79"]

## 搭载的战魂仍保留结界。给出乘员或其魔法时，仍能找到同一组群的载具。
static func base_of(s: GameState,u: UnitInstance) -> UnitInstance:
	if not u or not s.print_mode: return u
	for root: UnitInstance in s.boards[u.owner_id].face_up_units():
		if u == root: return root
		for i in root.mounted_spirits.size():
			if Groups.passenger(root,i) == u: return root
	return u

static func group_has(s: GameState,u: UnitInstance,id: String) -> bool:
	if not u: return false
	for member: UnitInstance in preload("res://core/M1Units.gd").instances(base_of(s,u)):
		if member.has_skill(id): return true
		for entry: Dictionary in member.attached_enchantments:
			if entry.card.id == id and R.magic_active(s,entry.card): return true
	return false

static func in_slot(s: GameState,p: int,id: String) -> bool:
	for c: CardData in s.boards[p].magic_slots:
		if c and c.id == id and R.magic_active(s,c): return true
	return false

static func valid_host(p: int,c: CardData,u: UnitInstance) -> bool:
	if not u or u.face_down or u.owner_id != p or not u.allows_enchant(p,c): return false
	var traits := u.card_data.subtypes
	if c.id == "G1-19": return "海底人" in traits
	if u.card_data.card_type != SPIRIT: return false
	match c.id:
		"G1-37": return "兽人" in traits or "战士" in traits
		"G1-72","G1-73","G1-74": return "银鬃" in traits
		"G1-79": return "赤月" in traits or "烈爪" in traits
	return false

static func can_attach(s: GameState,p: int,c: CardData,u: UnitInstance) -> bool:
	if not R.active(s,u) or not valid_host(p,c,u) or s.blocks_effect_move(u,p) and u.owner_id != p: return false
	if c.card_name in s.boards[p].forbidden_names: return false
	if c.is_unique_on_field and R.Magic.has_named(s,p,c.card_name): return false
	return true

static func attach(s: GameState,p: int,c: CardData,u: UnitInstance) -> void:
	u.attached_enchantments.append({"owner_id":p,"card":c,"serial":s.next_attachment_serial})
	s.next_attachment_serial += 1
	s.refresh_print_effects()
	preload("res://core/M23Enchants.gd").arrived(s,p,c)
	if c.id == "G1-19" and R.magic_active(s,c): R.draw(s,p)

static func high_card(s: GameState,p: int) -> bool:
	var board := s.boards[p]
	if board.formation_slot and board.formation_slot.total_cost >= 5: return true
	for magic: CardData in board.magic_slots:
		if magic and magic.total_cost >= 5: return true
	for u: UnitInstance in board.face_up_units():
		if u.field_total_cost() >= 5: return true
		for c: CardData in u.mounted_spirits:
			if c.total_cost >= 5: return true
		for item: Dictionary in u.attached_arms+u.attached_enchantments:
			if item.card.total_cost >= 5: return true
	return false

static func legion(s: GameState,u: UnitInstance) -> int:
	if not u.has_skill("G1-47") or not u.can_receive_stat_modifiers(): return 0
	var n := 0
	for dead: CardData in s.graveyard[u.owner_id]:
		if dead.card_name == "军团姬": n += 1
	return n

static func refresh(s: GameState) -> void:
	var muted := R.Cost.muted(s)
	for p: int in 2:
		var board := s.boards[p]
		var birds := not muted and in_slot(s,p,"S1-04")
		var rocks := not muted and in_slot(s,p,"S2-05")
		var wei := not muted and preload("res://core/DiyWei.gd").active(s,p)
		var lance: CardData
		if not muted:
			for slot: int in board.shield_targets:
				var magic: CardData = board.magic_slots[slot]
				if magic and magic.id == "S11-A03":
					lance = magic
					break
		var saka := 0
		var heroes := 0
		var units := board.face_up_units()
		for u: UnitInstance in units:
			if u.has_skill("G1-40"): saka += 1
			if u.card_data.card_name == "英战灵": heroes += 1
			for c: CardData in u.mounted_spirits:
				if c.card_name == "英战灵": heroes += 1
		for u: UnitInstance in units:
			var common := Vector2i.ZERO
			var camouflage := false
			var blade := false
			var claw := false
			var protected_by_wei := false
			if not muted:
				for mounted: UnitInstance in R.Members.instances(u):
					for entry: Dictionary in mounted.attached_enchantments:
						match entry.card.id:
							"SP-164": protected_by_wei = true
							"G1-19": camouflage = true
							"G1-37":
								blade = true
								common += Vector2i(2,2)
							"G1-73": claw = true

			if u.has_skill("G1-14"): common += Vector2i.ONE
			for i in u.mounted_spirits.size():
				if Groups.passenger(u,i).has_skill("G1-14"): common += Vector2i.ONE
			for i in range(-1,u.mounted_spirits.size()):
				var member := u if i < 0 else Groups.passenger(u,i)
				var c := member.card_data
				var bonus := common
				member.wei_protected = protected_by_wei
				if wei and preload("res://core/DiyWei.gd").wei_spirit(member): bonus += Vector2i(2,2)
				member.camouflaged = camouflage
				member.enchanted_piercing = blade
				member.enchanted_first = claw
				member.rock_defense = false
				member.enchanted_regeneration = 0
				bonus += preload("res://core/G2Angels.gd").bonus(s,member)
				member.tiger_immune = false
				if not muted:
					for entry: Dictionary in member.attached_enchantments:
						if entry.card.id == "G1-72":
							bonus.y += 2
							member.enchanted_regeneration += 2
						if entry.card.id == "G1-73": bonus.x += 2
				if c.card_type == SPIRIT:
					if lance and "飞马" in c.subtypes and member.allows_effect(p,lance,false,"automatic"):
						bonus += Vector2i.ONE
					if birds and "鸟" in c.subtypes: bonus.x += 1
					if rocks and "岩石" in c.subtypes and u.current_zone == R.DEF:
						member.rock_defense = true
						bonus.y += 1
					if "天启" in c.subtypes: bonus += 2*saka*Vector2i.ONE
				if member.has_skill("G1-34") and R.count(s,p,Enums.Element.EARTH,2,4): bonus += Vector2i(1,3)
				if member.has_skill("M10-42") and R.count(s,p,Enums.Element.EARTH,2,4): bonus.x += 5
				if member.has_skill("G1-35") and high_card(s,1-p):
					member.tiger_immune = true
					bonus += Vector2i(2,2)
				member.legion_bonus = legion(s,member)
				bonus += member.legion_bonus*Vector2i.ONE
				if member.has_skill("G1-48"): bonus += heroes*Vector2i.ONE
				member.double_attack = p == s.active_player_id and (member.has_skill("G1-30") or member.has_skill("G1-60"))
				bonus += preload("res://core/M23Effects.gd").aura(s,member)
				var was_alive := not member.is_destroyed()
				bonus += preload("res://core/M1Enchants.gd").aura(s,member,muted)
				bonus += preload("res://core/ValkyrieGuna.gd").bonus(s,member)
				bonus += preload("res://core/WingArmor.gd").bonus(s,member)
				if not member.can_receive_stat_modifiers(): bonus = Vector2i.ZERO
				apply_delta(member,bonus)
				# 801.1.b/d。仅标记本次自动修正刚降至零的成员，不能抢先吞掉战伤的破坏来源。
				if was_alive and member.is_destroyed(): member.set_meta("aura_lethal",true)

static func apply_delta(u: UnitInstance,bonus: Vector2i) -> void:
	var delta := bonus-u.early_bonus
	if delta == Vector2i.ZERO: return
	u.early_bonus = bonus
	u.current_ap += delta.x
	u.current_dp += delta.y
	u.max_dp += delta.y
