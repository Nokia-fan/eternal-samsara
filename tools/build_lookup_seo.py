"""Generate SEO metadata, prerendered series pages, sitemap.xml, robots.txt and IndexNow key for el.homekey.top."""

from __future__ import annotations

import collections
import datetime
import gzip
import html
import json
import re
from pathlib import Path
from xml.etree import ElementTree as ET

PUBLIC_ORIGIN = "https://el.homekey.top"
SITE_NAME = "永恒之轮 · 实卡图鉴"
OG_IMAGE = f"{PUBLIC_ORIGIN}/og-cover.jpg"


def _natural_series_key(series: str):
    m = re.match(r"^([A-Za-z]+)(\d*)(.*)$", series)
    if not m:
        return (series, 0, "")
    return (m.group(1), int(m.group(2) or 0), m.group(3))


def _natural_card_key(card: dict):
    cid = str(card.get("id") or "")
    m = re.match(r"^([A-Za-z0-9]+?)-([A-Za-z]*)(\d+)(.*)$", cid)
    if not m:
        return (cid, "", 0, "")
    return (m.group(1), m.group(2), int(m.group(3)), m.group(4))


def _format_cost(cost: dict | None) -> str:
    if not cost or not isinstance(cost, dict):
        return ""
    parts = [f"{k}{v}" for k, v in cost.items() if v not in (None, "", 0)]
    return " ".join(parts)


def _card_effect_text(card: dict) -> str:
    blocks = []
    kws = card.get("keywords") or []
    if kws:
        blocks.append(" / ".join(str(x) for x in kws))
    for sk in card.get("skills") or []:
        if isinstance(sk, dict):
            kind = str(sk.get("kind") or "").strip()
            text = str(sk.get("text") or "").strip()
            if text:
                blocks.append(f"[{kind}] {text}" if kind and kind not in ("效果", "正文") else text)
    return "\n".join(blocks)


def _verification_tags(source_dir: Path) -> str:
    cfg = source_dir / "verification.json"
    if not cfg.is_file():
        return ""
    data = json.loads(cfg.read_text(encoding="utf-8"))
    mapping = (
        ("google", "google-site-verification"),
        ("bing", "msvalidate.01"),
        ("baidu", "baidu-site-verification"),
    )
    return "\n  ".join(
        f'<meta name="{meta}" content="{html.escape(str(data[k]).strip(), quote=True)}">'
        for k, meta in mapping
        if str(data.get(k, "")).strip()
    )


def _series_page_html(
    series: str,
    cards: list[dict],
    all_series: list[tuple[str, int]],
    prev_series: str | None,
    next_series: str | None,
    total_count: int,
    ver_tags: str,
) -> str:
    esc = html.escape
    cards_sorted = sorted(cards, key=_natural_card_key)
    count = len(cards_sorted)
    sample_names = [
        c.get("name") or c.get("id")
        for c in cards_sorted[:6]
        if c.get("name") and c.get("name") != c.get("id")
    ]
    type_counts = collections.Counter(c.get("type") or "未分类" for c in cards_sorted)
    type_summary = "、".join(f"{k} {v} 张" for k, v in type_counts.most_common(4))
    sample_str = f"，含 {'、'.join(sample_names)}" if sample_names else ""
    title = f"{series} 系列卡牌图鉴（{count} 张）· 永恒之轮卡查"
    description = f"《永恒之轮》{series} 系列共收录 {count} 张实卡（{type_summary}）{sample_str}。查看卡号、属性、费用、攻防、特征、效果全文与卡面图片。"
    canonical = f"{PUBLIC_ORIGIN}/series/{series}/"

    first_thumb = next(
        (c.get("thumb") or c.get("image", "").lstrip(".") for c in cards_sorted if c.get("thumb") or c.get("image")),
        "",
    )
    og_img = f"{PUBLIC_ORIGIN}{first_thumb}" if first_thumb.startswith("/") else OG_IMAGE

    ld = {
        "@context": "https://schema.org",
        "@graph": [
            {
                "@type": "CollectionPage",
                "name": title,
                "description": description,
                "url": canonical,
                "inLanguage": "zh-CN",
                "isPartOf": {"@type": "WebSite", "name": SITE_NAME, "url": f"{PUBLIC_ORIGIN}/"},
                "mainEntity": {
                    "@type": "ItemList",
                    "numberOfItems": count,
                    "itemListElement": [
                        {
                            "@type": "ListItem",
                            "position": idx,
                            "name": f"{c.get('id')} {c.get('name') or ''}".strip(),
                            "url": f"{PUBLIC_ORIGIN}/?card={esc(str(c.get('id')), quote=True)}",
                        }
                        for idx, c in enumerate(cards_sorted[:100], 1)
                    ],
                },
            },
            {
                "@type": "BreadcrumbList",
                "itemListElement": [
                    {"@type": "ListItem", "position": 1, "name": "永恒之轮卡查", "item": f"{PUBLIC_ORIGIN}/"},
                    {"@type": "ListItem", "position": 2, "name": f"{series} 系列", "item": canonical},
                ],
            },
        ],
    }
    raw_ld = json.dumps(ld, ensure_ascii=False, separators=(",", ":")).replace("</", "<\\/")

    card_items = []
    for c in cards_sorted:
        cid = str(c.get("id") or "")
        name = str(c.get("name") or cid)
        ctype = str(c.get("type") or "")
        elem = str(c.get("element") or "")
        cost_str = _format_cost(c.get("cost"))
        ap = c.get("ap")
        dp = c.get("dp")
        stats = f"{ap} / {dp}" if ap is not None and dp is not None else ""
        traits = " · ".join(str(t) for t in (c.get("traits") or []))
        effect = _card_effect_text(c)
        flavor = str(c.get("flavor") or "").strip()
        thumb = c.get("thumb") or (c.get("image", "").lstrip(".") if c.get("image") else "")
        if thumb and not thumb.startswith("/"):
            thumb = "/" + thumb
        img_tag = (
            f'<img src="{esc(thumb, quote=True)}" alt="{esc(name + "（" + cid + "）", quote=True)}" loading="lazy" width="120" height="168">'
            if thumb
            else '<div class="no-art">暂无卡图</div>'
        )
        meta_bits = [b for b in (ctype, elem, f"费用 {cost_str}" if cost_str else "", f"攻防 {stats}" if stats else "") if b]
        meta_html = "".join(f"<span>{esc(b)}</span>" for b in meta_bits)
        traits_html = f'<p class="traits">特征：{esc(traits)}</p>' if traits else ""
        eff_html = f'<p class="effect">{esc(effect).replace(chr(10), "<br>")}</p>' if effect else ""
        flv_html = f'<p class="flavor">“{esc(flavor)}”</p>' if flavor else ""
        card_items.append(
            f'<article class="card-row" id="{esc(cid, quote=True)}">'
            f'<a class="thumb" href="/?card={esc(cid, quote=True)}" aria-label="查看 {esc(name, quote=True)} 详情">{img_tag}</a>'
            f'<div class="card-body">'
            f'<div class="card-head"><span class="cid">{esc(cid)}</span>'
            f'<h2><a href="/?card={esc(cid, quote=True)}">{esc(name)}</a></h2></div>'
            f'<div class="meta">{meta_html}</div>'
            f'{traits_html}{eff_html}{flv_html}'
            f'</div></article>'
        )

    all_links = "".join(
        f'<a href="/series/{esc(s, quote=True)}/"'
        + (' class="current" aria-current="page"' if s == series else "")
        + f'>{esc(s)} <small>{n}</small></a>'
        for s, n in all_series
    )
    pager = []
    if prev_series:
        pager.append(f'<a href="/series/{esc(prev_series, quote=True)}/">← 上一系列：{esc(prev_series)}</a>')
    pager.append(f'<a href="/?series={esc(series, quote=True)}">在交互式卡查中筛选 {esc(series)}</a>')
    if next_series:
        pager.append(f'<a href="/series/{esc(next_series, quote=True)}/">下一系列：{esc(next_series)} →</a>')

    ver_line = f"\n  {ver_tags}" if ver_tags else ""
    return f"""<!doctype html>
<html lang="zh-CN">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <meta name="theme-color" content="#111723">
  <title>{esc(title)}</title>
  <meta name="description" content="{esc(description, quote=True)}">
  <meta name="robots" content="index, follow, max-image-preview:large">{ver_line}
  <link rel="icon" type="image/svg+xml" href="/favicon.svg">
  <link rel="canonical" href="{esc(canonical, quote=True)}">
  <meta property="og:type" content="website">
  <meta property="og:site_name" content="{esc(SITE_NAME, quote=True)}">
  <meta property="og:locale" content="zh_CN">
  <meta property="og:title" content="{esc(title, quote=True)}">
  <meta property="og:description" content="{esc(description, quote=True)}">
  <meta property="og:url" content="{esc(canonical, quote=True)}">
  <meta property="og:image" content="{esc(og_img, quote=True)}">
  <meta name="twitter:card" content="summary_large_image">
  <meta name="twitter:title" content="{esc(title, quote=True)}">
  <meta name="twitter:description" content="{esc(description, quote=True)}">
  <meta name="twitter:image" content="{esc(og_img, quote=True)}">
  <script type="application/ld+json">{raw_ld}</script>
  <style>
    :root{{color-scheme:dark;--ink:#f5f0e5;--muted:#a9b0bd;--base:#111723;--panel:#192231;--line:rgba(201,177,119,.25);--gold:#d5b66d;--gold2:#f0d898;font-family:"Noto Sans SC","Microsoft YaHei","PingFang SC",system-ui,sans-serif}}
    *{{box-sizing:border-box}}
    body{{margin:0;background:var(--base);color:var(--ink);line-height:1.65}}
    a{{color:var(--gold2);text-decoration:none}}
    a:hover{{text-decoration:underline}}
    .wrap{{width:min(1180px,calc(100% - 32px));margin:0 auto;padding:24px 0 48px}}
    .crumb{{font-size:13px;color:var(--muted);margin-bottom:14px;display:flex;flex-wrap:wrap;gap:8px;align-items:center}}
    header{{border-bottom:1px solid var(--line);padding-bottom:18px;margin-bottom:22px}}
    h1{{margin:0 0 8px;font-family:"Noto Serif SC","Songti SC",serif;font-size:clamp(26px,4vw,38px)}}
    .lead{{margin:0 0 14px;color:var(--muted);font-size:14px}}
    .actions{{display:flex;flex-wrap:wrap;gap:10px}}
    .btn{{display:inline-block;padding:8px 14px;border:1px solid var(--gold);border-radius:6px;background:rgba(213,182,109,.12);color:var(--gold2);font-size:14px}}
    .btn-ghost{{border-color:var(--line);background:transparent;color:var(--ink)}}
    .list{{display:grid;grid-template-columns:repeat(auto-fill,minmax(320px,1fr));gap:14px}}
    .card-row{{display:grid;grid-template-columns:96px minmax(0,1fr);gap:12px;padding:12px;background:var(--panel);border:1px solid var(--line);border-radius:10px}}
    .thumb img,.no-art{{display:block;width:96px;height:134px;object-fit:cover;border-radius:6px;background:#0b1019}}
    .no-art{{display:grid;place-items:center;font-size:12px;color:var(--muted)}}
    .card-body{{min-width:0}}
    .card-head{{display:flex;flex-wrap:wrap;align-items:baseline;gap:8px;margin-bottom:4px}}
    .cid{{font-size:12px;color:var(--gold);font-family:ui-monospace,monospace}}
    .card-head h2{{margin:0;font-size:16px;line-height:1.35}}
    .meta{{display:flex;flex-wrap:wrap;gap:6px;margin:6px 0}}
    .meta span{{font-size:12px;padding:1px 7px;border-radius:4px;background:rgba(255,255,255,.06);color:var(--muted)}}
    .traits{{margin:4px 0;font-size:12px;color:var(--gold)}}
    .effect{{margin:6px 0 0;font-size:13px;color:var(--ink);word-break:break-word}}
    .flavor{{margin:6px 0 0;font-size:12px;color:var(--muted);font-style:italic}}
    .pager{{display:flex;flex-wrap:wrap;justify-content:space-between;gap:12px;margin-top:28px;padding-top:18px;border-top:1px solid var(--line);font-size:14px}}
    .all-series{{margin-top:28px;padding-top:18px;border-top:1px solid var(--line)}}
    .all-series h2{{font-size:16px;margin:0 0 12px;color:var(--gold2)}}
    .series-pills{{display:flex;flex-wrap:wrap;gap:7px}}
    .series-pills a{{font-size:12px;padding:4px 9px;border-radius:6px;border:1px solid var(--line);background:var(--panel);color:var(--ink)}}
    .series-pills a.current{{border-color:var(--gold);color:var(--gold2);font-weight:700}}
    .series-pills small{{color:var(--muted)}}
    footer{{margin-top:28px;font-size:12px;color:var(--muted);text-align:center}}
    @media (max-width:520px){{.list{{grid-template-columns:1fr}}.card-row{{grid-template-columns:76px minmax(0,1fr)}}.thumb img,.no-art{{width:76px;height:106px}}}}
  </style>
</head>
<body>
  <div class="wrap">
    <nav class="crumb" aria-label="面包屑">
      <a href="/">永恒之轮卡查（全库 {total_count:,} 张）</a>
      <span>/</span>
      <span>{esc(series)} 系列</span>
    </nav>
    <header>
      <h1>{esc(series)} 系列卡牌图鉴</h1>
      <p class="lead">共收录 {count} 张卡牌（{esc(type_summary)}）。点击任意卡牌可进入交互式卡查查看高清原图与更多筛选条件。</p>
      <div class="actions">
        <a class="btn" href="/?series={esc(series, quote=True)}">在交互式卡查中筛选 {esc(series)} →</a>
        <a class="btn btn-ghost" href="/">返回全库搜索</a>
      </div>
    </header>
    <main class="list">{"".join(card_items)}</main>
    <nav class="pager" aria-label="系列翻页">{" ".join(pager)}</nav>
    <section class="all-series" aria-label="全部系列索引">
      <h2>全部系列（{len(all_series)} 个系列 · {total_count:,} 张卡牌）</h2>
      <div class="series-pills">{all_links}</div>
    </section>
    <footer>永恒之轮 · 独立公开卡查 · 扫描卡面含识别文字，点击卡面可查看完整原图核字。</footer>
  </div>
</body>
</html>
"""


def generate_seo_assets(catalog: list[dict], source_dir: Path, output_dir: Path) -> dict:
    """Generate prerendered series pages, robots.txt, sitemap.xml, IndexNow key and inject home SEO."""
    today = datetime.date.today().isoformat()
    by_series: dict[str, list[dict]] = collections.defaultdict(list)
    for item in catalog:
        s = str(item.get("series") or "OTHER").strip() or "OTHER"
        by_series[s].append(item)

    series_order = sorted(by_series.keys(), key=_natural_series_key)
    all_series = [(s, len(by_series[s])) for s in series_order]
    total_cards = len(catalog)
    total_series = len(all_series)
    ver_tags = _verification_tags(source_dir)

    # 1. Inject SEO head and static series index into home index.html
    home_ld = {
        "@context": "https://schema.org",
        "@graph": [
            {
                "@type": "WebSite",
                "name": SITE_NAME,
                "url": f"{PUBLIC_ORIGIN}/",
                "inLanguage": "zh-CN",
                "description": f"《永恒之轮》全系列公开卡牌查询与实卡图鉴，收录 {total_series} 个系列、{total_cards:,} 张卡牌。",
                "potentialAction": {
                    "@type": "SearchAction",
                    "target": f"{PUBLIC_ORIGIN}/?q={{search_term_string}}",
                    "query-input": "required name=search_term_string",
                },
            },
            {
                "@type": "CollectionPage",
                "name": SITE_NAME,
                "url": f"{PUBLIC_ORIGIN}/",
                "inLanguage": "zh-CN",
                "numberOfItems": total_cards,
            },
        ],
    }
    raw_home_ld = json.dumps(home_ld, ensure_ascii=False, separators=(",", ":")).replace("</", "<\\/")
    home_desc = f"《永恒之轮》公开卡牌查询与实卡图鉴，收录 {total_series} 个系列共 {total_cards:,} 张卡牌，支持按卡名、编号、效果、特征、属性筛选与原图查看。"
    head_parts = [
        '<meta name="robots" content="index, follow, max-image-preview:large">',
        f'<link rel="canonical" href="{PUBLIC_ORIGIN}/">',
        '<meta property="og:type" content="website">',
        f'<meta property="og:site_name" content="{html.escape(SITE_NAME, quote=True)}">',
        '<meta property="og:locale" content="zh_CN">',
        '<meta property="og:title" content="永恒之轮 · 实卡图鉴与公开卡查">',
        f'<meta property="og:description" content="{html.escape(home_desc, quote=True)}">',
        f'<meta property="og:url" content="{PUBLIC_ORIGIN}/">',
        f'<meta property="og:image" content="{OG_IMAGE}">',
        '<meta property="og:image:width" content="1200">',
        '<meta property="og:image:height" content="630">',
        '<meta property="og:image:alt" content="永恒之轮代表实卡封面图">',
        '<meta name="twitter:card" content="summary_large_image">',
        '<meta name="twitter:title" content="永恒之轮 · 实卡图鉴与公开卡查">',
        f'<meta name="twitter:description" content="{html.escape(home_desc, quote=True)}">',
        f'<meta name="twitter:image" content="{OG_IMAGE}">',
        f'<script type="application/ld+json">{raw_home_ld}</script>',
    ]
    if ver_tags:
        head_parts.insert(0, ver_tags)

    series_links = "".join(
        f'<a href="/series/{html.escape(s, quote=True)}/"><span>{esc_s}</span><small>{n} 张</small></a>'
        for s, n in all_series
        for esc_s in (html.escape(s),)
    )
    series_section = (
        f'<section class="series-seo-index" aria-label="按系列浏览卡牌">'
        f'<div class="section-heading"><div><p class="eyebrow">SERIES DIRECTORY</p>'
        f'<h2>按系列浏览（{total_series} 个系列 · {total_cards:,} 张卡牌）</h2></div></div>'
        f'<p class="view-note">每个系列均提供独立静态图鉴页，便于直接查阅与搜索引擎收录；点击卡名可回到交互式卡查筛选。</p>'
        f'<div class="series-seo-grid">{series_links}</div>'
        f'</section>'
    )

    index_path = output_dir / "index.html"
    index_html = index_path.read_text(encoding="utf-8")
    index_html = index_html.replace(
        '<meta name="description" content="《永恒之轮》公开卡牌查询：搜索卡名、编号、卡文与特征，按系列、类型和属性筛选。">',
        f'<meta name="description" content="{html.escape(home_desc, quote=True)}">',
    )
    index_html = index_html.replace("</head>", "  " + "\n  ".join(head_parts) + "\n</head>", 1)
    index_html = index_html.replace('<span class="scope-number" id="record-count">载入中</span>', f'<span class="scope-number" id="record-count">{total_cards:,}</span>')
    index_html = index_html.replace('<span class="scope-note" id="scope-note">正在读取卡牌资料</span>', f'<span class="scope-note" id="scope-note">覆盖 {total_series} 个系列</span>')
    index_html = index_html.replace("</main>", f"      {series_section}\n    </main>", 1)
    index_path.write_text(index_html, encoding="utf-8")

    # 2. Generate prerendered static series pages (+ .gz)
    series_dir = output_dir / "series"
    series_dir.mkdir(parents=True, exist_ok=True)
    for idx, s in enumerate(series_order):
        prev_s = series_order[idx - 1] if idx > 0 else None
        next_s = series_order[idx + 1] if idx + 1 < len(series_order) else None
        page_dir = series_dir / s
        page_dir.mkdir(parents=True, exist_ok=True)
        html_bytes = _series_page_html(
            s, by_series[s], all_series, prev_s, next_s, total_cards, ver_tags
        ).encode("utf-8")
        (page_dir / "index.html").write_bytes(html_bytes)
        (page_dir / "index.html.gz").write_bytes(gzip.compress(html_bytes, compresslevel=9))

    # 3. Copy og-cover.jpg if present
    og_src = source_dir / "og-cover.jpg"
    if og_src.is_file():
        (output_dir / "og-cover.jpg").write_bytes(og_src.read_bytes())

    # 4. Generate sitemap.xml
    ET.register_namespace("", "http://www.sitemaps.org/schemas/sitemap/0.9")
    ns = "{http://www.sitemaps.org/schemas/sitemap/0.9}"
    urlset = ET.Element(ns + "urlset")
    home_entry = ET.SubElement(urlset, ns + "url")
    ET.SubElement(home_entry, ns + "loc").text = f"{PUBLIC_ORIGIN}/"
    ET.SubElement(home_entry, ns + "lastmod").text = today
    ET.SubElement(home_entry, ns + "changefreq").text = "weekly"
    ET.SubElement(home_entry, ns + "priority").text = "1.0"
    for s, n in all_series:
        entry = ET.SubElement(urlset, ns + "url")
        ET.SubElement(entry, ns + "loc").text = f"{PUBLIC_ORIGIN}/series/{s}/"
        ET.SubElement(entry, ns + "lastmod").text = today
        ET.SubElement(entry, ns + "changefreq").text = "monthly"
        ET.SubElement(entry, ns + "priority").text = "0.8" if n >= 30 else "0.6"
    ET.ElementTree(urlset).write(output_dir / "sitemap.xml", encoding="utf-8", xml_declaration=True)

    # 5. Generate robots.txt
    robots = (
        "User-agent: *\n"
        "Allow: /\n"
        "Disallow: /cards.json\n"
        "Disallow: /scans.json\n"
        "Disallow: /build_manifest.json\n"
        "Disallow: /site.sha256\n"
        f"Sitemap: {PUBLIC_ORIGIN}/sitemap.xml\n"
    )
    (output_dir / "robots.txt").write_text(robots, encoding="utf-8")

    # 6. Copy IndexNow key file
    key_src = source_dir / "indexnow-key.txt"
    key_val = ""
    if key_src.is_file():
        key_val = key_src.read_text(encoding="utf-8").strip()
        if key_val:
            (output_dir / f"{key_val}.txt").write_text(key_val + "\n", encoding="utf-8")

    return {
        "seo_series_pages": total_series,
        "sitemap_urls": total_series + 1,
        "indexnow_key": bool(key_val),
    }
