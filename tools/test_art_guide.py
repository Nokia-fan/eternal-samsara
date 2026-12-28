#!/usr/bin/env python3
"""Test the generated file:// guide using Chromium and Playwright. No external requests."""
import argparse
from pathlib import Path
import shutil
from urllib.parse import urljoin
from playwright.sync_api import sync_playwright

ROOT = Path(__file__).resolve().parents[1]
INDEX = ROOT / "deliverables/画册/index.html"


def verify(browser, width, height, index, output, thorough):
    touch = width <= 760
    page = browser.new_page(viewport={"width": width, "height": height}, has_touch=touch,
                            reduced_motion="reduce", locale="zh-CN")
    errors = []
    page.on("pageerror", lambda error: errors.append(str(error)))
    # Fast navigation can cancel an earlier request. The full test decodes each image independently.
    page.on("requestfailed", lambda req: errors.append(req.url + " " + str(req.failure))
            if not (req.failure == "net::ERR_ABORTED" and req.resource_type == "image") else None)
    page.route("https://**", lambda route: route.abort())
    page.set_default_timeout(12000)

    def click(selector):
        target = page.locator(selector).first
        if touch:
            target.tap()
        else:
            target.click()

    def check(selector="body"):
        metrics = page.locator(selector).evaluate("(el)=>[el.scrollWidth,el.clientWidth]")
        assert metrics[0] <= metrics[1]+2, (selector, metrics, width)
        assert not errors, errors[:3]

    def shot(key):
        if output:
            page.evaluate("() => document.fonts.ready")
            page.evaluate("() => Promise.all([...document.images].filter(i=>i.currentSrc && i.complete).map(i=>i.decode()))")
            page.screenshot(path=str(output / f"guide-{width}-{key}.png"))

    page.goto(index.resolve().as_uri(), wait_until="load")
    page.wait_for_selector("#grid .tile")
    # A portable copy starts with a redirect from 打开画册.html.
    arc = urljoin(page.url, "萨卡篇.html")
    suffix = ".webp" if page.evaluate("lite") else ".png"
    assert not errors, errors
    assert page.locator("#grid .tile").count() == 113
    page.locator("#art").evaluate("img=>img.decode()")
    assert page.locator("h1").inner_text() == "地劫与怀表"
    check()
    shot("start")
    click("#openImage")
    click("#zoomToggle")
    assert page.evaluate("zoomSpace.scrollWidth > zoomSpace.clientWidth")
    click("#zoom .close")
    click("#sections button:has-text('画中所见')")
    click("#copy .idLink")
    assert "M10-52" in page.locator("#details").inner_text()
    assert "地劫" in page.locator("#pairNote").inner_text()
    click("#pairToggle")
    assert not page.is_visible("#pair")
    click("#pairToggle")
    click("#pairZoom")
    assert page.locator("#large").get_attribute("src").endswith("stories/dijie" + suffix)
    click("#zoom .close")
    click("#cardNext")
    assert page.is_visible("#pair")
    click("#cardPrev")
    click("#detail .close")
    click(".sheet-link")
    page.wait_for_url("**#dijie")
    for key, token in (("dijie", "地劫"), ("finis", "菲尼斯"), ("sisi", "小树枝")):
        click(f'nav a[href="#{key}"]')
        page.locator("#view-" + key).wait_for(state="visible")
        shown = page.locator("article:visible")
        assert shown.count() == 1 and token in shown.inner_text()
        assert shown.locator(".prints a").count() == 3
        page.evaluate("Promise.all([...document.images].map(i=>i.decode()))")
        check()
        if output:
            page.screenshot(path=str(output / f"guide-{width}-sheet-{key}.png"), full_page=True)
    click("article:visible .story")
    page.wait_for_url("**#stories/trio")
    assert "再会反抗军" in page.locator("h1").inner_text()
    click("#filters button:has-text('包装与盒绘')")
    assert page.locator("#grid .tile").count() == 60
    page.fill("#query", "地劫")
    assert 2 <= page.locator("#grid .tile").count() <= 5
    click('[data-key="packs/m10"]')
    click("#railLabel")
    page.locator("#pairArt").evaluate("img=>img.decode()")
    assert page.is_visible("#detail.portrait.compare")
    check("#detail .dbody")
    shot("vertical")
    click("#detail .close")
    click('[data-key="boxes/m10"]')
    page.locator("#art").evaluate("img=>img.decode()")
    assert page.locator("#art").get_attribute("src").endswith("boxes-m10" + suffix)
    click("#views button:has-text('原画')")
    page.locator("#art").evaluate("img=>img.decode()")
    click("#views button:has-text('陈列盒')")
    page.locator("#art").evaluate("img=>img.decode()")
    click("#sections button:has-text('包装')")
    click("#copy button")
    assert "盒顶" in page.locator("#zoomTitle").inner_text()
    page.locator("#large").evaluate("img=>img.decode()")
    page.keyboard.press("Escape")
    click("#sections button:has-text('复核')")
    page.evaluate("window.scrollTo(0,0)")
    check()
    shot("box")
    click("#toOrigins")
    assert page.locator("#bannerList .banner").count() == 9
    click("#bannerList .banner:nth-child(3) button")
    assert "M8-55" in page.locator("#details").inner_text()
    check("#detail .dbody")
    click("#detail .close")
    click("#origins .close")
    click("#toRegistry")
    page.fill("#printQuery", "M6-68")
    assert page.locator("#printResults button").count() == 2
    click("#printResults button")
    assert not page.is_visible("#pairToggle")
    assert "罪状" in page.locator("#details").inner_text()
    click("#cardNext")
    assert "安桃丝" in page.locator("#details").inner_text()
    click("#detail .close")
    page.fill("#printQuery", "加雷思")
    assert page.locator("#printResults button").count() >= 1
    page.fill("#printQuery", "fr")
    assert page.locator("#printResults .listrow img").count() == 17
    assert "十六人登岛" in page.locator("#printResults .note").inner_text()
    page.locator("#printResults img").first.evaluate("img=>img.decode()")
    check("#printResults")
    shot("readers")
    page.fill("#printQuery", "F·R 彩芽")
    assert page.locator("#printResults button").count() == 1
    click("#printResults button")
    assert "电影一行" in page.locator("#details").inner_text()
    click("#detail .close")
    page.select_option("#status", label="仅据数字版")
    assert page.locator("#printResults button").count() == 0
    assert "没有匹配" in page.locator("#printResults").inner_text()
    page.fill("#printQuery", "f.r")
    assert page.locator("#printResults button").count() == 2
    click("#registry .close")
    click("#home")
    for keyword, key in (("菲尼斯", "stories/rivals"), ("丝丝美", "stories/trio")):
        page.fill("#query", keyword)
        assert page.locator(f'#grid [data-key="{key}"]').count() == 1
    page.fill("#query", "")
    click("#filters button:has-text('故事')")
    assert page.locator("#grid .tile").count() == 36
    click('[data-key="heroes/phantom"]')
    click("#links button:has-text('F·R')")
    assert page.locator("#printResults button").count() == 17
    click("#printResults button:has-text('M12-17')")
    assert "第二王女" in page.locator("#details").inner_text()
    click("#cardNext")
    assert "尤姬奥" in page.locator("#details").inner_text()
    click("#detail .close")
    click("#registry .close")
    click('[data-key="stories/valley"]')
    assert "龙王辰轩" in page.locator("#copy").inner_text()
    assert page.locator("#links a[href*='jjwxc.net']").count() == 2
    click('[data-key="boxes/sd"]')
    assert "走马灯" in page.locator("h1").inner_text()
    click("#sections button:has-text('包装')")
    click("#copy button:has-text('拼图')")
    assert "拼图" in page.locator("#zoomTitle").inner_text()
    click("#zoom .close")
    click("#sections button:has-text('故事')")
    assert page.locator("#art").get_attribute("src").endswith("boxes/sd" + suffix)
    check()
    click('[data-key="chapters/awakening"]')
    assert "一道盾" in page.locator("h1").inner_text()
    page.evaluate("window.scrollTo(0,0)")
    check()
    if thorough:
        # Force the same views used by navigation, including images normally below the fold.
        report = page.evaluate("""async () => {
            let count=0, failures=[];
            const check = async (name, node) => {
              try{await node.decode();if(node.naturalWidth<50)throw new Error('small image')}
              catch(err){failures.push(name+': '+err)}
              count++;
            };
            for(const k of all){
              select(k,false,'画中所见');
              await check(k,$('art'));
              const matches=(w,h)=>$('art').naturalWidth===w && $('art').naturalHeight===h;
              if(!matches(...items[k].dims))failures.push(k+' art size');
              if(items[k].pack.file){
                showArt('pack');await check(k+' package',$('art'));
                if(!matches(items[k].pack.width,items[k].pack.height))failures.push(k+' package size');
                const img=new Image();img.src="previews/"+items[k].pack.file.replace(".png",".webp");await check(k+' preview',img);
              }
              for(const name of ['body','#page','#selected','#caption','#rail']){
                const node=document.querySelector(name);
                if(node.scrollWidth>node.clientWidth+2)failures.push(k+' '+name+' '+node.scrollWidth);
              }
            }
            for(const id of Object.keys(cards)){
              const img=new Image();img.src=path.print(id);await check(id,img);
            }
            return {count,failures};
        }""")
        assert not report["failures"], report["failures"][:12]
        print("decoded", report["count"], "illustrations, products and prints")
    check()
    page.goto(arc)
    assert page.locator(".spread").count() == 6
    page.evaluate("Promise.all([...document.images].map(i=>i.decode()))")
    check()
    shot("saka")
    click(".spread")
    assert page.locator("#position").inner_text() == "01 / 6"
    assert page.locator("#grid .tile").count() == 6
    assert "阵前的旧友" in page.locator("h1").inner_text()
    click("#sections button:has-text('画中所见')")
    assert "菲尼斯" in page.locator("#copy").inner_text()
    click("#copy .idLink:has-text('M2-51')")
    assert "菲尼斯" in page.locator("#pairNote").inner_text()
    page.locator("#pairArt").evaluate("img=>img.decode()")
    page.locator("#cardImg").evaluate("img=>img.decode()")
    shot("finis")
    check("#detail .dbody")
    click("#detail .close")
    click("#prev")
    assert page.locator("#position").inner_text() == "06 / 6"
    assert "再会反抗军" in page.locator("h1").inner_text()
    click("#sections button:has-text('画中所见')")
    names = page.locator("#copy").inner_text()
    assert all(term in names for term in ("丝丝美", "M1-81", "凯文", "雅克", "G2-100"))
    click("#railLabel")
    assert "金色大剑" in page.locator("#pairNote").inner_text()
    page.locator("#pairArt").evaluate("img=>img.decode()")
    page.locator("#cardImg").evaluate("img=>img.decode()")
    shot("sword")
    click("#detail .close")
    click("#copy .idLink:has-text('G2-100')")
    assert "小树枝" in page.locator("#pairNote").inner_text()
    click("#detail .close")
    click("#next")
    click("#next")
    assert "手扶着陶壶" in page.locator("#copy").inner_text()
    assert page.url.endswith("#saka/stories/village")
    page.reload()
    assert page.locator("#position").inner_text() == "02 / 6"
    check()
    click('.editions a[href="包装图录.html"]')
    page.locator("#main .product").first.wait_for(state="visible")
    assert page.locator(".product").count() == 60
    assert page.locator("#main .product").count() == 14
    assert page.locator("#cases .product").count() == 8
    page.evaluate('Promise.all([...document.images].map(i=>{i.loading="eager";return i.decode()}))')
    assert page.locator("nav a").evaluate_all(
        "tabs=>tabs.every(x=>x.scrollWidth<=x.clientWidth+1 && x.offsetHeight>=48)")
    check()
    shot("lineup")
    click('nav a[href="#cases"]')
    page.locator("#cases").scroll_into_view_if_needed()
    click('a[href$="boxes/m10"]')
    page.wait_for_url("**#package/boxes/m10")
    page.locator("#art").evaluate("img=>img.decode()")
    assert page.locator("#art").get_attribute("src").endswith("boxes-m10" + suffix)
    assert page.locator("#grid .tile").count() == 60
    click("#next")
    assert page.url.endswith("#package/boxes/m11")
    page.reload()
    page.locator("#art").evaluate("img=>img.decode()")
    assert page.locator("#art").get_attribute("src").endswith("boxes-m11" + suffix)
    check()
    print(f"PASS {width}×{height}, {'touch' if touch else 'mouse'}")
    page.close()


def export_plates(browser, index, out):
    """Render the actual reader's six reference spreads at twice the CSS resolution."""
    out.mkdir(parents=True, exist_ok=True)
    page = browser.new_page(viewport={"width": 1440, "height": 860}, device_scale_factor=2,
                            reduced_motion="reduce", locale="zh-CN")
    page.route("https://**", lambda route: route.abort())
    page.goto(index.resolve().as_uri())
    page.wait_for_selector("#grid .tile")
    base = page.url

    def show(name):
        page.goto(urljoin(base, name))
        page.evaluate("() => document.fonts.ready")
        page.evaluate('Promise.all([...document.images].map(i=>{i.loading="eager";return i.decode()}))')

    def save(title):
        page.screenshot(path=str(out / (title + ".png")), full_page=True)

    show("造型对照.html")
    for key, title in (("finis", "菲尼斯对照"), ("sisi", "丝丝美金剑对照"), ("dijie", "地劫对照")):
        page.locator(f'nav a[href="#{key}"]').click()
        page.locator("#view-" + key).wait_for(state="visible")
        save(title)
    page.set_viewport_size({"width": 1440, "height": 900})
    show("萨卡篇.html")
    save("萨卡篇六幅")
    show("包装图录.html")
    page.add_style_tag(content="""
        nav,footer,.info{display:none}
        header{border-bottom:1px solid var(--line)}
        section+section{border-top:0}
        body{min-height:0}
        section{padding-bottom:2.5vw}
    """)
    for key, title in (("main", "M1至M14包装一览"), ("cases", "八款陈列盒")):
        page.evaluate("key=>document.querySelectorAll('section').forEach(s=>s.hidden=s.id!==key)", key)
        assert page.locator("section:visible").count() == 1
        save(title)
    page.close()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--index", type=Path, default=INDEX)
    parser.add_argument("--shots", type=Path)
    parser.add_argument("--plates", type=Path, help="write six high-resolution overview PNGs after the tests")
    parser.add_argument("--all", action="store_true", help="decode all referenced pictures")
    args = parser.parse_args()
    if args.shots:
        args.shots.mkdir(parents=True, exist_ok=True)
    with sync_playwright() as pw:
        browser = pw.chromium.launch(executable_path=shutil.which("chromium"))
        for width, height in [(1440, 900), (390, 844), (960, 540), (768, 1024), (320, 568)]:
            verify(browser, width, height, args.index, args.shots, args.all and width in (1440, 390))
        if args.plates:
            export_plates(browser, args.index, args.plates)
        browser.close()


if __name__ == "__main__":
    main()
