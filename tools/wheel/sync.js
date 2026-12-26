let [profile, albumText, revision, decksText] = PLAYER_DATA;
window.ewProfile = profile;
window.ewAlbum = JSON.parse(albumText || '{}');
window.ewDecks = JSON.parse(decksText || '{}');
let queue = Promise.resolve(), failed = false;
function post(action,data) {
    return fetch('/wheel/'+action,{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify(data),keepalive:true})
        .then(r=>{if(!r.ok) throw Error('sync')});
}
window.ewSave = text => {
    window.ewAlbum = JSON.parse(text);
    const album = window.ewAlbum;
    queue = queue.then(async()=>{
        if(failed) return;
        await post('save',{id:profile,album,rev:revision});
        revision++;
    }).catch(()=>{failed=true;alert('收藏未同步。请检查网络或其他窗口的登录状态，刷新后再操作。')});
};
window.ewSaveDecks = text => {
    window.ewDecks = JSON.parse(text);
    const decks = window.ewDecks;
    queue = queue.then(async()=>{
        if(failed) return;
        await post('save',{id:profile,decks,rev:revision});
        revision++;
    }).catch(()=>{failed=true;alert('卡组未同步到云端，已暂存本地。请检查网络或刷新后重试。')});
};
window.addEventListener('DOMContentLoaded',()=>{
    const exit = document.createElement('button');
    exit.textContent='退出账号';
    exit.style='position:fixed;right:6px;bottom:2px;z-index:90;background:#101f2b;color:#eaca87;border:1px solid #705634;border-radius:5px;padding:3px 8px;opacity:.78';
    document.body.append(exit);
    // 全屏对局右下角为结束回合热区。打开对局菜单或离开战场时恢复退出入口。
    window.addEventListener('ew-battle-hud', event => { exit.hidden = event.detail === true; });
    exit.onclick=async()=>{if(confirm('退出账号并返回密语登录？')){await queue;await post('logout',{});location.replace('/wheel/')}};
});
