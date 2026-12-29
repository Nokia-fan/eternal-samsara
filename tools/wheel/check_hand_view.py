"""Chromium touch checks for the local-only hand viewer inside an online choice."""
import json
from pathlib import Path

from playwright.sync_api import sync_playwright

web = Path(__file__).resolve().parent / "web"
source = "const theme=" + json.dumps((web / "rooms.css").read_text()) + ";\n"
source += "\n".join((web / name).read_text() for name in ["client.js", "battle.js", "lobby.js"])
source += """
document.body.append(dialog)
dialog.showModal()
const side = {attack:[{},{},{}],defense:[{},{},{}],mana:[],extraCount:0,graveyard:[],removed:[],
    magic:[],formation:{},hp:30,deck:44,handCount:1}
window.sample = (seat,actor,step,version) => receive({version,room:{playing:true,number:123,seat,
    seats:['甲','乙'],away:[],watching:0,game:{turn:3,actor,active:0,step,
    prompt:'即将进入战斗阶段，是否让出优先权？',sides:[0,1].map(p=>({...side,hand:p===seat?
        [{id:'M1-04',name:'炎马斥候',hasArt:false,effect:'瞬间',cost:'火'}]:[]})),
    chain:[], actions:[{kind:'pass',text:'让出优先权'},{kind:'skill',text:'选择第二个目标'}]}}})
"""


def check(page):
    page.route("https://example.test/**", lambda r: r.fulfill(body="<body></body>",content_type="text/html"))
    page.goto("https://example.test/")
    page.evaluate("()=>{" + source + "\n}")
    panel = page.locator(".sheet:not(.hand-view)")
    hand = page.locator(".hand-view")
    for seat in (0, 1):
        step = 1 + seat * 2
        page.evaluate(f"sample({seat},{seat},{step},{step})")
        assert panel.locator(".cmd-pass").is_visible()
        panel.locator('[data-do="choices"]').tap()
        panel.locator('[data-do="inspect-hand"]').tap()
        hand.locator(".pile-card").tap()
        assert "瞬间" in hand.inner_text() and not hand.locator('[data-do="play"]').count()
        hand.locator('[data-do="close-hand"]').tap()
        assert panel.locator(".cmd-skill").get_attribute("data-step") == str(step)
        panel.locator('[data-do="inspect-hand"]').tap()
        page.evaluate(f"sample({seat},{1-seat},{step+1},{step+1})")
        assert not hand.count() and not panel.is_visible()
    page.evaluate("sample(-1,1,5,5)")
    assert not page.locator('[data-do="inspect-hand"]').count()


if __name__ == "__main__":
    with sync_playwright() as pw:
        browser = pw.chromium.launch(executable_path="/usr/bin/chromium")
        for width,height in ((390,844),(1280,720)):
            tab = browser.new_page(viewport={"width":width,"height":height},has_touch=True)
            tab.set_default_timeout(4000)
            check(tab)
            tab.close()
        browser.close()
    print("PASS online hand inspection, touch, return, step changes and spectator")
