# 全量导入卡牌原子效果编译覆盖报告

由 `tools/compile_card_effects.py` 自动生成。专用规则表示相关效果已从通用编译器分流，不代表整张牌已通过全部裁定。

- 生成文件：`data/cards/compiled_effects.json`（含 **3277** 张有结构化规则的卡牌，原始 `457,951` B，gzip -9 `37,696` B）

## 按数据来源汇总

| 来源 | 总卡数 | 复刻复用 | 已编译原子规则 | 专用规则 | 纯关键词/白板 | 持续/结界光环 | 待人工精修特殊效果 |
|---|---:|---:|---:|---:|---:|---:|---:|
| `prints_m8` | 100 | 0 | 67 | 20 | 9 | 4 | 0 |
| `g1g2` | 339 | 72 | 219 | 12 | 20 | 16 | 0 |
| `m_series` | 1172 | 135 | 733 | 75 | 100 | 124 | 5 |
| `precons` | 621 | 115 | 352 | 12 | 96 | 41 | 5 |
| `classic` | 1405 | 179 | 931 | 22 | 118 | 153 | 2 |
| `s4_s7_gt` | 143 | 134 | 8 | 0 | 0 | 0 | 1 |
| `catalog` | 169 | 0 | 49 | 2 | 94 | 8 | 16 |

## 原子操作分布

| 操作 | 次数 |
|---|---:|
| `DRAW` | 423 |
| `BUFF_SELF` | 386 |
| `SEARCH_DECK` | 322 |
| `DESTROY_UNIT` | 267 |
| `SUMMON_FROM_HAND` | 231 |
| `REVIVE_GRAVE` | 221 |
| `BUFF_UNIT` | 203 |
| `DAMAGE_UNIT` | 196 |
| `DAMAGE_PLAYER` | 188 |
| `BANISH_UNIT` | 168 |
| `BANISH_GRAVE` | 158 |
| `DESTROY_MAGIC` | 140 |
| `RECOVER_GRAVE` | 135 |
| `PREVENT_UNIT_DMG` | 121 |
| `BOUNCE_TO_DECK_BOTTOM` | 99 |
| `HEAL_PLAYER` | 93 |
| `MOVE_ZONE` | 89 |
| `BUFF_ALL_ALLIES` | 88 |
| `BOUNCE_UNIT` | 87 |
| `DESTROY_SELF` | 84 |
| `TOP_TO_MANA` | 82 |
| `BANISH_SELF` | 67 |
| `MANA_TO_BOARD` | 61 |
| `GRANT_KEYWORD` | 60 |
| `BOUNCE_SELF` | 48 |
| `PREVENT_PLAYER_DMG` | 44 |
| `MILL_TOP` | 37 |
| `SPAWN_TOKEN` | 37 |
| `DISCARD_HAND` | 30 |
| `SILENCE_UNIT` | 24 |
| `DRAW_BOTTOM` | 24 |
| `DAMAGE_ALL_ENEMY_UNITS` | 22 |
| `DAMAGE_ALL_UNITS` | 22 |
| `DAMAGE_UNIT_OR_PLAYER` | 19 |
| `DESTROY_ALL_ENEMY_UNITS` | 19 |
| `MANA_TO_HAND` | 10 |
| `PEEK_HAND` | 9 |
| `CLEAR_MODIFIERS` | 9 |
| `UNLIMITED_COPIES` | 9 |
| `DESTROY_FORMATION` | 6 |
| `UNIT_TO_MANA` | 6 |
| `BOUNCE_ALL_ENEMY_UNITS` | 6 |
| `BUFF_ALL_UNITS` | 6 |
| `SPECIAL_WIN_RULE` | 3 |
| `HEAL_UNIT` | 1 |
| `DAMAGE_UNIT_BY_ALLY_AP` | 1 |
| `SET_ELEMENT` | 1 |
| `BOUNCE_MAGIC_TO_BOTTOM` | 1 |

## 触发时机分布

| 时机 | 规则条数 |
|---|---:|
| `CONTINUOUS` | 3009 |
| `ACTIVATE` | 763 |
| `TRIGGER` | 746 |
| `ON_ENTER` | 424 |
| `SPELL` | 424 |
| `ON_LEAVE` | 341 |
| `ENCHANT` | 189 |
| `ON_COMBAT_DMG` | 93 |
| `STONE_RULE` | 45 |
| `ON_BATTLE_KILL` | 40 |
| `STONE_ACTIVATE` | 38 |
| `STONE_ENTER` | 32 |
| `HAND_DISCARD` | 28 |
| `STONE_EVENT` | 27 |
| `ON_DAMAGED` | 26 |
| `ON_ATTACK` | 14 |
| `STONE_PASSIVE` | 4 |

## G1 / G2 / M1–M14 明细

| 系列 | 总数 | 复刻 | 已编译 | 专用规则 | 关键词/白板 | 持续/光环 | 待精修 |
|---|---:|---:|---:|---:|---:|---:|---:|
| `G1` | 84 | 1 | 71 | 5 | 3 | 4 | 0 |
| `G2` | 255 | 71 | 148 | 7 | 17 | 12 | 0 |
| `M1` | 3 | 2 | 0 | 0 | 0 | 1 | 0 |
| `M2` | 116 | 68 | 37 | 2 | 6 | 3 | 0 |
| `M3` | 120 | 58 | 41 | 1 | 17 | 3 | 0 |
| `M4` | 103 | 1 | 74 | 0 | 14 | 13 | 1 |
| `M5` | 116 | 1 | 85 | 0 | 15 | 15 | 0 |
| `M6` | 102 | 0 | 75 | 1 | 15 | 11 | 0 |
| `M7` | 90 | 2 | 73 | 0 | 4 | 11 | 0 |
| `M8` | 100 | 0 | 67 | 20 | 9 | 4 | 0 |
| `M9` | 99 | 2 | 63 | 22 | 4 | 7 | 1 |
| `M10` | 101 | 1 | 58 | 12 | 5 | 24 | 1 |
| `M11` | 83 | 0 | 50 | 14 | 8 | 11 | 0 |
| `M12` | 84 | 0 | 58 | 9 | 5 | 11 | 1 |
| `M13` | 78 | 0 | 55 | 12 | 5 | 6 | 0 |
| `M14` | 78 | 0 | 64 | 2 | 3 | 8 | 1 |
