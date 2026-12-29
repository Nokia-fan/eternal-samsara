extends RefCounted
## 按可见范围重建 JSON。禁止复制整份状态、选项字典、日志或资源对象。
const Damage := preload("res://core/FantasyDamage.gd")
const ELEMENTS := ["火", "水", "风", "地", "光", "暗", "无"]
const TYPES := ["战魂", "载具", "魔法", "持续魔法", "阵型", "法力石"]

static func card(c: CardData) -> Dictionary:
	if c == null: return {}
	var cost := ""
	var generic := c.total_cost
	for element: int in c.element_cost:
		if element != Enums.Element.NEUTRAL:
			cost += ELEMENTS[element] + str(c.element_cost[element])
			generic -= int(c.element_cost[element])
	if generic > 0: cost += "无" + str(generic)
	var visible := {"id": c.id, "name": c.card_name, "kind": TYPES[c.card_type],
		"hasArt": c.art_source != "archive" or c.has_archive_art,
		"color": ELEMENTS[c.primary_element], "cost": cost if cost else str(c.total_cost),
		"effect": c.effect_text, "ap": c.attack_power, "dp": c.defense_power}
	var credit := CardDatabase.diy_credit(c)
	if not credit.is_empty():
		visible.diyCredit = credit
	return visible

static func cards(source: Array) -> Array:
	var result := []
	for c: CardData in source:
		result.append(card(c))
	return result

static func _units(s: GameState, row: Array, own: bool) -> Array:
	var visible := []
	for u: UnitInstance in row:
		if not u:
			visible.append({})
		elif u.face_down and not own:
			visible.append({"covered": true})
		else:
			var item := card(u.card_data)
			item.covered = u.face_down
			if not u.face_down:
				var stats := Damage.combat_stats(s, u)
				item.ap = stats.x
				item.dp = stats.y
				item.tapped = u.has_attacked_this_turn
				item.frozen = u.is_frozen
				item.riders = cards(u.mounted_spirits)
				item.arms = []
				for attachment: Dictionary in u.attached_arms:
					if attachment.get("card"): item.arms.append(card(attachment.card))
				if not u.attached_enchantments.is_empty():
					item.enchantments = []
					for entry: Dictionary in u.attached_enchantments:
						item.enchantments.append(card(entry.card))
			visible.append(item)
	return visible

static func side(s: GameState, owner: int, viewer: int) -> Dictionary:
	var own := owner == viewer
	var b := s.boards[owner]
	var visible := {
		"hp": s.player_hp[owner], "deck": s.deck[owner].size(),
		"handCount": s.hand[owner].size(), "extraCount": s.extra_deck[owner].size(),
		"attack": _units(s, b.attack_slots, own), "defense": _units(s, b.defense_slots, own),
		"mana": s.available_mana(owner).filter(func(e: int) -> bool: return e >= 0), "magic": cards(b.magic_slots),
		"formation": card(b.formation_slot), "graveyard": cards(s.graveyard[owner]),
		"removed": cards(s.removed[owner]), "sea": s.destiny_sea[owner].size(),
		"seaActive": s.destiny_sea_active[owner]
	}
	if own:
		visible.hand = cards(s.hand[owner])
		visible.extra = cards(s.extra_deck[owner])
		visible.stones = cards(s.stones[owner])
	return visible

static func chain(s: GameState) -> Array:
	var result := []
	for entry: Dictionary in s.effect_chain.items:
		var title := "充能"
		if entry.source_zone not in ["hand_stone", "extra_stone"]:
			title = "盖放卡牌" if entry.face_down else EffectChain.public_name(entry.card, entry.label)
		result.append({"seat": entry.controller, "name": title})
	return result
