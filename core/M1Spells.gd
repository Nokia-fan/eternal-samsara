extends RefCounted

## M1 和已经核对的复刻卡。按钮、瞬间响应、AI 与模拟均从同一入口取得合法选择。
const Units := preload("res://core/M1Units.gd")
const Enchants := preload("res://core/M1Enchants.gd")
const Quick := preload("res://core/M1Quick.gd")
const Ground := preload("res://core/M1Ground.gd")
const Summon := preload("res://core/M1Summon.gd")
const Glass := preload("res://core/M1Glass.gd")
const Order := preload("res://core/M1Order.gd")
const Field := preload("res://core/M1Field.gd")
const CONTINUOUS := ["M1-104"] + Field.IDS

static func handles(c: CardData) -> bool:
	if not c: return false
	var key := Units.key(c)
	return Enchants.handles(c) or Quick.handles(c) or key in CONTINUOUS or key in Ground.IDS or key in Summon.IDS or key in Glass.IDS or key in Order.IDS

static func choices(s: GameState,p: int,c: CardData,preferred: UnitInstance = null) -> Dictionary:
	if not PrintDuel.Spells.legal(s,p,c): return {}
	if Quick.handles(c): return Quick.choices(s,p,c,preferred)
	if Units.key(c) in Ground.IDS: return Ground.choices(s,p,c,preferred)
	if Units.key(c) in Summon.IDS: return Summon.choices(s,p,c,preferred)
	if Units.key(c) in Glass.IDS: return Glass.choices(s,p,c)
	if Units.key(c) in Order.IDS: return Order.choices(s,p,c,preferred)
	if Enchants.handles(c): return preload("res://core/M23Enchants.gd").choices(s,p,c,preferred)
	if Units.key(c) in CONTINUOUS: return PrintDuel.M23Spells.continuous(s,p,c)
	return {}

## 305.2。强制的结算中选项承接同一张魔法的来源。最后一项完成后才送墓。
static func cast(s: GameState,p: int,c: CardData,action: Callable) -> Dictionary:
	if not PrintDuel.Spells.legal(s,p,c): return {}
	s.consume_play_source(p,c)
	return s.with_effect_scope("spell",p,_finish.bind(s,p,c,action),true,c)

static func _finish(s: GameState,p: int,c: CardData,action: Callable) -> Dictionary:
	return PrintDuel.Spells.Draw._finish(s,p,c,PrintDuel.resolve(action))
