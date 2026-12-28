extends RefCounted

## 206.5.h、302.3。每次读取效果都按当前战区重新计算。
## 载具上的战魂、武装也在战区，但一张兼有两种特征的卡仍只计一次。
const Rules := preload("res://core/M23Effects.gd")
const Groups := preload("res://core/VehicleGroups.gd")
const Act := preload("res://core/ActivatedEffect.gd")
const A := preload("res://core/M23Actions.gd")
const SPIRIT := Enums.CardType.BATTLE_SPIRIT
const VEHICLE := Enums.CardType.VEHICLE
const WATER := Enums.Element.WATER

static func handles(c: CardData) -> bool:
	return Rules.sid(c) in ["M2-114","M2-115","M2-116","M3-111"]

static func _armored(c: CardData) -> bool:
	return c.card_type == SPIRIT and ("铠战士" in c.subtypes or "骑兵" in c.subtypes)

static func _match(c: CardData,key: String) -> bool:
	match key:
		"M2-114": return A.spirit(c,"歌手")
		"M2-115": return "海盗" in c.subtypes
		"M3-111": return _armored(c)
	return false

static func count(board: BoardState,key: String) -> int:
	var n := 0
	for host: UnitInstance in board.face_up_units():
		if key == "M2-116":
			if host.card_data.card_type == VEHICLE and host.has_element(WATER) and host.card_data.total_cost >= 5: n += 1
			continue
		for c: CardData in Groups.members(host):
			if _match(c,key): n += 1
		for entry: Dictionary in host.attached_arms:
			if _match(entry.card,key): n += 1
		if key == "M2-115":
			for entry: Dictionary in host.attached_enchantments:
				if _match(entry.card,key): n += 1
	return n

static func eligible(s: GameState,p: int,c: CardData) -> bool:
	var key := Rules.sid(c)
	return handles(c) and count(s.boards[p],key) >= (3 if key == "M2-115" else 2)

static func active(s: GameState,p: int,key: String) -> bool:
	var c := s.boards[p].formation_slot
	return Rules.sid(c) == key and eligible(s,p,c)

static func update_riders(board: BoardState) -> void:
	var immune := Rules.sid(board.formation_slot) == "M2-116" and count(board,"M2-116") >= 2
	for host: UnitInstance in board.face_up_units():
		for i in host.mounted_spirits.size():
			Groups.passenger(host,i).formation_enemy_spirit_immunity = immune and host.card_data.card_type == VEHICLE

static func magic_immune(board: BoardState,unit: UnitInstance,spell: CardData) -> bool:
	if Rules.sid(board.formation_slot) != "M3-111" or not spell or not A.spell(spell): return false
	if not unit or not _armored(unit.card_data) or spell.variable_cost: return false
	var x := count(board,"M3-111")
	return x >= 2 and spell.total_cost <= x

static func activation_options(s: GameState,p: int,c: CardData) -> Dictionary:
	if s.active_player_id != p or s.boards[p].formation_slot != c or not active(s,p,"M2-115"): return {}
	var serial := s.boards[p].formation_generation
	var key := "阵型补给:%d:%d" % [p,serial]
	var valid := func() -> bool:
		return s.active_player_id == p and s.boards[p].formation_generation == serial and active(s,p,"M2-115")
	return Act.wrap(s,p,key,{"起动 · 抽一张再舍弃一张":_supply.bind(s,p)},2,valid)

static func _supply(s: GameState,p: int) -> Dictionary:
	return s.draw_then(p,1,A.discard.bind(s,p))
