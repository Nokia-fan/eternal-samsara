#!/usr/bin/env python3
"""保留首轮读数，逐项关联在场结界、宣言时点和同号调整等补测证据。"""
import argparse
from collections import Counter
import json
from pathlib import Path
import sys

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tests/g1_review"))
import compare

# 仅允许识别已解释的旧断言。新差异、消失的断言或缺少补测不能静默略过。
HOSTS = {"19":"attach", "37":"expiry", "72":"attach", "73":"attach", "74":"attach", "79":"kill"}
FIELD = "结界在宿主下方，原魔法区不变"
EFFECTS = {
    "基础卡被破坏时结界也入墓且不占魔法位":"宿主与结界均只移动一次 · 破坏",
    "基础卡回手，结界一同回手":"宿主与结界均只移动一次 · 回手",
    "三格魔法区满时不继续放置":"魔法区满时仍可选合法宿主",
    "有同名唯一结界时禁止再施放":"同名唯一结界已在战魂下时不能再用",
    "使用后魔法与选定基底建立关联":FIELD,
    "结界仍在，跨回合保留突袭":"跨回合继续突袭或先攻",
    "结界仍在，跨回合保留先攻":"跨回合继续突袭或先攻",
    "单独移走结界后是否仍保有突袭":"撤销授权的突袭、先攻、再生或迷彩",
    "单独移走结界后是否仍保有先攻":"撤销授权的突袭、先攻、再生或迷彩",
    "单独移走结界立即撤销攻防加值":"即时撤销修正",
    "一次起动结算后，魔法位本回合不再可起动":"造成两点伤害且限定一次",
}
HOST_NOTE = "结界附在宿主下，按 405.2、802 检查。独立魔法区不占位，宿主移区和单拆分别复核。"
MAP = {
    "19":("19.attach", HOST_NOTE),
    "19.vehicle":("19.vehicle", "海底人载具可以成为宿主，结界记录在载具下。"),
    "19.bounce":("19.bounce", "迷彩已先抽到萤火虫。杰克与迷彩一起回手时应有三张。"),
    "22":("22.direct", "手牌详情直接列出合法的天行者，雨艺可以被选，萤火虫不可选。"),
    "29.self":("29.self", "按同名官网调整只选对方。旧图未限对方，调整是否适用于这张印本仍待核。"),
    "37":("37.stack", "阿蛮为 3/1，地二无二使其加 1/3，再叠加虎牙 2/2，实得 6/6。"),
    "46":("46.key", "神键先附在宿主下，奥迦再破坏所选结界。分别核对四点与离场两点伤害。"),
    "50.hand":("50.sequence", "白玫瑰已进场并置石，接着被柏骥八点火焰伤害击破。另有存活对照。"),
    "58":("58.scar", "墓地的爪痕移到宿主下，不另占魔法位。"),
    "72":("72.attach", HOST_NOTE), "73":("73.attach", HOST_NOTE), "74":("74.attach", HOST_NOTE),
    "79":("79.kill", "爪痕在宿主下。组群击破萤火虫后抽一张。"),
    "79.skill":("79.skill", "从宿主或侧栏起动，来源仍是魔法。原脚本点击了空魔法位。"),
}


def explain(ident):
    code, trial, title = ident
    if trial == "26.board" and title == "孵化应先让玩家在龙、鸟之间选择":
        return "", "龙和鸟分别绑定原有战魂", "按 303.2、303.4、826.4，置底目标先指定。原局只有龙，没有合法的鸟。另摆无目标、只有龙、只有鸟及两者俱全四局。"
    if trial and trial in MAP:
        sub, why = MAP[trial]
        return "G1-"+sub, "", why
    if code == "08" and not trial and title == "4费战魂可放置，5费战魂和载具排除":
        return "G1-08.timing", "结算选择四费战魂及六个空位，排除五费战魂和载具", "按 303.4.b，宣言不公开手牌。结算才列四费战魂与六个战位。"
    if code in HOSTS and not trial and title in EFFECTS:
        sub = "skill" if title.startswith("一次起动") else HOSTS[code]
        return "G1-"+code+"."+sub, EFFECTS[title], MAP["79.skill"][1] if sub == "skill" else HOST_NOTE
    raise ValueError("未归因的原判差异 "+str(ident))


def analyze(old, new, engine, ui):
    if sorted(old["codes"]) != sorted(new["codes"]) or sorted(old["rows"]) != sorted(new["rows"]):
        raise ValueError("需要完整的 G1 前后批次")
    a, b = compare.keyed(old["checks"]), compare.keyed(new["checks"])
    good = {(x["id"], x["test"]) for x in engine if x["ok"]}
    results = {x["trial"]:x for x in ui}
    if any(not x["ok"] for x in engine):
        raise ValueError("专门规则断言仍有差异")
    out = []
    for key in dict.fromkeys([*a, *b]):
        x, y = a.get(key), b.get(key)
        code = "G1-"+key[0]
        row = {"code":code, "trial":key[1], "test":key[2], "before":x, "after":y, "status":compare.result(x,y)}
        if y is None or not y["ok"]:
            trial, label, note = explain(key)
            if (not trial and not label) or (trial and not results.get(trial,{}).get("ok")) or (label and (code,label) not in good):
                raise ValueError(f"{key} 缺补测证据 {trial} {label}")
            row.update(evidence=trial or "checks.gd · hatch_targets", rule=label, note=note, dispute=key[1]=="29.self")
        out.append(row)
    return out


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("desktop", type=Path)
    parser.add_argument("supplement", type=Path, help="checks.gd 写出的 supplement.json")
    parser.add_argument("verified", type=Path, help="verify.py 写出的清单，需含 G1 增补试次")
    parser.add_argument("--base", type=Path, default=compare.DEFAULT)
    parser.add_argument("--out", type=Path, required=True)
    args = parser.parse_args()
    a, _ = compare.load_pair(args.base,"current")
    b, _ = compare.load_pair(args.desktop,"current")
    data = analyze(a, b, json.loads(args.supplement.read_text())["checks"], json.loads(args.verified.read_text()))
    args.out.write_text(json.dumps(data, ensure_ascii=False, indent=1)+"\n", encoding="utf-8")
    print("原判逐项比对",dict(Counter(x["status"] for x in data)))
    print("首轮与本轮断言数",len(a["checks"]),len(b["checks"]),"另验",sum("evidence" in x for x in data))
