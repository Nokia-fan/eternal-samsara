class_name DuelRules
extends RefCounted

## 沿用设置文件中已有的三个标识。自由法力是独立练习选项。
const CLASSIC := "standard"
const MODERN := "extra_stone"
const PRACTICE := "free_mana"
const MODES: Array[String] = [CLASSIC,MODERN,PRACTICE]

var mode: String
var title: String
var opening_count: int
var first_draw: bool
var hand_limit: int
var mana_source: String

func _init(id: String = CLASSIC) -> void:
	mode = id if id in MODES else CLASSIC
	first_draw = mode == MODERN
	opening_count = 7 if mode == CLASSIC else 5
	hand_limit = 7 if mode == CLASSIC else 8
	match mode:
		MODERN:
			title = "新规则"
			mana_source = "手牌或额外卡组中的法力石"
		PRACTICE:
			title = "自由练习"
			mana_source = "手牌或自选属性"
		_:
			title = "旧规则"
			mana_source = "仅手牌"

func summary() -> String:
	var draw := "抽 1 张" if first_draw else "不抽牌"
	return "起手 %d 张 · 先手首回合%s · 手牌上限 %d 张" % [opening_count,draw,hand_limit]

## 旧设置中的明确起手偏好决定整套实卡规则，保留独立的自由练习。
static func from_settings(saved_mode: String, old_count: Variant = 0) -> String:
	if saved_mode == PRACTICE: return PRACTICE
	if old_count is int and old_count in [5,7]: return MODERN if old_count == 5 else CLASSIC
	return MODERN if saved_mode == MODERN else CLASSIC
