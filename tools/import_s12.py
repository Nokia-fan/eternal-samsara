"""Import verified S12-C01..09 and M9-64 card faces from V4 single-card PDFs."""
from __future__ import annotations

import hashlib
import json
import re
import sys
from pathlib import Path

import pymupdf

ROOT = Path(__file__).resolve().parents[1]
DEFAULT_PDF_DIR = Path("/mnt/M/媒体备份_2026-12-11/永恒之轮图鉴-信仰重置_CMYK参考版")
PDF_DIR = Path(sys.argv[1]) if len(sys.argv) > 1 else DEFAULT_PDF_DIR
ART_DIR = ROOT / "assets" / "prints"
DATA_FILE = ROOT / "data" / "cards" / "expansion.json"


CARDS = [
    dict(id="S12-C01", name="魔蚀封印—迪亚波罗", element="暗", cost={"暗": 3, "无": 3}, ap=5, dp=7,
         traits=["人类", "恶魔"], effect="场上唯一 突袭 进击 暗2无1变幻「迪亚比露」\n规则 暗2无1→把我方手牌中一张名称含有「迪亚比露」的战魂移出游戏，然后，把此卡从手牌或墓地中放置进我方战区。\n起动1 此卡得到我方一张被移出游戏、名称含有「迪亚比露」的战魂的效果。（相同效果不能重复得到）"),
    dict(id="S12-C02", name="迪亚比露", element="暗", cost={"暗": 2, "无": 1}, ap=1, dp=4,
         traits=["人类", "恶魔"], effect="场上唯一 暗1无1变幻「迪亚比露」\n起动1 把我方手牌中一张合计法力费用X的卡牌移出游戏，然后，检视我方卡组顶的X张牌，从中选择一张名称含有「迪亚比露」或「迪亚波罗」的战魂，展示并加入手牌，此后将卡组洗牌。"),
    dict(id="S12-C03", name="迪亚比露（封印解除17%）", element="暗", cost={"暗": 2, "无": 1}, ap=3, dp=3,
         traits=["人类", "恶魔"], effect="场上唯一 暗2无1变幻「迪亚比露」 防守\n自动 此卡免疫对方的战魂效果。\n规则 暗2→此卡从手牌移出游戏时，抽二张牌。"),
    dict(id="S12-C04", name="迪亚比露（封印解除23%）", element="暗", cost={"暗": 2, "无": 3}, ap=4, dp=4,
         traits=["人类", "恶魔"], effect="场上唯一 瞬间 暗2无2变幻「迪亚比露」\n起动1 对对方玩家造成2点黑暗伤害。\n规则 暗2→此卡从手牌移出游戏时，抽一张牌。"),
    dict(id="S12-C05", name="迪亚比露（封印解除40%）", element="暗", cost={"暗": 3, "无": 3}, ap=5, dp=5,
         traits=["人类", "恶魔"], effect="场上唯一 突袭 暗2无3变幻「迪亚比露」\n起动1 把我方手牌中一张特征「恶魔」的战魂移出游戏，然后，破坏对方场上的一张魔法。\n规则 暗2→此卡从手牌移出游戏时，抽一张牌。"),
    dict(id="S12-C06", name="迪亚比露（封印解除60%）", element="暗", cost={"暗": 3, "无": 4}, ap=6, dp=6,
         traits=["人类", "恶魔"], effect="场上唯一 突袭 暗3无3变幻「迪亚比露」\n起动1 对此卡以外的所有战魂各造成3点黑暗伤害。\n规则 暗2→此卡从手牌移出游戏时，抽一张牌。"),
    dict(id="S12-C07", name="迪亚比露（封印解除73%）", element="暗", cost={"暗": 4, "无": 4}, ap=7, dp=7,
         traits=["人类", "恶魔"], effect="场上唯一 突袭 瞬间 暗3无3变幻「迪亚比露」\n起动1 把我方手牌中一张特征「恶魔」的战魂移出游戏，然后，对场上一张战魂造成5点黑暗伤害。"),
    dict(id="S12-C08", name="迪亚比露（封印解除99%）", element="暗", cost={"暗": 5, "无": 5}, ap=9, dp=9,
         traits=["恶魔"], effect="场上唯一 突袭 暗4无3变幻「迪亚比露」\n起动1 暗2无4→把我方手牌中一张特征「恶魔」的战魂移出游戏，然后，破坏场上的一张卡牌。"),
    dict(id="S12-C09", name="破坏魔神—迪亚波罗", element="暗", cost={"暗": 6, "无": 6}, ap=13, dp=13,
         traits=["恶魔"], effect="场上唯一 突袭 暗3无4变幻「迪亚比露」\n触发 暗3无4→此卡攻击时，把场上三张卡牌移出游戏，同一效果一回合只能触发一次。\n自动 此卡免疫对方的魔法效果。"),
    # 官网调整 L316 将第一条回手也改为规则。
    dict(id="M9-64", name="时空魔界穿梭叽", element="暗", cost={"暗": 1, "无": 1}, ap=0, dp=4,
         traits=["恶魔"], effect="瞬间 防守\n规则 暗2→此卡被移出游戏时，可以把其移回手牌。\n规则 暗2→我方名称含有「迪亚比露」的战魂进场时，可以把此卡从墓地移回手牌。"),
]


def render_pdf(code: str, source: Path) -> str:
    with pymupdf.open(source) as doc:
        if len(doc) != 1:
            raise ValueError(f"{source}: expected one page, found {len(doc)}")
        images = doc[0].get_images(full=True)
        if len(images) != 1:
            raise ValueError(f"{source}: expected one embedded card image, found {len(images)}")
        pix = pymupdf.Pixmap(doc, images[0][0])
        if pix.width < 1000 or pix.height < 1400:
            raise ValueError(f"{source}: embedded card image is too small ({pix.width}x{pix.height})")
        rgb = pymupdf.Pixmap(pymupdf.csRGB, pix) if pix.n > 3 else pix
        ART_DIR.mkdir(parents=True, exist_ok=True)
        rgb.save(ART_DIR / f"{code}.jpg", jpg_quality=90)
        return hashlib.sha256(source.read_bytes()).hexdigest()


def main() -> None:
    existing = json.loads(DATA_FILE.read_text(encoding="utf-8"))
    imported_ids = {card["id"] for card in CARDS}
    rows = [card for card in existing if card.get("id") not in imported_ids]
    for card in CARDS:
        source = PDF_DIR / card["id"] / f"{card['id']}.pdf" if (PDF_DIR / card["id"]).is_dir() else None
        if source is None:
            series = "S12" if card["id"].startswith("S12-") else "M9"
            source = PDF_DIR / series / f"{card['id']}.pdf"
        if not source.is_file():
            raise FileNotFoundError(source)
        card["source"] = card["id"] + ".pdf"
        card["pdf_sha256"] = render_pdf(card["id"], source)
        card["type"] = "战魂"
        rows.append(card)
    DATA_FILE.write_text(json.dumps(rows, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"Imported {len(CARDS)} cards from V4 PDFs into {DATA_FILE}")


if __name__ == "__main__":
    main()
