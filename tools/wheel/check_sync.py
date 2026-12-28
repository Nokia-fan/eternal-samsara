"""Two independent browser profiles on loopback, production login and save handlers."""
from pathlib import Path
import os
import secrets
import tempfile
from playwright.sync_api import sync_playwright
from check_web import serve


def check(browser, url):
    secret = secrets.token_hex(18)
    alerts, errors = [], []
    def login(mobile):
        page = browser.new_page(is_mobile=mobile, has_touch=mobile)
        page.on('dialog', lambda d: (alerts.append(d.message), d.dismiss()))
        page.on('pageerror', lambda e: errors.append(str(e)))
        page.set_default_timeout(5000)
        page.goto(url + '/wheel/')
        page.locator('input').fill(secret)
        page.locator('button').click()
        page.wait_for_function("typeof ewMutateDecks === 'function'")
        return page

    def save(page, name, card):
        with page.expect_response(lambda r: r.url.endswith('/save') and r.status == 204):
            assert page.evaluate("""([name,card])=>ewMutateDecks(
                card ? {[name]:{name,main:[card],extra:[],side:[]}} : {}, card ? [] : [name])""", [name,card])

    def refresh(page, count):
        page.evaluate("dispatchEvent(new Event('focus'))")
        page.wait_for_function(f"Object.keys(ewReadDecks()).length === {count}")

    phone, pc = login(True), login(False)
    save(phone,'飞马','S11-A04')
    save(pc,'信风','G1-25')
    refresh(phone,2)
    save(phone,'飞马','S11-A07')
    save(pc,'飞马','S11-A03')
    refresh(phone,3)
    assert sorted(phone.evaluate("Object.values(ewDecks).map(d=>d.main[0])")) == ['G1-25','S11-A03','S11-A07']
    save(pc,'信风',None)
    refresh(phone,2)
    assert phone.evaluate("!ewDecks['信风']")
    with pc.expect_response(lambda r: r.status == 204 and r.url.endswith('/save')):
        pc.evaluate("""ewSave('{"G1-01":1}')""")
    save(phone,'三国','M13-19')
    phone.context.set_offline(True)
    phone.evaluate("ewMutateDecks({离线:{main:['G1-01']}},[])")
    phone.wait_for_timeout(250)
    phone.context.set_offline(False)
    phone.reload()
    refresh(pc,4)
    assert pc.evaluate("ewDecks['离线'].main[0]==='G1-01'")
    pc.reload()
    assert pc.evaluate("ewAlbum['G1-01']===1 && Object.keys(ewDecks).length===4")
    assert not errors, errors
    assert any('副本' in a for a in alerts), alerts
    print('PASS 双端合并、同名副本、删除、收藏冲突、断网重连与重载')


if __name__ == '__main__':
    with tempfile.TemporaryDirectory() as folder, sync_playwright() as pw:
        web = Path(folder)
        (web/'index.html').write_text('<script src="index.js"></script>')
        (web/'index.js').touch()
        os.environ.setdefault('GODOT', 'godot')
        with serve(web,web) as (url,_):
            browser = pw.chromium.launch(executable_path=os.environ.get('CHROME','/usr/bin/chromium'))
            check(browser,url)
            browser.close()
