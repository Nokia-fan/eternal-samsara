"""Static, peer-linked detail pages for checked cards in the public lookup catalog."""
from __future__ import annotations

import html
import json
import re

ESC = html.escape
ID = re.compile(r"[A-Za-z0-9]+-[A-Za-z0-9-]+")
SERIES = re.compile(r"[A-Za-z0-9]+")


def eligible(card):
    """Skip OCR-only records, placeholders, and rows without original art."""
    cid = card.get("id", "")
    return bool(
        card.get("data_status") == "verified"
        and card.get("has_card_text") and card.get("name") and card["name"] != cid
        and ID.fullmatch(cid) and SERIES.fullmatch(card.get("series", ""))
        and card.get("image") == f"./images/{cid}.webp"
        and (card.get("keywords") or any(s.get("text") for s in card.get("skills") or []))
    )


def card_path(card):
    return f"/cards/{card['id']}/"


def detail_html(card, previous, following, origin, ver_tags, effect, threshold):
    cid, series, name = card["id"], card["series"], card["name"]
    url, art = origin + card_path(card), f"/images/{cid}.webp"
    series_url = f"/series/{series}/"
    title = f"{name}（{cid}）· 永恒之轮卡牌图鉴"
    characteristic = " · ".join(str(t) for t in card.get("traits") or [])
    short = " ".join(effect.split())
    if len(short) > 77:
        short = short[:76].rstrip("，。、；： ") + "…"
    fields = []
    if threshold:
        fields.append(("门槛", threshold))
    elif card.get("type") == "阵型":
        fields.append(("门槛", "无属性门槛"))
    if card.get("printed_stats"):
        fields.append(("卡面数值", card["printed_stats"]))
    elif card.get("ap") is not None and card.get("dp") is not None:
        fields.append(("攻防", f"{card['ap']} / {card['dp']}"))
    if characteristic:
        fields.append(("特征", characteristic))
    if card.get("printed_id") and card["printed_id"] != cid:
        fields.append(("印刷编号", card["printed_id"]))
    for key, text in (("deck_restriction", "构筑限制"), ("side_limit", "系列限制")):
        if card.get(key):
            fields.append((text, str(card[key])))
    kind = " · ".join(t for t in (card.get("element"), card.get("type")) if t)
    stats = "，".join(k + " " + str(v) for k, v in fields[:3])
    summary = f"《永恒之轮》{series} 系列 {name}（{cid}）" + ("，" + kind if kind else "")
    summary += ("，" + stats if stats else "") + "。" + short
    ld = {
        "@context": "https://schema.org",
        "@graph": [
            {"@type": "WebPage", "@id": url + "#page", "url": url, "name": title,
             "description": summary, "inLanguage": "zh-CN",
             "isPartOf": {"@type": "CollectionPage", "url": origin + series_url, "name": series + " 系列卡牌图鉴"},
             "primaryImageOfPage": {"@type": "ImageObject", "contentUrl": origin + art},
             "mainEntity": {"@type": "CreativeWork", "name": name, "identifier": cid,
                            "image": origin + art, "description": effect, "url": url}},
            {"@type": "BreadcrumbList", "itemListElement": [
                {"@type": "ListItem", "position": i, "name": label, "item": link}
                for i, (label, link) in enumerate([
                    ("永恒之轮卡查", origin + "/"), (series + " 系列", origin + series_url), (name, url)
                ], 1)
            ]},
        ],
    }
    data = json.dumps(ld, ensure_ascii=False, separators=(",", ":")).replace("<", r"\u003c")
    body = "".join(f"<div><dt>{k}</dt><dd>{ESC(str(v))}</dd></div>" for k, v in fields)
    flavor = f'<blockquote>{ESC(str(card["flavor"]))}</blockquote>' if card.get("flavor") else ""
    note = f'<p class="note">{ESC(str(card["note"]))}</p>' if card.get("note") else ""
    neighbors = []
    for label, neighbor in (("← 上一张", previous), ("下一张 →", following)):
        if neighbor:
            neighbors.append(f'<a href="{card_path(neighbor)}"><small>{label}</small><span>'
                             f'{ESC(neighbor["id"])}　{ESC(neighbor["name"])}</span></a>')
    nav = '<nav class="neighbors" aria-label="同系列详情页">' + "".join(neighbors) + '</nav>' if neighbors else ''
    esc_title, desc, caption = ESC(title), ESC(summary), ESC(name + "（" + cid + "）完整卡面")
    return f"""<!doctype html>
<html lang="zh-CN">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>{esc_title}</title>
<meta name="description" content="{desc}">
<meta name="theme-color" content="#101721">
<meta name="robots" content="index, follow, max-image-preview:large">
{ver_tags}
<link rel="canonical" href="{url}">
<link rel="icon" type="image/svg+xml" href="/favicon.svg">
<meta property="og:type" content="website">
<meta property="og:site_name" content="永恒之轮 · 实卡图鉴">
<meta property="og:locale" content="zh_CN">
<meta property="og:title" content="{esc_title}">
<meta property="og:description" content="{desc}">
<meta property="og:image" content="{origin}{art}">
<meta property="og:image:alt" content="{caption}">
<meta property="og:url" content="{url}">
<meta name="twitter:card" content="summary_large_image">
<meta name="twitter:title" content="{esc_title}">
<meta name="twitter:description" content="{desc}">
<meta name="twitter:image" content="{origin}{art}">
<script type="application/ld+json">{data}</script>
<style>{STYLE}</style>
</head>
<body>
<header><a href="/" aria-label="永恒之轮卡查首页"><img src="/logo.svg" width="168" height="46" alt="永恒之轮"></a>
<a class="browse" href="/">查找其他卡牌 <span aria-hidden="true">↗</span></a></header>
<main>
<nav class="crumb" aria-label="面包屑"><a href="/">实卡图鉴</a><span>/</span><a href="{series_url}">{series} 系列</a><span>/</span><b>{cid}</b></nav>
<article>
<figure><a href="{art}" target="_blank" rel="noopener"><img src="{art}" alt="{caption}" fetchpriority="high"></a>
<figcaption><a href="{art}" target="_blank" rel="noopener">查看卡面原图 ↗</a></figcaption></figure>
<section class="text">
<div class="identity"><span>{cid}</span>{ESC(kind)}</div>
<h1>{ESC(name)}</h1>
<dl>{body}</dl>
<section class="effect"><h2>卡牌效果</h2><p>{ESC(effect)}</p></section>
{flavor}{note}
<div class="actions"><a href="/?card={cid}">在卡查中打开</a><a href="{series_url}#{cid}">返回 {series} 系列图鉴</a></div>
</section>
</article>
{nav}
</main>
<footer>永恒之轮 · 实卡图鉴 <span>卡文供查阅，细节以原卡为准</span></footer>
</body></html>
"""


STYLE = """
:root{color-scheme:dark;--ink:#f5f0e6;--gold:#ecd194;--muted:#b1bdcc;--line:#36404e}
*{box-sizing:border-box}
body{margin:0;background:radial-gradient(ellipse at 14% 8%,#1d2a3d,transparent 40rem),#101721;color:var(--ink);font:16px/1.75 system-ui,"Noto Sans SC","Microsoft YaHei",sans-serif}
body>header,main,footer{width:min(1060px,92%);margin:auto}
header,.crumb,.actions,.identity,.neighbors,footer{display:flex;align-items:center;gap:14px}
header,.neighbors,footer{justify-content:space-between}
header{min-height:88px;border-bottom:1px solid var(--line)}
header img{display:block;object-fit:contain;width:min(168px,41vw)}
a{color:var(--gold);text-decoration:none;text-underline-offset:.28em}
a:hover{text-decoration:underline}a:focus-visible{outline:2px solid var(--gold);outline-offset:4px}
.browse,.crumb,figcaption,.actions{font-size:14px}
.crumb{margin:22px 0 30px;gap:12px;flex-wrap:wrap}
.crumb span{color:#687991}.crumb b{font-weight:500;color:var(--muted)}
article{display:grid;grid-template-columns:minmax(245px,35%) minmax(0,1fr);gap:clamp(28px,6vw,82px);align-items:start}
figure,dl,dd,p,h1,h2{margin:0}
figure{text-align:center;position:relative}
figure>a{display:block;aspect-ratio:5/7}
figure img{display:block;width:100%;height:100%;object-fit:contain;filter:drop-shadow(0 16px 22px #060b125c)}
figcaption{margin-top:16px;position:relative}
.identity{color:var(--muted);font-size:14px;margin:2px 0 10px}
.identity span{font:600 16px/1.5 ui-monospace,monospace;color:var(--gold);letter-spacing:.045em}
h1{font:700 clamp(29px,4vw,44px)/1.32 "Noto Serif SC","Songti SC",serif;letter-spacing:.02em;margin-bottom:23px}
dl{border-block:1px solid var(--line);padding:12px 0}
dl>div{display:grid;grid-template-columns:5.3em 1fr;gap:12px;padding:5px 0}
dt,small,footer,.note{color:var(--muted);font-size:14px}
dd{font-weight:500;overflow-wrap:anywhere}
.effect{margin-top:22px}
h2{font-size:16px;margin:0 0 9px;color:var(--gold)}
.effect p{white-space:pre-line;line-height:1.94;overflow-wrap:anywhere}
blockquote{margin:17px 0 0;padding-left:16px;color:#c6cdda;border-left:2px solid #8c7753;font-family:"Noto Serif SC",serif}
.actions{gap:10px 24px;flex-wrap:wrap;margin:27px 0 0}
.actions a{display:inline-flex;min-height:44px;align-items:center}
.actions a:first-child{padding:8px 20px;background:var(--gold);border-radius:5px;color:#162030;font-weight:650}
.neighbors{margin-top:38px;border-top:1px solid var(--line);align-items:stretch;padding-top:18px}
.neighbors a{display:grid;font-size:15px;overflow-wrap:anywhere;padding:4px 0;gap:4px}
.neighbors a+a{text-align:right}small{font-size:12px}
footer{font-size:12px;margin:36px auto;padding-top:17px;border-top:1px solid var(--line);flex-wrap:wrap}
@media(max-width:700px){header{min-height:72px}.crumb{margin:15px 0 20px}
article{grid-template-columns:minmax(0,1fr);gap:23px}figure{width:min(72vw,290px);margin:auto}
figcaption{margin-top:10px}.text{margin-inline:1vw}h1{margin-bottom:15px}
.neighbors{margin-top:28px}.neighbors a{font-size:13px}footer{gap:6px}.actions{gap:8px 16px}}
"""
