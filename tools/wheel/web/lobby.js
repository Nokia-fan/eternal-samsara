const modern = {opening:5,draw:true,limit:8,extra:true}
const classic = {opening:7,draw:false,limit:7,extra:false}
const ruleLabel = rule => [modern,classic].map(preset=>Object.keys(preset).every(k=>preset[k]===rule[k]))
    .reduce((title, match, index)=>match ? ['新规则','旧规则'][index] : title,'自定义')
const identity = () => avatar(state.name)+'<span>'+esc(state.name)+'</span><span class="pen" aria-hidden="true">✎</span>'
const profileBtn = () => btn('profile',identity(),'identity','id="self-name" aria-label="修改昵称"')
const mark = '<span class="wheel" aria-hidden="true"><i></i></span>'
const label = (key,value) => '<div><dt>'+key+'</dt><dd>'+value+'</dd></div>'
const numInput = (key, title, min, max, current) =>
    '<label>'+title+'<select name="'+key+'">'+Array.from({length:max-min+1},(_,i)=>
        '<option value="'+(i+min)+'" '+(i+min===current?'selected':'')+'>'+(i+min)+' 张</option>').join('')+'</select></label>'

function editProfile() {
    showSheet('profile','设置昵称',
        '<form id="nickname"><label>公开昵称<input autofocus maxlength="24" autocomplete="off" required name="name" value="'+
        esc(state.name)+'" aria-label="公开昵称"></label>'+
        '<p>其他人会在大厅和对局中看到这个名字。可用 1–12 个字，请勿使用登录密语。</p>'+
        '<button class="primary full">保存昵称</button></form>')
}
function lobby() {
    return '<div class="wrap"><header>'+back('close','主界面')+
        '<h1>房间大厅</h1>'+profileBtn()+'</header>'+
        '<main class="lobby-grid"><aside class="access">'+
        '<section class="create-art">'+mark+'<h2>多人模式</h2><p>两人对战 · 好友观战</p>'+
        btn('create','<b>＋</b> 创建房间','primary full')+'</section>'+
        '<form id="join"><label for="digits">通过房间号加入</label><div class="join-row">'+
        '<input id="digits" name="number" autocomplete="off" inputmode="numeric" pattern="[0-9]{6,12}" maxlength="12" required placeholder="输入房间号" value="'+
        esc(digits)+'"><button>加入房间</button></div><p>两个席位都有人时，你将以观战者身份进入。</p></form></aside>'+
        '<section class="directory"><div class="directory-bar"><h2>房间 <small id="room-count">'+state.rooms.length+
        '</small></h2><nav aria-label="房间筛选">'+[['all','全部'],['wait','等待中'],['game','对战中']].map(([value,text])=>
            btn('filter',text,'tab','data-filter="'+value+'" aria-pressed="'+(filter===value)+'"')).join('')+'</nav>'+
        btn('refresh','↻','refresh','aria-label="刷新"')+'</div>'+
        '<div id="rooms" data-scroll="rooms">'+roomList()+'</div></section></main></div>'
}
function roomList() {
    const rooms = state.rooms.filter(r=>filter==='all' || (filter==='game')===r.playing)
    if (!rooms.length) return '<div class="empty">'+mark+'<h3>'+(filter==='all'?'还没有房间':'暂时没有符合条件的房间')+
        '</h3><p>'+(filter==='all'?'创建第一个房间，邀请朋友来对战。':'可以切换筛选查看其他房间。')+'</p></div>'
    return rooms.map(r=>{
        const taken = r.seats.filter(Boolean).length
        const available = taken<2 && !r.playing
        const data = ' data-number="'+r.number+'"'
        return '<article class="room-row"><div class="room-text"><div class="eyebrow"><b>#'+r.number+'</b> · '+
            '<span class="'+(r.playing?'live':'')+'">'+(r.playing?'对战中':available?'等待入座':'已满座')+'</span></div>'+
            '<h3>'+esc(r.title)+'</h3><p>'+ruleLabel(r.rules)+'　'+taken+'/2 席　'+r.watching+' 人观战</p></div>'+
            '<div class="row-actions">'+(available?btn('join','加入','primary',data):'')+btn('watch','观战','',data)+'</div></article>'
    }).join('')
}
function seat(room, pos) {
    const name = room.seats[pos]
    const me = room.seat===pos
    const away = room.away.includes(name)
    const ready = room.ready[pos]
    const stateText = away?'暂时离线':ready?'已准备':'未准备'
    return '<section class="seat seat-'+pos+(me?' mine':'')+'"><div class="seat-top"><span>'+
        (pos===0?'一号位 · 先手':'二号位 · 后手')+'</span>'+(name===room.owner?'<b>房主</b>':'')+'</div>'+
        '<div class="seat-name">'+(name?avatar(name)+'<h3>'+esc(name)+(me?'<small>你</small>':'')+'</h3>':
        '<i class="vacant">＋</i><h3>等待入座</h3>')+'</div>'+
        '<div class="seat-footer">'+(name?'<span class="'+(ready?'ready':'')+'">● '+stateText+'</span>':
            btn('sit',room.seat<0?'入座':'换到这里','','data-seat="'+pos+'"'))+
        (me?btn('stand','转为观战','link'):'')+'</div></section>'
}
function deckSelector(room) {
    if (room.seat < 0) return '<div class="observe-note"><b>你正在观战</b><p>开局后自动进入战场。仅显示公开信息。</p></div>'
    const ready = room.ready[room.seat]
    const selected = decks[deckIndex]
    const hint = ready?'已准备，等待对手':'双方准备后自动开始'
    return '<div class="loadout"><label>出战卡组<select id="deck" aria-label="出战卡组" '+(ready?'disabled':'')+'>'+
        decks.map((deck,i)=>'<option value="'+i+'" '+(i===deckIndex?'selected':'')+'>'+
        (deck.saved?'我的 · ':'')+esc(deck.name)+'</option>').join('')+'</select></label>'+
        '<div class="deck-count"><b id="deck-total">'+(selected?selected.main.length+' + '+selected.extra.length:'暂无可用卡组')+
        '</b><p>'+hint+'</p></div>'+btn('ready',ready?'取消准备':'准备',ready?'':'primary',selected?'':'disabled')+'</div>'
}
function waitingRoom(r) {
    const rule = r.rules
    return '<div class="wrap"><header>'+back('leave','离开房间')+'<h1>'+esc(r.title)+'</h1>'+profileBtn()+'</header>'+
        '<main class="table-room"><div class="room-main"><div class="room-tools">'+
        btn('copy','房间号 <strong>'+r.number+'</strong> <span>复制</span>','number')+
        btn('invite','复制邀请链接','link')+'</div>'+
        (r.outcome?'<div class="outcome" role="status">'+esc(r.outcome)+'</div>':'')+
        '<div class="seats">'+seat(r,0)+'<i class="vs">VS</i>'+seat(r,1)+'</div>'+deckSelector(r)+'</div>'+
        '<aside class="sidebar"><section class="summary"><div class="split"><h2>房间规则</h2>'+
        (r.host?btn('edit-rules','修改规则','link'):'<span class="muted">房主设置</span>')+'</div><dl>'+
        label('规则',ruleLabel(rule))+label('起手',rule.opening+' 张')+label('先手首回合',rule.draw?'抽 1 张':'不抽牌')+
        label('手牌上限',rule.limit+' 张')+label('充能',rule.extra?'手牌或额外法力石':'仅手牌')+
        '</dl></section><section class="watchers"><h2>观战席 <small>'+r.watching+'</small></h2><div data-scroll="watchers">'+
        (r.watchers.length?r.watchers.map(name=>'<span>'+avatar(name)+esc(name)+(name===state.name?'（你）':'')+
            (r.owner===name?' · 房主':'')+(r.away.includes(name)?' · 离线':'')+'</span>').join(''):'<p>暂无观战者</p>')+
        '</div></section></aside></main></div>'
}
function editRules(rules) {
    showSheet('rules','房间规则',
        '<form id="rules"><div class="presets">'+btn('modern','新规则')+btn('classic','旧规则')+'</div>'+
        '<div class="form-pair">'+numInput('opening','起手张数',1,10,rules.opening)+
        numInput('limit','手牌上限',1,15,rules.limit)+'</div>'+
        '<label class="check"><input type="checkbox" name="draw" '+(rules.draw?'checked':'')+'>先手首回合抽 1 张牌</label>'+
        '<label class="check"><input type="checkbox" name="extra" '+(rules.extra?'checked':'')+'>允许使用额外卡组中的法力石充能</label>'+
        '<p>每回合仍限充能一次。修改后双方需要重新准备。</p><button class="primary full">保存规则</button></form>')
}
function handleInput(el) {
    if (el.id==='digits') {
        digits = el.value = el.value.normalize('NFKC').replace(/\D/g,'')
    } else if (el.id==='deck') {
        deckIndex = Number(el.value)
        const choice = decks[deckIndex]
        $('#deck-total').textContent = choice.main.length+' + '+choice.extra.length
    }
}
function submitForm(form) {
    const data = new FormData(form)
    if (form.id==='nickname') return send('rename',{name:data.get('name')})
    if (form.id==='join') return send('join',{number:data.get('number')})
    if (form.id==='rules') return send('rules',{rules:{opening:Number(data.get('opening')),
        limit:Number(data.get('limit')),draw:data.has('draw'),extra:data.has('extra')}})
}
function lobbyAction(type, data) {
    const r = state.room
    switch (type) {
    case 'profile': editProfile(); break
    case 'filter':
        filter = data.filter
        for (const tab of page.querySelectorAll('.tab')) tab.setAttribute('aria-pressed',tab.dataset.filter===filter)
        $('#rooms').innerHTML = roomList()
        break
    case 'create': send('create'); break
    case 'join': case 'watch': send('join',{number:data.number,watch:type==='watch'}); break
    case 'stand': case 'sit': send('seat',{seat:type==='stand'?-1:Number(data.seat)}); break
    case 'edit-rules': editRules(r.rules); break
    case 'modern': case 'classic': editRules(type==='modern'?modern:classic); break
    case 'copy': copyText(r.number); break
    case 'invite': copyText(location.origin+'/wheel/#room='+r.number); break
    case 'ready': {
        const ready = !r.ready[r.seat]
        const {main,extra,side} = decks[deckIndex]
        send('ready',{ready,deck:ready?{main,extra,side}:undefined})
        break
    }
    case 'leave':
        if (r.playing && r.seat>=0) confirmExit('leave')
        else send('leave')
        break
    default: return false
    }
    return true
}
