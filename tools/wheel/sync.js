(() => {
let [profile, albumText, revision, decksText] = PLAYER_DATA;
window.ewProfile = profile;
window.ewAlbum = JSON.parse(albumText || '{}');
let cloud = JSON.parse(decksText || '{}'), cloudAlbum = window.ewAlbum;
let queue = Promise.resolve(), pulling = false, warned = false;
const prefix = 'ew_pending_v2_' + profile + '_';
const pending = new Map();
try {
    for (const key of Object.keys(localStorage).filter(k=>k.startsWith(prefix)).sort())
        pending.set(key, JSON.parse(localStorage.getItem(key)));
} catch {}
function overlay() {
    const decks = {...cloud};
    for (const edits of pending.values())
        for (const {name,value} of edits)
            if (value === null) delete decks[name]; else decks[name] = value;
    window.ewDecks = decks;
}
overlay();
async function post(action,data) {
    const response = await fetch('/wheel/'+action,{method:'POST',headers:{'Content-Type':'application/json'},
        body:JSON.stringify(data),keepalive:true,signal:AbortSignal.timeout(15000)});
    if (!response.ok) throw Object.assign(Error('sync'),{status:response.status});
    return response;
}
async function read() {
    const response = await post('save',{id:profile,read:true});
    const state = await response.json();
    revision = state.rev;
    cloud = state.decks;
    cloudAlbum = state.album;
    overlay();
}
const same = (a,b) => JSON.stringify(a) === JSON.stringify(b);
function merge(edits) {
    const decks = {...cloud};
    let conflict = false;
    for (const {name,base,value} of edits) {
        const current = Object.hasOwn(decks,name) ? decks[name] : null;
        if (same(current,value)) continue;
        if (same(current,base)) {
            if (value === null) delete decks[name]; else decks[name] = value;
            continue;
        }
        conflict = true;
        if (value === null) continue; // Never delete another device's newer edit.
        for (let i=1; i<=41; i++) {
            const copy = Array.from(name).slice(0,52).join('')+' (副本'+i+')';
            const saved = {...value,name:copy};
            if (same(decks[copy],saved)) break;
            if (!Object.hasOwn(decks,copy)) { decks[copy] = saved; break; }
        }
    }
    return {decks,conflict};
}
async function flush() {
    for (const [key,edits] of pending) {
        for (let tries=0; ; tries++) {
            const {decks,conflict} = merge(edits);
            try {
                if (!same(cloud,decks)) {
                    await post('save',{id:profile,decks,rev:revision});
                    revision++;
                    cloud = decks;
                }
            } catch (error) {
                if ([400,413].includes(error.status)) {
                    failed(error);
                    break; // A rejected deck must not stall other names or deletions.
                }
                if (error.status !== 409 || tries >= 3) throw error;
                await read();
                continue;
            }
            pending.delete(key);
            try { localStorage.removeItem(key); } catch {}
            overlay();
            warned = false;
            if (conflict) alert('另一设备修改了同名卡组，已保留云端版本。本次编辑另存为副本，冲突的删除已取消。');
            break;
        }
    }
}
function failed(error) {
    if (!warned && pending.size) {
        warned = true;
        alert([400,413].includes(error.status) ? '卡组超出云端限制或格式不符，暂未同步。请保留本地卡组码。' :
            '卡组同步暂未完成，恢复网络后将重试。请确认仍登录原账号。');
    }
}
function refresh() {
    if (pulling) return;
    pulling = true;
    queue = queue.then(read).then(flush).catch(failed).finally(()=>{pulling=false});
}
window.ewReadDecks = () => window.ewDecks;
window.ewMutateDecks = (put,deleted) => {
    const edits = [...Object.keys(put),...deleted].filter(name=>!name.startsWith('__')).map(name=>({
        name,base:Object.hasOwn(window.ewDecks,name)?window.ewDecks[name]:null,
        value:Object.hasOwn(put,name)?put[name]:null
    }));
    if (!edits.length) return true;
    const next = {...window.ewDecks,...put};
    for (const name of deleted) delete next[name];
    if (Object.keys(next).length > 40 || edits.some(({name,value}) =>
        value && (Array.from(name).length > 64 || value.main?.length > 60 ||
                  value.extra?.length > 25 || value.side?.length > 15))) {
        alert('账号最多保存 40 套卡组，名称限 64 字，主卡组、额外和备牌上限分别为 60、25、15。');
        return false;
    }
    const key = prefix + Date.now() + '_' + crypto.randomUUID();
    try { localStorage.setItem(key,JSON.stringify(edits)); } catch { return false; }
    pending.set(key,edits);
    overlay();
    queue = queue.then(flush).catch(failed);
    return true;
};
window.ewSaveDecks = text => {
    const decks = JSON.parse(text);
    return window.ewMutateDecks(Object.fromEntries(Object.entries(decks).filter(([k,v])=>!same(window.ewDecks[k],v))),
        Object.keys(window.ewDecks).filter(k=>!Object.hasOwn(decks,k)));
};
window.ewSave = text => {
    const base = window.ewAlbum, album = JSON.parse(text);
    window.ewAlbum = album;
    queue = queue.then(async()=>{
        for (let tries=0; ; tries++) {
            if (!same(base,cloudAlbum)) throw Error('stale album');
            try {
                await post('save',{id:profile,album,rev:revision});
                revision++;
                cloudAlbum = album;
                return;
            } catch (error) {
                if (error.status !== 409 || tries >= 3) throw error;
                await read();
            }
        }
    }).catch(()=>alert('收藏未同步。请检查网络或其他窗口的登录状态，刷新后再操作。'));
};
for (const event of ['online','focus','pageshow']) window.addEventListener(event,refresh);
document.addEventListener('visibilitychange',()=>{if (!document.hidden) refresh()});
setInterval(()=>{if (!document.hidden) refresh()},15000);
if (pending.size) refresh();
window.addEventListener('DOMContentLoaded',()=>{
    const exit = document.createElement('button');
    exit.textContent='退出账号';
    exit.style='position:fixed;right:6px;bottom:2px;z-index:90;background:#101f2b;color:#eaca87;border:1px solid #705634;border-radius:5px;padding:3px 8px;opacity:.78';
    document.body.append(exit);
    // 全屏对局右下角为结束回合热区。打开对局菜单或离开战场时恢复退出入口。
    window.addEventListener('ew-battle-hud', event => { exit.hidden = event.detail === true; });
    exit.onclick=async()=>{if(confirm('退出账号并返回密语登录？')){await queue;await post('logout',{});location.replace('/wheel/')}};
});
})();
