extends RefCounted

## 800.6、102.2。雷迪克禁止对方玩家受到神圣伤害，区别于「防止」。
## 已核对的单一神圣伤害来源。复合伤害（如 S11-D01）由具体效果传 divine。
const SOURCES := [
	"M1-67","M1-72","M1-145","M8-67","G1-43","G1-46","G2-105","G2-118","G2-125","G2-126","G2-127",
	"G2-212","G2-215","G2-257","M2-49","M2-53","M2-54","M2-56","M2-95","M2-96","M3-114","M3-115",
	"M4-16","M4-17","M6-20","M9-13","M11-48","M11-74","M12-37","M12-73","M12-75",
	"S8-69","S8-71","S8-71v1","S8-91","ST2-26","AS-05","AS-100","AS-34","AS-66","DF-54",
	"DF-58","FH-64","FH-69","GG-02","KS-113","P1-101","PN-01","PN-11","QX-38","QX-91",
	"QX-96","QX-97","SP-14","SP-25","SP-63","WD-105","WD-32","WD-96"
]

static func identify(s: GameState, source: UnitInstance = null) -> bool:
	if source and source.card_data: return source.card_data.id in SOURCES
	if not s.effect_chain.is_resolving: return false
	var c := s.effect_chain.current_card
	return c != null and c.id in SOURCES

static func forbidden(s: GameState, player: int) -> bool:
	if not s.print_mode: return false
	# 209.5.b–c。雷迪克的规则未限在场，且此战魂不能失去效果。成为法力石则按 404.2 停用。
	for c: CardData in s.graveyard[1-player]:
		if c and c.id == "G2-73": return true
	for guardian: UnitInstance in preload("res://core/M1Units.gd").all_units(s.boards[1-player]):
		if guardian.has_skill("G2-73"): return true
	return false
