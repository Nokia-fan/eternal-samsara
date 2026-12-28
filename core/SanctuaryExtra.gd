extends RefCounted

const Command := preload("res://core/StoneRules.gd").Command
const LIGHT := Enums.Element.LIGHT
const DARK := Enums.Element.DARK
const REQUIREMENTS := {
	"SP-116": Vector2i(4, 0),
	"SP-78": Vector2i(3, 3),
	"M9-94": Vector2i(4, 2),
	"M14-74": Vector2i(3, 0),
}

static func handles(card: CardData) -> bool:
	return card != null and REQUIREMENTS.has(card.id)

static func _can_place(s: GameState, p: int, card: CardData) -> bool:
	if not handles(card) or not s.has_priority(p) or card not in s.extra_deck[p]:
		return false
	var board := s.boards[p]
	if board.sea_replaces_magic or not board.sanctuary_available() or not s.can_enter_from(p,card,"extra"):
		return false
	var minimum: Vector2i = REQUIREMENTS[card.id]
	var element := DARK if card.id == "SP-78" else LIGHT
	return s.mana_count(p) >= minimum.x and s.mana_count(p,element) >= minimum.y

static func options(s: GameState, p: int, card: CardData) -> Dictionary:
	var choices := {}
	if not _can_place(s,p,card):
		return choices
	for slot in s.boards[p].magic_destinations():
		var label := "规则 · %s · 放置进魔法区%d" % [card.card_name, slot+1]
		choices[label] = Command.new(_place.bind(s,p,card,slot,s.current_turn)).as_callable()
	return choices

static func _place(s: GameState, p: int, card: CardData, slot: int, turn: int) -> void:
	if s.current_turn != turn or not _can_place(s,p,card):
		return
	if not s.boards[p].place_magic(card,slot):
		return
	s.extra_deck[p].erase(card)
	s.rule_action_resolved(p)
	s.refresh_print_effects()
