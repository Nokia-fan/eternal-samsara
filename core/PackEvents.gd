extends RefCounted
## 实卡对局的区域事件。事件在实际移动之后通知，各包只识别对应的印号与条件。
const Events := preload("res://core/EarlyEvents.gd")
const Magic := preload("res://core/FieldMagic.gd")
const Auras := preload("res://core/EarlyAuras.gd")
const M23 := preload("res://core/M23Effects.gd")

const G2 := preload("res://core/G2Effects.gd")

static func enter(s: GameState,u: UnitInstance,played: bool) -> void:
	if not s.print_mode or not u or u.face_down: return
	G2.on_entry(s,u)
	M23.on_enter(s,u,played)
	preload("res://core/M1Field.gd").entered(s,u)

static func used(s: GameState,p: int,c: CardData,total: int) -> void:
	if not s.print_mode or not c: return
	if Magic.is_spell(c): Events.on_spell(s,p,c,total)
	M23.on_use(s,p,c)

static func grave(s: GameState,p: int,c: CardData,zone: String,destroyed: bool,source: UnitInstance,enabled: bool) -> void:
	if not s.print_mode or not c or s.is_game_over: return
	s.refresh_print_effects()
	enabled = enabled and not M23.grave_muted(s)
	Events.on_grave(s,p,c,zone,destroyed,enabled)
	M23.on_grave(s,p,c,zone,destroyed,source,enabled)
	if zone in ["magic","arm"]: preload("res://core/M1Field.gd").sent(s,p,c)
	if enabled:
		preload("res://core/M1Effects.gd").on_grave(s,p,c,zone,destroyed,source)
		preload("res://core/RevisedContinuous.gd").sent_to_grave(s,p,c)
	if destroyed and enabled: preload("res://core/G2Enchants.gd").broken(s,p,c,zone)
	if destroyed: destroy(s,p,c,source,zone)

static func destroy(s: GameState,p: int,c: CardData,source: UnitInstance,zone: String) -> void:
	if zone == "magic": preload("res://core/M1Enchants.gd").destroyed(s,c)
	if zone == "magic": preload("res://core/M1Field.gd").broken(s,p,c)
	if zone not in ["stone","chain","field"]: Events.on_destroy(s,p,c)

static func stone(s: GameState,p: int,c: CardData,source_zone: String = "") -> void:
	if not s.print_mode or s.is_game_over: return
	Events.on_stone(s,p)
	M23.on_stone(s,p,c)
	preload("res://core/G2Famine.gd").stone(s,p,c,source_zone)

static func leave(s: GameState,u: UnitInstance,dest: Array,destroyed: bool,source: UnitInstance,controller: int,combat_destroyed: bool = false) -> void:
	if not s.print_mode or s.is_game_over: return
	var p := u.owner_id
	if controller < 0:
		if source: controller = source.owner_id
		else: controller = s.current_effect_controller
	var zone := destination(s,p,dest)
	if zone == "stone": return
	if u.card_data.id == "M7-44" and not preload("res://core/FantasyEvents.gd").triggers_blocked(s,u):
		if PrintDuel.Stones._count_trait(s.stones[p],"遗迹兽") >= 2:
			s.queue_card_event(p,u.card_data,_cavalry_protection)
	preload("res://core/HandPlacements.gd").on_leave(s,u,zone)
	if destroyed: preload("res://core/M1Dark.gd").destroyed(s,u,source)
	var muted := zone == "grave" and M23.grave_muted(s)
	Events.on_leave(s,u,destroyed,controller,muted)
	preload("res://core/RevisedSpirits.gd").departed(s,u,controller,combat_destroyed,muted)
	G2.on_leave(s,u,zone,destroyed,source,combat_destroyed,controller)
	M23.on_leave(s,u,zone,destroyed,controller,combat_destroyed)
	if zone == "grave":
		preload("res://core/M1Field.gd").sent(s,p,u.card_data)
		grave(s,u.true_owner(),u.card_data,"field",destroyed,source,not u.effects_suppressed_this_turn)
	elif destroyed:
		destroy(s,p,u.card_data,source,"field")

static func _cavalry_protection(s: GameState,event: Dictionary) -> Dictionary:
	return {"离场 · 防止玩家伤害":_prevent_cavalry_damage.bind(s,event.owner_id)}

static func _prevent_cavalry_damage(s: GameState,p: int) -> void:
	s.used["prevent_player_dmg%d" % p] = true

static func destination(s: GameState,p: int,dest: Array) -> String:
	if is_same(dest,s.hand[p]): return "hand"
	if is_same(dest,s.deck[p]): return "deck"
	if is_same(dest,s.stones[p]): return "stone"
	if is_same(dest,s.removed[p]): return "removed"
	if is_same(dest,s.extra_deck[p]): return "extra"
	return "grave"

## 802.4、600.3。基础卡非破坏地离场，结界一同移动，最终归各自拥有者。
static func detach(s: GameState,u: UnitInstance,dest: Array,destroyed: bool,top: bool = false,actor: int = -1,notify_leave: bool = true) -> void:
	var zone := destination(s,u.owner_id,dest)
	var entries := u.attached_enchantments.duplicate()
	u.attached_enchantments.clear()
	# 已离场的实例不再经过场上重算。场上解除结界和仍留场的乘员只重算差额。
	if u not in preload("res://core/M1Units.gd").all_units(s.boards[u.owner_id]):
		Auras.apply_delta(u,Vector2i.ZERO)
	for entry: Dictionary in entries:
		var c: CardData = entry.card
		var p: int = entry.owner_id
		if notify_leave: preload("res://core/JianxiaAdjustments.gd").magic_leaving(s,p,c,actor)
		_remove_bonus(u,entry)
		if destroyed or zone in ["grave","stone"]:
			s.send_magic_to_grave(p,c,false,destroyed or zone=="stone")
		elif zone in ["hand","deck"] and c.is_extra_deck:
			s.removed[p].append(c)
			s.queue_banish_trigger(p,c,"magic")
		elif zone == "hand": s.hand[p].append(c)
		elif zone == "removed":
			s.removed[p].append(c)
			s.queue_banish_trigger(p,c,"magic")
		elif zone == "deck":
			if top: s.deck[p].push_front(c)
			else: s.deck[p].append(c)
		else: s.send_magic_to_grave(p,c,false,false)
	s.refresh_print_effects()

static func _remove_bonus(u: UnitInstance,entry: Dictionary) -> void:
	var applied: Vector2i = entry.get("applied_bonus",Vector2i.ZERO)
	u.current_ap -= applied.x
	u.current_dp -= applied.y
	u.max_dp -= applied.y

## 804.6。战魂被替换时，所有结界都须对新基础卡重验。
static func inherit_enchants(s: GameState,u: UnitInstance,entries: Array[Dictionary]) -> void:
	for entry: Dictionary in entries:
		var c: CardData = entry.card
		var p: int = entry.owner_id
		var valid := true
		if c.id == "SP-164": valid = preload("res://core/DiyWei.gd").fits(p,c,u,entry.get("wei_alternate",false))
		elif c.id in Auras.ENCHANTS: valid = Auras.valid_host(p,c,u)
		elif PrintDuel.M1Spells.Enchants.handles(c): valid = PrintDuel.M1Spells.Enchants.valid_host(s,p,c,u)
		elif M23.is_enchant(c): valid = M23.enchant_fits(s,p,c,u)
		elif c.id in PrintDuel.Runes.ATTACHED: valid = PrintDuel.Runes.can_attach(s,p,c,u)
		if valid: u.attached_enchantments.append(entry)
		else:
			_remove_bonus(u,entry)
			# 804.6 飞马例。替换后失去结界条件，直接送墓。802.8 改为法力石时另按破坏。
			s.send_magic_to_grave(p,c,false,false)
	s.refresh_print_effects()
