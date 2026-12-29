// One browser session per authenticated page. Only the selected deck is sent.
const isSpace = location.pathname.startsWith('/eternal-wheel/')
const account = isSpace ? 'space' : window.ewProfile
const endpoint = isSpace ? '/eternal-wheel/online' : '/wheel/online'
const dialog = document.createElement('dialog')
dialog.id = 'ew-online'
dialog.lang = 'zh-CN'
dialog.setAttribute('aria-label', '永恒之轮 · 多人模式')
const root = document.createElement('section')
dialog.append(root)
const shadow = root.attachShadow({mode:'open'})
const style = document.createElement('style')
style.textContent = theme
const page = document.createElement('div')
page.className = 'page'
const toast = document.createElement('output')
toast.setAttribute('role','status')
toast.hidden = true
const sheet = document.createElement('dialog')
sheet.className = 'sheet'
sheet.setAttribute('aria-labelledby','sheet-title')
shadow.append(style,page,toast,sheet)
let state, decks, profileOnly, deckIndex, polling, busy, errorTimer, pollTimer
let resumeGame
let generation = 0
let filter = 'all', digits = '', pageKey = '', modalType = '', invite = ''
let networkProblem = false
const $ = selector => shadow.querySelector(selector)
const esc = value => String(value ?? '').replace(/[&<>"']/g, c =>
    ({'&':'&amp;', '<':'&lt;', '>':'&gt;', '"':'&quot;', "'":'&#39;'}[c]))
const btn = (action, caption, cls='', attr='') =>
    '<button type="button" class="'+cls+'" data-do="'+action+'" '+attr+'>'+caption+'</button>'
const back = (action, caption) => btn(action,'<span aria-hidden="true">‹</span> '+caption,'back')
const avatar = name => '<span class="avatar" aria-hidden="true">'+esc(Array.from(name || '？')[0])+'</span>'
const loading = label => '<div class="loading"><i class="seal"></i><p>'+label+'</p></div>'

function notice(text, persistent=false) {
    clearTimeout(errorTimer)
    toast.textContent = text
    toast.hidden = false
    if (!persistent) errorTimer = setTimeout(()=>{toast.hidden=true},3800)
    const message = sheet.querySelector('.message')
    if (sheet.open && message) {
        message.textContent = text
        toast.hidden = true
    }
}

function showSheet(type, title, content, wide=false) {
    closeHandView()
    if (['choices','card','battle-intent','pile'].includes(type) && state?.room?.game && state.room.seat >= 0) {
        const hand = state.room.game.sides[state.room.seat].hand
        content = '<div class="options">'+btn('inspect-hand','查看手牌 · '+hand.length,'link')+'</div>'+content
    }
    modalType = type
    sheet.classList.toggle('wide',wide)
    sheet.innerHTML = '<div class="sheet-title"><h2 id="sheet-title">'+esc(title)+'</h2>'+
        btn('dismiss','×','close','aria-label="关闭"')+'</div>'+content+'<output class="message" role="status"></output>'
    if (!sheet.open) sheet.showModal()
    sheet.scrollTop = 0
    const first = sheet.querySelector('[autofocus]')
    if (first) { first.focus(); if (first.select) first.select() }
}

function dismiss() {
    closeHandView()
    if (sheet.open) sheet.close()
    modalType = ''
    sheet.replaceChildren()
    if (profileOnly) closeOnline()
}

async function request(payload, controller=new AbortController()) {
    const timer = setTimeout(()=>controller.abort(),18000)
    try {
        const response = await fetch(endpoint, {method:'POST', credentials:'same-origin',
            headers:{'Content-Type':'application/json'}, cache:'no-store',
            signal:controller.signal, body:JSON.stringify({...payload,account})})
        const json = await response.json().catch(()=>null)
        if (response.status === 401 || response.redirected || response.status === 403 && !json) {
            const ex = new Error('登录已失效或账号已切换，请刷新后登录。')
            ex.auth = true
            throw ex
        }
        if (!response.ok || !json) {
            const ex = new Error(json?.error || '暂时无法连接房间，请稍后重试。')
            ex.status = response.status
            throw ex
        }
        return json
    } finally {
        clearTimeout(timer)
    }
}

function connectionError(error) {
    if (error.auth) {
        if (sheet.open) sheet.close()
        profileOnly = false
        page.innerHTML = '<section class="loading"><p>'+esc(error.message)+'</p>'+btn('login','刷新登录','primary')+'</section>'
        state = null
        stopPolling()
        return
    }
    if (error.status && error.status < 500) {
        notice(error.message)
    } else {
        networkProblem = true
        notice('连接中断，正在重连。操作结果将以房间状态为准。',true)
    }
}

function stopPolling() {
    clearTimeout(pollTimer)
    if (polling) polling.abort()
    polling = null
    generation++
}

function schedule(delay=50) {
    clearTimeout(pollTimer)
    if (dialog.open && !busy && !profileOnly && !polling) {
        pollTimer = setTimeout(()=>poll(),delay)
    }
}

async function poll(force=false) {
    if (!dialog.open || busy || polling) return
    const tag = generation
    const controller = polling = new AbortController()
    let limited = false
    try {
        const next = await request({op:'status', version:force ? '' : state?.version},controller)
        if (tag !== generation) return
        if (networkProblem) { networkProblem=false; notice('已恢复连接') }
        if (!next.unchanged) receive(next)
        if (invite && !profileOnly) {
            const target = invite
            invite = ''
            if (!state.room) {
                digits = target
                if (state.rooms.some(room=>room.number === target)) {
                    await send('join',{number:target})
                } else {
                    render()
                    notice('该房间已关闭，可以选择其他房间。')
                }
            }
        }
    } catch (error) {
        if (tag !== generation) return
        limited = error.status === 429
        connectionError(error)
        if (!state && !error.auth) {
            page.innerHTML = '<div class="loading"><p>无法连接房间大厅</p>'+btn('refresh','重新连接','primary')+btn('close','返回主界面')+'</div>'
        }
    } finally {
        if (polling === controller) {
            polling = null
            schedule(limited ? 5200 : networkProblem ? 2400 : 120)
        }
    }
}

// Never retry a mutation automatically. A lost reply is reconciled by reading the room.
async function send(op, fields={}) {
    if (busy || !dialog.open) return
    stopPolling()
    busy = true
    const tag = generation
    const room = state?.room
    const payload = {op,number:room?.number,config:room?.config,round:room?.round,playing:room?.playing,...fields}
    page.setAttribute('aria-busy','true')
    sheet.setAttribute('aria-busy','true')
    let retry = false
    try {
        const result = await request(payload)
        if (tag !== generation) return
        if (sheet.open) sheet.close()
        sheet.replaceChildren()
        modalType = ''
        networkProblem = false
        toast.hidden = true
        if (op === 'rename' && profileOnly) {
            closeOnline()
            return
        }
        receive(result)
        if (op === 'rename') notice('昵称已保存')
        if (op === 'rules') notice('规则已更新，双方重新准备后开局。')
    } catch (error) {
        if (tag !== generation) return
        connectionError(error)
        retry = !error.auth
    } finally {
        busy = false
        page.removeAttribute('aria-busy')
        sheet.removeAttribute('aria-busy')
        if (tag === generation) {
            if (retry && !profileOnly) poll(true)
            else schedule()
        }
    }
}

function receive(next) {
    const oldRoom = state?.room
    const room = next.room
    if (next.version === state?.version && next.name === state?.name) return
    const changedGame = oldRoom?.game?.step !== room?.game?.step || oldRoom?.round !== room?.round
    const changedRoom = oldRoom?.number !== room?.number
    const changedRules = oldRoom && room && oldRoom.config !== room.config
    state = next
    if (profileOnly) {
        page.replaceChildren()
        editProfile()
        return
    }
    if (room?.myDeck) {
        // After refreshing or switching devices show exactly the registered deck.
        const match = decks.findIndex(deck => ['main','extra','side'].every(key =>
            JSON.stringify(deck[key] || []) === JSON.stringify(room.myDeck[key])))
        if (match >= 0) deckIndex = match
        else deckIndex = decks.push({...room.myDeck, name:'已准备的卡组'}) - 1
    }
    if (changedGame || changedRoom || changedRules) {
        if (sheet.open) dismiss()
        if (room && changedRules && !room.outcome) notice('房间规则或席位已变更，请确认后准备。')
        if (changedRoom && oldRoom && !room) notice('已返回大厅。')
    }
    if (room) history.replaceState(null,'','#room='+room.number)
    else if (!invite && /^#room=/.test(location.hash)) history.replaceState(null,'',location.pathname+location.search)
    render()
    // 仅在新步骤轮到本席时提示。关闭可查看战场，不代替玩家让过。
    if ((changedGame || changedRoom) && room?.playing && room.seat >= 0 &&
        room.game?.actor === room.seat && room.game.prompt.startsWith('即将进入战斗阶段')) {
        showSheet('battle-intent', room.game.prompt, '<div class="options">'+actionBar(room)+'</div>')
    }
}

function render() {
    const room = state.room
    const key = room ? (room.playing ? 'game' : 'room') : 'lobby'
    const changed = pageKey !== key
    const focus = !changed && shadow.activeElement
    const selector = focus?.id ? '#'+CSS.escape(focus.id) : ''
    const scrollTop = changed ? 0 : page.scrollTop
    const offsets = {}
    if (!changed) for (const el of page.querySelectorAll('[data-scroll]')) offsets[el.dataset.scroll]=[el.scrollLeft,el.scrollTop]
    if (key === 'lobby' && !changed && $('#rooms')) {
        // Changing rooms should never reset an in-progress room-number input.
        $('#rooms').innerHTML = roomList()
        $('#room-count').textContent = String(state.rooms.length)
        $('#self-name').innerHTML = identity()
    } else {
        const previous = new Set(Array.from(page.querySelectorAll('button.card'),el=>el.getAttribute('aria-label')))
        page.className = 'page '+key+(changed?' entering':'')
        page.innerHTML = key==='game' ? battle(room) : key==='room' ? waitingRoom(room) : lobby()
        if (!changed && key==='game') {
            for (const card of page.querySelectorAll('button.card')) {
                if (!previous.has(card.getAttribute('aria-label'))) card.classList.add('dealt')
            }
        }
        if (selector && $(selector)) $(selector).focus({preventScroll:true})
    }
    pageKey = key
    page.scrollTop = scrollTop
    for (const el of page.querySelectorAll('[data-scroll]')) {
        const pos = offsets[el.dataset.scroll]
        if (pos) el.scrollTo(...pos)
    }
}

function closeOnline() {
    closeHandView()
    stopPolling()
    if (sheet.open) sheet.close()
    dialog.close()
    dialog.remove()
    sheet.replaceChildren()
    page.replaceChildren()
    state = null
    decks = []
    toast.hidden = true
    pageKey = modalType = ''
    document.documentElement.style.removeProperty('touch-action')
    document.body.style.removeProperty('touch-action')
    resumeGame?.()
    resumeGame = null
    document.getElementById('canvas')?.focus()
}

async function copyText(value) {
    try {
        await navigator.clipboard.writeText(value)
        notice('已复制 '+value)
    } catch {
        showSheet('copy','长按复制','<input autofocus readonly aria-label="复制内容" value="'+esc(value)+'">')
    }
}

function openOnline(which, json, motion, resume) {
    if (dialog.open) return false
    resumeGame = resume
    decks = JSON.parse(json)
    deckIndex = Math.max(0,decks.findIndex(deck=>deck.selected))
    state = null
    profileOnly = which === 'profile'
    busy = networkProblem = false
    invite = location.hash.match(/^#room=(\d{6,12})$/)?.[1] || ''
    digits = invite
    filter = 'all'
    document.body.append(dialog)
    document.documentElement.style.touchAction = 'auto'
    document.body.style.touchAction = 'auto'
    dialog.style.cssText = 'position:fixed;inset:0;max-width:none;max-height:none;width:100%;height:100%;margin:0;border:none;padding:0;background:transparent;overflow:hidden;touch-action:auto'
    root.className = motion ? '' : 'still'
    page.className = 'page'+(profileOnly?' profile':'')
    page.innerHTML = loading('正在连接…')
    dialog.showModal()
    poll(true)
    return true
}

dialog.addEventListener('cancel',event=>{
    event.preventDefault()
    if (!busy && !state?.room) closeOnline()
})
sheet.addEventListener('cancel',event=>{ event.preventDefault(); if (!busy) dismiss() })
sheet.addEventListener('click',event=>{
    if (event.target === sheet && !busy) {
        const rect=sheet.getBoundingClientRect()
        if (event.clientX<rect.left || event.clientX>rect.right || event.clientY<rect.top || event.clientY>rect.bottom) dismiss()
    }
})
shadow.addEventListener('click',event=>{
    const button = event.target.closest('button[data-do]')
    if (!button || button.disabled || busy) return
    const type = button.dataset.do
    switch (type) {
    case 'close': return closeOnline()
    case 'dismiss': return dismiss()
    case 'login': return location.reload()
    case 'refresh': stopPolling(); return poll(true)
    }
    if (!state) return
    if (!lobbyAction(type,button.dataset)) battleAction(type,button.dataset)
})
shadow.addEventListener('submit',event=>{
    event.preventDefault()
    if (!busy) submitForm(event.target)
})
shadow.addEventListener('input',event=>handleInput(event.target))
window.addEventListener('online',()=>{ if (dialog.open && !busy && !profileOnly) {stopPolling();poll(true)} })
document.addEventListener('visibilitychange',()=>{
    if (!document.hidden && dialog.open && !busy && !profileOnly) { stopPolling(); poll(true) }
})
window.ewOnline = {open:openOnline, invited:()=>/^#room=\d{6,12}$/.test(location.hash)}
