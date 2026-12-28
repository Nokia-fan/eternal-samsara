#!/usr/bin/env python3
"""本机 Chromium 检查。需要 Python Playwright 和已安装的 chromium。"""
from __future__ import annotations

import argparse
import json
import shutil
from pathlib import Path
from urllib.parse import unquote

from playwright.sync_api import sync_playwright

ROOT = Path(__file__).resolve().parents[2]
REPORT = ROOT / "deliverables" / "M2M3逐卡检验" / "index.html"


def run(path: Path, images: Path | None) -> None:
    errors = []
    if images:
        images.mkdir(parents=True, exist_ok=True)
    with sync_playwright() as api:
        executable = shutil.which("chromium") or shutil.which("chromium-browser")
        browser = api.chromium.launch(executable_path=executable, headless=True,
                                      args=["--disable-gpu", "--renderer-process-limit=2", "--disable-dev-shm-usage"])
        try:
            page = browser.new_page(viewport={"width": 1340, "height": 912}, locale="zh-CN")
            page.on("pageerror", lambda exc: errors.append(str(exc)))
            page.on("requestfailed", lambda req: errors.append(req.url))
            page.goto(path.resolve().as_uri() + "#M2-50")
            page.wait_for_selector("#hero h2", timeout=10000)
            table = page.evaluate('JSON.parse(document.getElementById("data").textContent)')
            expected = table["total"]
            assert len(table["cards"]) == expected["prints"] == 242
            assert page.locator("#catalog a").count() == 242
            assert page.locator("#hero .id").inner_text() == "M2-50"
            original = page.locator("#hero .links a", has_text="v3.3 实拍")
            assert original.count() == 1
            taken = Path(unquote(original.get_attribute("href")))
            assert taken.stem == "M2-50" and taken.is_file()
            assert page.locator("#hero img").evaluate("e => e.complete && e.naturalWidth > 0")
            assert page.locator("#panel .case").count() > 0
            if images:
                page.screenshot(path=images / "desktop.png")
            page.locator("#next").click()
            assert page.locator("#hero .id").inner_text() == "M2-51"
            page.locator("#prev").click()
            page.locator("#series").select_option("M3")
            assert page.locator("#catalog a").count() == 120
            page.locator("#filter").select_option("mid")
            assert page.locator("#catalog a").count() == 5
            page.locator("#reset").click()
            page.locator("#q").fill("生灵涂炭")
            assert page.locator('#catalog [data-key="M2-106"]').count() == 1
            page.locator('#catalog [data-key="M2-106"]').click()
            page.locator('[data-tab="front"]').click()
            assert "未注册" in page.locator("#panel").inner_text()
            page.locator('[data-tab="source"]').click()
            assert "2404" in page.locator("#panel").inner_text()
            page.locator("#q").fill("M3-120")
            assert page.locator("#catalog a").count() == 0
            page.locator("#reset").click()
            page.set_viewport_size({"width": 375, "height": 800})
            page.locator("#pick").select_option("M3-97")
            page.locator('[data-tab="touch"]').click()
            assert "M3-97." in page.locator("#panel").inner_text()
            page.locator('[data-tab="trials"]').click()
            page.evaluate("window.scrollTo(0,0)")
            page.wait_for_function('document.querySelector("#hero img").naturalWidth > 0')
            page.evaluate('document.querySelector("#hero img").decode()')
            page.evaluate('new Promise(r=>requestAnimationFrame(()=>requestAnimationFrame(r)))')
            if images:
                page.screenshot(path=images / "mobile.png")
            # 仅渲染离线 HTML 中的数据，不重新运行引擎或系统浏览器。
            result = page.evaluate("""async () => {
                const failures=[], total={trials:0, front:0, plans:0};
                for (const c of cards) {
                    current=c; active="trials"; draw();
                    try { await document.querySelector("#hero img").decode(); }
                    catch { failures.push("归档图 "+c.id); }
                    const n=document.querySelectorAll("#panel .case").length;
                    if(n!==c.cases.length) failures.push("缺试次 "+c.id);
                    total.trials+=n;
                    for (const [fn,key,selector] of [[front,"front","tbody tr"],[touch,"plans",".case"],[source,"source",null]]) {
                        document.getElementById("panel").innerHTML=fn(c);
                        if(selector)total[key]+=document.querySelectorAll("#panel "+selector).length;
                        if(document.documentElement.scrollWidth>innerWidth+1) failures.push("横向溢出 "+c.id+" "+key);
                    }
                }
                return {total,failures};
            }""")
            assert result["total"] == dict(trials=expected["trials"], front=expected["front"], plans=expected["ui_plans"])
            errors.extend(result["failures"])
            assert not errors, errors[:6]
            print(json.dumps(result, ensure_ascii=False))
        finally:
            browser.close()


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--page", type=Path, default=REPORT)
    parser.add_argument("--images", type=Path)
    args = parser.parse_args()
    run(args.page, args.images)
