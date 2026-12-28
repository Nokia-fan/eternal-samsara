extends RefCounted

## 公开对象用实例识别。结界乘员能单独成为对象，移走不连同基础卡。
const Units := preload("res://core/M1Units.gd")
const Magic := preload("res://core/FieldMagic.gd")
const SPIRIT := Enums.CardType.BATTLE_SPIRIT
const VEHICLE := Enums.CardType.VEHICLE

static func present(s: GameState, u: UnitInstance, allow_lethal: bool = false) -> bool:
	if not u or u.face_down or (not allow_lethal and u.is_destroyed()): return false
	for board: BoardState in s.boards:
		for host: UnitInstance in board.attack_slots + board.defense_slots:
			if not host or host.face_down or (not allow_lethal and host.is_destroyed()): continue
			if host == u or u in Units.instances(host): return true
	return false

static func label(s: GameState, p: int, u: UnitInstance) -> String:
	var name := Units.label(p,u)
	if " · 乘员" in name: return name
	for board: BoardState in s.boards:
		for host: UnitInstance in board.face_up_units():
			if host == u: return name
			var index := Units.instances(host).find(u)
			if index > 0: return "%s · 乘员%d" % [name,index]
	return name

static func units(s: GameState, p: int, source: CardData, side: int = -1, kind: int = SPIRIT) -> Array[UnitInstance]:
	var result: Array[UnitInstance] = []
	for owner: int in [1-p,p]:
		if side >= 0 and side != owner: continue
		for u: UnitInstance in Units.all_units(s.boards[owner]):
			if u.is_destroyed() or (kind >= 0 and u.card_data.card_type != kind): continue
			if Units.targetable(s,p,source,u): result.append(u)
	return result

static func destroy(s: GameState, p: int, card: CardData, u: UnitInstance, source: UnitInstance = null) -> bool:
	if not present(s,u) or not Units.targetable(s,p,card,u): return false
	return Units.leave(s,u,s.graveyard[u.owner_id],source,true)

static func special(s: GameState, p: int, card: CardData, u: UnitInstance, amount: int, source: UnitInstance = null) -> int:
	if amount <= 0 or not present(s,u) or not Units.targetable(s,p,card,u): return 0
	if s.boards[u.owner_id].prevents_special_damage(u): return 0
	var hit := DamageResolver.hit(s,u,amount,source,false,true)
	if DamageResolver.apply_hit(s,u,hit,source):
		Units.leave(s,u,s.graveyard[u.owner_id],source,true)
	return hit.received_by(u)

static func player_damage(s: GameState, p: int, target: int, amount: int, source: UnitInstance = null) -> void:
	if s.player_immune_to(target,p): return
	var hit := DamageResolver.hit(s,target,amount,source,false,true)
	DamageResolver.apply_hit(s,target,hit,source)

## 400.2、404.2。场上费用检查包含乘员和结界。法力石不保留本来的费用。
static func expensive(s: GameState, p: int, minimum: int) -> bool:
	for u: UnitInstance in Units.all_units(s.boards[p]):
		if u.field_total_cost() >= minimum: return true
		for arm: Dictionary in u.attached_arms:
			if arm.card.total_cost >= minimum: return true
	for c: CardData in s.boards[p].magic_slots:
		if c and c.total_cost >= minimum: return true
	for magic: Dictionary in Magic.entries(s,p,false):
		if magic.zone == "enchant" and magic.card.total_cost >= minimum: return true
	var formation := s.boards[p].formation_slot
	if formation and formation.total_cost >= minimum: return true
	return false

static func destroy_field(s: GameState, p: int, u: UnitInstance, sides: Array, title: String) -> Dictionary:
	return preload("res://core/M23Field.gd").options(s,p,u.card_data,sides,title,
			_destroy_one.bind(s,p,u),"field",-1,false)

static func _destroy_one(entry: Dictionary, s: GameState, p: int, source: UnitInstance) -> void:
	var q: int = entry.side
	match entry.kind:
		"unit": destroy(s,p,source.card_data,entry.unit.current_target(),source)
		"magic": Magic.destroy_target(s,q,entry.item,p,source.card_data)
		"stone": preload("res://core/PrintStones.gd")._destroy(s,q,entry.serial)
		"formation": preload("res://core/Formations.gd").move_by_effect(s,q,p,true)
		"arm":
			var host: UnitInstance = entry.unit.current_target()
			if preload("res://core/M23Field.gd").remove_arm(s,host,entry.arm,[]):
				preload("res://core/PrintArms.gd").leave(s,host,entry.card,source,entry.arm.get("owner_id",q),true)
	s.refresh_print_effects()

static func no() -> void:
	pass
