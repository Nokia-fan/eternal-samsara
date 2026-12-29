"""用 Godot 4.7 运行效果核查，或读取同一版本的日志，生成可离线筛选的 HTML。"""

import argparse
import json
import re
import subprocess
import sys
from collections import Counter, defaultdict
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SCRIPTS = {
    "audit_card_inventory": "EW_END",
    "audit_effect_cases": "CASES",
    "audit_activation_menus": "MENUS",
    "audit_search_visibility": "SEARCH",
    "audit_random_duels": "DUELS",
}
SUPPLEMENTS = {
    "test_armor_magic": ("ARMOR MAGIC", "L033", 12, {"ST2-30"}),
    "test_er_diabiel": ("DIABIEL_ER", "L275", 9, {"AS-106", "S12-C06"}),
}
TAGS = {
    "起动": {"ACTIVATE", "HAND_DISCARD", "STONE_ACTIVATE"},
    "触发": {"TRIGGER", "ON_ENTER", "ON_LEAVE", "ON_BATTLE_KILL", "ON_DAMAGED",
           "ON_COMBAT_DMG", "ON_ATTACK", "STONE_ENTER", "STONE_EVENT"},
    "自动": {"CONTINUOUS", "STONE_PASSIVE"},
    "规则": {"STONE_RULE"},
    "使用": {"SPELL", "ENCHANT"},
}
# 仅就固定用例说明验证范围。结果来自日志，历史记录单列。
SCOPES = {
    "L023": "使用于吉进场，分别仅有暗属性和光属性战魂可检索，只有暗属性应送墓。",
    "L071": "潜地响应，甲系应变石，回合末回手并抽一张。非甲系为反例。",
    "L079": "己方三张鸟战魂应能从额外使用阵型，两张时不应出现选项。",
    "L085": "水属性章鱼先知应回到牌库顶，结界应移出，敌方神眷骑士应留场。",
    "L095": "只核支付门槛。三张石不足，四张应通过。",
    "L105": "主动和响应时，敌方二费或三费战魂应回手，四费不能选。",
    "L113": "仅验证组牌。三、四、五十张可通过，五十一张应超出调整表的军团上限。",
    "L121": "小妖精在场时检查瞬间，作石时检查手牌替换。撤去小妖精作对照。",
    "L143": "三火且任一方场上有火属性战魂，应有手牌规则放置入口。",
    "L149": "WD-80 只令敌方魔法回顶。ST2-42 按原卡可选双方场上魔法。S7 印号待核。",
    "L201": "二费和三费敌方战魂应回底，四费不能选。分别测试主动与响应。",
    "L237": "龙人凭依只可结界己方银鬃战魂。达尔文德为正例，神眷骑士为反例。",
    "L255": "另有四费变形师 M8-11 时应出现手牌规则放置入口。",
    "L316": "仅核运行时卡文。两处回手都应为规则式。",
    "L329": "特征应含元素。墓地有两风一光的元素魔法时检查额外放置选项。",
    "L349": "应保护我方战魂并保留敌方战魂。",
    "L367": "只核瞬间、场上唯一和持续入场。英灵送墓的回手另见手牌与阵型回归。",
    "L375": "烈日火炎在场时，飞翔战魂应受防守区拦截。",
    "L383": "两张非地属性星期战魂都在墓地，尝试连续选取两张。",
    "L395": "未对玩家造成伤害时检查场上回底规则入口。",
    "L404": "另一张童话战魂在场时，不应被对手的普通魔法或战魂效果指定。",
    "L437": "M2-15、G2-54 搭载海盗后起动，对爆锤力士造成三点伤害。四费 GT-30 奋进号是异名卡，只验不继承该起动。",
    "L447": "四张法力石中只有一地时不加攻，两地时应增加五点。",
    "L465": "检查灵石标记和同名卡进场时的墓地选项。",
    "L469": "独立在场，治疗玩家两点后剑应留场。",
    "L505": "独立在场，第一条起动造成两点伤害后弓应留场。",
    "L514": "核名称、场上唯一及场上有队友和墓地有两张卡时的起动入口。",
    "L523": "两张四费水属性战魂应能使用阵型，仅一张时不能使用。",
    "L533": "结界机械后，满足一水时组群应保留效果并防止飞翔战魂的对玩家战斗伤害。",
    "L556": "非战斗时不应有返回战斗中战魂的起动。",
    "L560": "恶梦骑士在场时检查手牌规则放置选项。",
    "L565": "学院施放后应留场，火云萨满尚未起动时对手应保持三十点生命。",
    "L572": "分别给己方水战魂和水载具，检查能否主动使用和响应。",
    "L357": "圣域持有者在双空时应于抽牌前获胜。对照留一张卡或移除圣域。",
    "L063": "战魂应先变为法力石，回合末回手并抽一张。比较手牌、防守区和牌库。",
    "L578": "己方行动阶段应能作为魔法破坏防守区战魂，对方回合不能响应。空卡文另核原始资料。",
    "L001": "两张敌方战魂应使吕布本回合得到 +6/+6。本项仅核增幅。",
    "L283": "双方各两张战魂。应双方各送墓两张，对手失去 12 点生命。",
    "L542": "起始七石，应仍为七石、虚华置石、原石回手、牌库余九张。",
    "L599": "G1-70 封手时不能从手牌下石。能从额外下已携带的石，只扣一张，不能再下。",
    "L551": "分别给一水、两水、两水一风。只有最后一种满足两水一无。",
    "L457": "只核费用。三火和两火两风不足，四火应通过。",
    "L595": "三火和两火两风不足，四火应通过。",
    "L243": "尝试以两张女武神及一张无关战魂变幻。费用资料仍需复核。",
    "L245": "尝试以两张女武神及一张无关战魂变幻。费用资料仍需复核。",
    "L247": "用两张名称含女武神的目标与一张无关目标分别测试变幻。",
    "MENUS": "行动阶段，己方正面战魂在场，对方攻、防区各一张战魂。核对规则、双席联机和本地详情按钮。",
    "SEARCH": "核对选牌、手牌与牌库、对手和旁观者视图、单机和人机记录。记录可见只代表能识别牌名或编号。",
}


CLOSING_SCOPES = {
    "L043": "按印号分开。均核有龙手牌放置。ST3-27 检查起动选项、是否起动、是否移出自己、敌方战魂是否安全。G1-70 检查起动、自毁、封手。",
    "L053": "我方计、非计和对方计送墓。再看造成四点战斗伤害后能否回复四点。",
    "L133": "己方计送墓应可舍弃对方卡组顶两张。另核灵石的发动阶段和可选载具。",
    "L157": "己方和对方效果分别破坏整组或单独乘员。记录选项、乘员是否回手、是否入墓。",
    "L183": "法力区有零至两张遗迹兽。离场后受到三点伤害，只有两张时应维持三十点生命。",
    "L267": "检视顶十张。己方石数更少时最多取四张，否则最多两张。",
    "L294": "七费换暗属性数量，核候选数、移出数和魔法免疫。另用潘恩赋予二次攻击，记录是否触发、累计移出数及对方生命。",
    "L304": "腰带作石，对方战魂或载具攻击。记录两次战斗窗口的选项、移出数和已完成攻击次数。只测展示入口。",
    "L326": "法里顿进场，第一次应可放置法典并取三石，已有同名法典时不再发动。",
    "L341": "战魂效果舍弃卡组顶两张，比较奇偶攻击力。记录攻击力、是否舍弃、选项及是否回底。",
    "L417": "普通合法卡组加入该卡，依次检查主卡组拒绝、额外卡组允许。",
    "L421": "带齐所需特征，依次检查主卡组拒绝、额外卡组允许。",
    "L425": "响应后神眷骑士应为零攻二防。结界离场时比较一暗和两暗的回收选项。",
    "L477": "核起动破坏后能否免疫对方战魂效果，同时允许对方魔法。",
    "L483": "法里顿从战区入墓或从墓地移出，两种情况下都应能结界对方战魂。",
    "L487": "作灵石及作为被攻击的战魂，记录选项、伤害、是否入墓、是否移出。应造成两点并移出地雷。",
    "L495": "人类与非人类战魂的指定资格。另核手牌在交战时的一火和两火规则入口。",
    "L582": "分别用己方计、己方非计、对方计送墓。仅第一种移出对方卡组顶五张。",
    "L601": "群雄逐鹿两个印号都应在置石后回手并抽牌。暗影魔龙另按 L043 分开核验。",
    "L605": "依次检查主卡组拒绝、额外卡组允许。",
    "L609": "二攻、三攻替换，检查回手、继承攻击记录和再次替换选项。",
    "L615": "瞬间移出锐刺或爆锤力士，回合末放回防守区第二格，检查是否产生额外触发。",
}


def review_notes(path):
    """只记录现象或卡表缺口，不给未定版本打通过或失败标签。"""
    notes = defaultdict(list)
    counts = Counter()
    for line in path.read_text(encoding="utf-8").splitlines():
        if line.startswith("REVIEW "):
            _, key, seat, note = line.split(" ", 3)
            notes[key].append(f"{seat} · {note}")
            counts[key, seat] += 1
    expected = Counter((key, "目录") for key in ("L033", "L165", "L239", "L391"))
    for key in ("L171", "L191", "L275", "L312"):
        for seat in ("P0", "P1"):
            expected[key, seat] = 2 if key == "L275" else 1
    if counts != expected:
        raise ValueError(f"{path} 待核观察记录不完整")
    return {key: "\n".join(lines) for key, lines in notes.items()}


def read_log(folder, godot, key, marker):
    path = folder / (key + ".log")
    code = None
    if godot:
        path.parent.mkdir(parents=True, exist_ok=True)
        print("运行", key, flush=True)
        script_dir = "tests" if key.startswith("test_") else "tools"
        with path.open("wb") as out:
            code = subprocess.run([godot, "--headless", "--path", str(ROOT),
                                   "-s", f"res://{script_dir}/{key}.gd"],
                                  stdout=out, stderr=subprocess.STDOUT, timeout=600).returncode
    raw = path.read_text(encoding="utf-8")
    if re.search(r"(?m)^(?:SCRIPT ERROR|ERROR:)|Assertion failed|Parse Error", raw):
        raise ValueError(f"{path} 有脚本错误，已停止生成报告")
    lines = raw.splitlines()
    ends = [line for line in lines if line.startswith(marker + " ")]
    if len(ends) != 1:
        raise ValueError(f"{path} 缺少唯一的完成标志 {marker}")
    if marker == "EW_END":
        data = [json.loads(line[8:]) for line in lines if line.startswith("EW_CARD ")]
        end = json.loads(ends[0][7:])
        total = sum(len(v) for c in data for v in c["probes"].values())
        if not data or len(data) != len({c["id"] for c in data}) or end != {"cards": len(data), "probes": total}:
            raise ValueError(f"{path} 卡号重复或记录不完整")
        failures = 0
    elif marker == "DUELS":
        match = re.fullmatch(r"DUELS (\d+) 错误 0 步数 (\d+) .+", ends[0])
        wins = re.findall(r"^FINISH (\d+) (\d+) 步，胜方 [01]$", raw, re.M)
        if (not match or not wins or len({k for k, _ in wins}) != int(match[1])
                or sum(int(n) for _, n in wins) != int(match[2])):
            raise ValueError(f"{path} 随机对局存在异常，请检查种子和步数")
        data = [len(wins), int(match[2])]
        failures = 0
    else:
        data = re.findall(r"^P([01]) (PASS|FAIL) (.+)$", raw, re.M)
        if marker == "FOLLOWUP" and len(data) != 168:
            raise ValueError(f"{path} 第二批检查未跑全")
        if key in SUPPLEMENTS:
            _, number, count, prints = SUPPLEMENTS[key]
            if (Counter(seat for seat, _, _ in data) != {"0": count, "1": count}
                    or len({(seat, line.split(" [", 1)[0]) for seat, _, line in data}) != 2 * count
                    or any({tuple(line.split()[:2]) for side, _, line in data if seat == side}
                           != {(number, card) for card in prints} for seat in ("0", "1"))):
                raise ValueError(f"{path} {number} 双席检查缺项或重复")
        if marker == "CLOSING":
            keys = {line.split()[0] for _, _, line in data}
            if len(data) != 143 or keys != set(CLOSING_SCOPES) or len(set(data)) != len(data):
                raise ValueError(f"{path} 第三批检查缺项或重复")
        failures = sum(status == "FAIL" for _, status, _ in data)
        if not data or ends[0] != f"{marker} {len(data)} 差异 {failures}":
            raise ValueError(f"{path} 用例汇总与明细不符")
    if code is not None and code != int(bool(failures)):
        raise ValueError(f"{path} 异常退出 {code}")
    return data


def adjustments():
    """保留旧记录中的行号，按原有表头区分历史状态。"""
    path = ROOT / "docs/rules/official_adjustments_audit.md"
    result = {}
    group = ""
    for line in path.read_text(encoding="utf-8").splitlines():
        if line.startswith("## "):
            group = line[3:].split("（")[0]
        if line.startswith("| **L"):
            head, history, expect = [s.strip() for s in line.strip("|").split("|")]
            title, ids = head.replace("**", "").split("<br>", 1)
            number, name = title.split(" ", 1)
            old = "历史差异"
        elif line.startswith("| L"):
            number, name, ids, history = [s.strip() for s in line.strip("|").split("|")]
            expect = ""
            old = "历史待核" if group.startswith("待核") else "历史对照"
        else:
            continue
        result[number] = dict(id=number, name=name, ids=ids, group=group, old=old,
                              history=history, expect=expect, checks=[])
    if not result:
        raise ValueError("找不到官方调整索引")
    return result


def references():
    """只找规则目录里的卡号字符串。专用分派、限制和排除条件都可能命中。"""
    skip = {"BattleAI", "DeckManager", "PrintAIPlay", "StarCampaign", "StarBattle",
            "StarStage", "GameSettings"}
    result = defaultdict(list)
    for path in sorted((ROOT / "core").glob("*.gd")):
        if path.stem in skip:
            continue
        for n, line in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
            for key in set(re.findall(r"""["']([a-zA-Z0-9]+-[a-zA-Z0-9-]+)["']""", line.split("#")[0])):
                result[key].append(f"{path.name}:{n}")
    return result


def classify(c, refs):
    text = c["text"].replace("启动", "起动")
    tags = set(re.findall(r"(?:^|[\s（(【\[])(起动|规则|自动|触发)", text))
    if text and c["type"] == "魔法":
        tags.add("使用")
    c["tags"] = sorted(tags)
    c["unmatched"] = sorted(k for k in tags if not TAGS[k].intersection(c["rules"]))
    c["refs"] = list(dict.fromkeys(refs[c["id"]] + refs[c["base"]]))
    probes = c["probes"].values()
    c["probe"] = ("未测" if not probes else "座位不同" if any(a != b for a, b in probes)
                  else "局面未建成" if any(min(v) < 0 for v in probes)
                  else "有动作" if any(max(v) > 0 for v in probes) else "未见动作")
    if any(row["fail"] for row in c["checks"]):
        return "实测差异"
    if c["checks"]:
        return "待裁定" if any("仅校验封锁前提" in t["text"] for t in c["checks"]) else "局部通过"
    if not text:
        return "卡文为空"
    if c["probe"] in ("座位不同", "局面未建成") or (c["type"] == "战魂" and c["dp"] <= 0):
        return "需核查局面"
    if c["probe"] == "未见动作":
        return "起动待补条件"
    if tags and not (c["rules"] or c["refs"] or c["probe"] == "有动作"):
        return "未定位专用处理"
    if 0 < len(c["unmatched"]) < len(tags):
        return "部分类型待查"
    if not tags:
        return "关键词或未分型"
    return "有线索待验证"


def build(logs, revision, scripts, notes=None):
    cards = {x["id"]: x for x in logs["audit_card_inventory"]}
    official = adjustments()
    for key, note in (notes or {}).items():
        official[key]["review"] = note
    for c in cards.values():
        c.update(checks=[], related=[])
    for item in official.values():
        for token in re.findall(r"[a-zA-Z0-9]+-[a-zA-Z0-9-]+", item["ids"]):
            if token in cards:
                cards[token]["related"].append(item["id"])
    for script, marker in scripts.items():
        if marker in ("EW_END", "DUELS"):
            continue
        numbered = marker in ("CASES", "FOLLOWUP", "CLOSING") or script in SUPPLEMENTS
        for seat, status, line in logs[script]:
            key = line.split(" ", 1)[0] if numbered else marker
            cid = line.split(" ")[int(numbered)]
            row = dict(key=key, fail=status == "FAIL", seat=seat, text=line)
            cards[cid]["checks"].append(row)
            if numbered:
                official[key]["checks"].append(row)
    refs = references()
    for c in cards.values():
        c["status"] = classify(c, refs)
        if c["status"] == "实测差异":
            c["priority"] = "P0" if c["id"] == "M5-80" else "P1"
        elif c["status"] in ("有线索待验证", "关键词或未分型", "局部通过"):
            c["priority"] = "P3"
        else:
            c["priority"] = "P2"
    for code, item in official.items():
        item["status"] = ("实测差异" if any(r["fail"] for r in item["checks"]) else
                          "待裁定" if item.get("review") or any("仅校验封锁前提" in t["text"] for t in item["checks"]) else
                          "局部通过" if item["checks"] else "未复测")
    rows = sorted(cards.values(), key=lambda x: (x["priority"], x["status"], x["id"]))
    scopes = dict(SCOPES)
    if official["L599"]["status"] == "待裁定":
        scopes["L599"] = "旧日志只检查封锁前提。请重跑核实额外下石结算。"
    if "CLOSING" in scripts.values():
        scopes.update(CLOSING_SCOPES)
    if "ARMOR MAGIC" in scripts.values():
        scopes["L033"] = "铠魔两段起动，含费用、次数、三张魔装回手、武装与解放、对象离场及部分结算。"
    if "DIABIEL_ER" in scripts.values():
        scopes["L275"] = "AS-106 底栏为 ER，起动只伤对方战魂。S12-C06 按自身卡面伤及双方其他战魂。"
    return dict(revision=revision, cards=rows, adjustments=list(official.values()), scopes=scopes,
                duels=logs["audit_random_duels"])


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--logs", type=Path, required=True, help="本次独立日志目录")
    parser.add_argument("--godot", help="Godot 4.7 编辑器可执行文件。不传时读取已有日志")
    parser.add_argument("--revision", required=True, help="被测提交号")
    parser.add_argument("--output", type=Path, required=True, help="输出 HTML 文件")
    parser.add_argument("--followup", action="store_true", help="追加第二批官方调整用例")
    parser.add_argument("--closing", action="store_true", help="追加第二批、第三批和待核观察")
    args = parser.parse_args()
    scripts = dict(SCRIPTS)
    if args.followup or args.closing:
        scripts["audit_adjustment_followup"] = "FOLLOWUP"
    if args.closing:
        scripts["audit_adjustment_final"] = "CLOSING"
        # 兼容 PR 原日志。仅在本次实际跑了专项或日志齐备时计入。
        for name, (marker, _, _, _) in SUPPLEMENTS.items():
            if args.godot or (args.logs / (name + ".log")).is_file():
                scripts[name] = marker
    logs = {name: read_log(args.logs, args.godot, name, marker) for name, marker in scripts.items()}
    notes = review_notes(args.logs / "audit_adjustment_final.log") if args.closing else {}
    if "test_armor_magic" in scripts and all(
            card in notes["L033"] for card in ("ST2-28", "ST2-29", "ST2-30", "ST3-30")):
        del notes["L033"]
    if "test_er_diabiel" in scripts:
        del notes["L275"]
    data = build(logs, args.revision, scripts, notes)
    for field in ("cards", "adjustments"):
        print(field, Counter(r["status"] for r in data[field]))
    template = Path(__file__).with_suffix(".html").read_text(encoding="utf-8")
    payload = json.dumps(data, ensure_ascii=False, separators=(",", ":")).replace("<", "\\u003c")
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(template.replace("/*INVENTORY*/", payload), encoding="utf-8")
    if any(c["status"] == "实测差异" for c in data["cards"]):
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
