extends RefCounted

const Magic := preload("res://core/FieldMagic.gd")
const Enchants := preload("res://core/M23Enchants.gd")
const Effects := preload("res://core/CardEffectRuntime.gd")
const Actions := preload("res://core/M23Actions.gd")
const Early := preload("res://core/EarlyAuras.gd")
const Galaxy := preload("res://core/GalaxyExtra.gd")

static func handles(card: CardData) -> bool:
	return card != null and card.id == "M4-53"

static func options(s: GameState, source: UnitInstance) -> Dictionary:
	var p := source.owner_id
	var out := {}
	for index in s.graveyard[p].size():
		var spell: CardData = s.graveyard[p][index]
		if not Magic.is_spell(spell) or not spell.is_enchant or "结界" not in spell.subtypes: continue
		for side in [p,1-p]:
			for host: UnitInstance in s.boards[side].face_up_units(true):
				if not _legal(s,p,source.card_data,spell,host): continue
				var label := "墓地%d · %s · 结界于%s" % [index+1,spell.card_name,Actions.place_label(p,host,s)]
				out[label] = _attach.bind(s,p,source.card_data,spell,host,index)
	return Actions.once(Actions.optional(out,"保留墓地结界"))

static func _native(spell: CardData) -> bool:
	return PrintDuel.M1Spells.Enchants.handles(spell) or Enchants.R.is_enchant(spell) \
		or spell.id in Early.ENCHANTS or spell.id in PrintDuel.Runes.ATTACHED \
		or spell.id in ["S7-123","S7-124","SP-164"]

static func _legal(s: GameState, p: int, source: CardData, spell: CardData, host: UnitInstance) -> bool:
	if not host or host.card_data.card_type != Enums.CardType.BATTLE_SPIRIT or host.current_ap != 0: return false
	var board := s.boards[host.owner_id]
	if host not in board.face_up_units() or not host.allows_effect(p,source,false,"trigger"): return false
	if not host.allows_enchant(p,spell) or (host.owner_id != p and board.immune_to_opponent_magic_effects(host,spell)): return false
	if not s.can_move_grave(p,spell,"field",p) or not Galaxy.can_enter(s,p,spell) or not Enchants.available(s,p,spell): return false
	if spell.is_sanctuary and not s.boards[p].sanctuary_available(): return false
	if not spell.unique_group.is_empty() and s.boards[p].has_card_name_containing(spell.unique_group,true): return false
	if _native(spell): return Enchants.fits(s,p,spell,host)
	return host.owner_id in Effects._host_sides(p,spell) and Effects.enchant_host_matches(spell,host)

static func _attach(s: GameState, p: int, source: CardData, spell: CardData, chosen: UnitInstance, index: int) -> void:
	var host := chosen.current_target()
	if index >= s.graveyard[p].size() or s.graveyard[p][index] != spell: return
	if not _legal(s,p,source,spell,host): return
	if _native(spell):
		s.graveyard[p].remove_at(index)
		Enchants.attach(s,p,spell,host)
		return
	# 通用结界复用普通入场的属性和状态登记。
	Effects._execute_enchant(s,p,spell,host,Effects._enchant_stat_bonus(spell),true,index)
