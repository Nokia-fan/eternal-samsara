"""Run with Python Playwright and Chromium from any directory."""
from pathlib import Path
import csv
import json
from playwright.sync_api import sync_playwright

root = Path(__file__).resolve().parent
with sync_playwright() as pw:
    browser = pw.chromium.launch(executable_path='/usr/bin/chromium')
    for series, total in [('M1',148), ('M8',100)]:
        folder = root / series.lower()
        data = json.loads((folder/'cards.json').read_text())
        page = browser.new_page(viewport={'width':1360,'height':910})
        errors = []
        page.on('pageerror',lambda e: errors.append(str(e)))
        page.set_default_timeout(4000)
        page.goto((folder/(series+'.html')).as_uri())
        assert not errors, errors
        assert page.locator('.card').count()==len(data)
        assert page.locator('.art img').count()==total
        page.evaluate('Promise.all([...document.querySelectorAll(".art img")].map(i=>i.decode())).then(()=>true)')
        assert data == page.evaluate('cards.map(({image,...rest})=>rest)')
        if series=='M1':
            with (folder/'M1.csv').open(encoding='utf-8-sig',newline='') as f:
                rows=list(csv.DictReader(f))
            assert len(rows)==150
            assert all(r['卡面效果']==(c['effect'] or '') for r,c in zip(rows,data))
            assert {c['id'] for c in data if not c['effect']}=={'M1-147','M1-148'}
            for q,count in [('三次攻击',1),('灵石',3),('反抗军',11),('38',1)]:
                page.fill('#q',q)
                assert page.locator('.card').count()==count,q
            assert '巨颚' in page.inner_text('#grid')
            page.click('#reset')
            page.select_option('#fx','变幻')
            assert page.locator('.card').count()==14
            page.click('#reset')
            page.fill('#q','149')
            page.click('.card')
            assert '圣骸' in page.inner_text('#info')
        else:
            page.select_option('#tag','星武装机')
            assert page.locator('.card').count()==4
            page.click('.card:has-text("七杀")')
        page.keyboard.press('ArrowRight')
        page.keyboard.press('Escape')
        page.click('#reset')
        page.set_viewport_size({'width':390,'height':844})
        page.locator('.card').first.click()
        assert page.evaluate('document.documentElement.scrollWidth<=390')
        assert not errors,errors
        print(series,total,'OK')
        page.close()
    browser.close()
