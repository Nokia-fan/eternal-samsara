// All selectable operations originate in the referee. No best-effort local plays.
const zoneNames = {attack:'攻击区',defense:'防守区',hand:'手牌',mana:'法力区',magic:'魔法区',
    formation:'阵型',extra:'额外卡组',removed:'移出区',graveyard:'墓地'}
const shortKinds = {play:'使用',skill:'发动',move:'移动',charge:'充能',attack:'攻击',defend:'防守'}
const directActions = new Set(['keep','redraw','pass','end','decline','cancel'])
const elements = ['火','水','风','地','光','暗','无']
function imageUrl(card, full=false) {
    if (stoneArt[card.id]) return stoneArt[card.id]
    if (card.diyCredit) return 'illustrations/diy_wxg/'+(full?'':'thumbs/')+encodeURIComponent(card.id)+'.webp'
    const folder = full || directScans.has(card.id) ? 'archive/' : 'thumbs/'
    return folder+encodeURIComponent(card.id)+'.webp'+(recovered[card.id]?'?v='+recovered[card.id]:'')
}
function art(card, full=false) {
    if (card.hasArt === false) return '<span class="no-scan">'+esc(card.name)+'</span>'
    return '<img alt="'+esc(card.name)+'" draggable="false" src="'+esc(imageUrl(card,full))+'">'
}
const strong = text => '<strong>'+esc(text)+'</strong>'
function actionsFor(room, player, zone, slot, card) {
    if (player !== room.seat || !card?.id) return []
    return room.game.actions.map((a,i)=>({...a,i})).filter(a=>a.zone===zone && a.id===card.id &&
        (a.slot===slot || a.slot<0 || zone==='extra' || zone==='hand' && a.kind==='play'))
}
function actionButton(a, index, withSource=false) {
    const source = withSource && a.name ?
        '<small>'+zoneNames[a.zone]+(a.slot>=0 ? ' '+(a.slot+1) : '')+' · '+esc(a.name)+'</small>' : ''
    let text = a.text
    if (a.kind==='play' && /^(攻击区|防守区)/.test(text)) text='部署至'+text
    return btn('play',source+esc(text),'command cmd-'+a.kind,'data-step="'+state.room.game.step+'" data-index="'+index+'"')
}
function cardButton(r,p,zone,slot,card,extraClass='') {
    if (!card || (!card.id && !card.covered)) return '<span class="blank">'+zoneNames[zone].slice(0,2)+' '+(slot+1)+'</span>'
    const available = actionsFor(r,p,zone,slot,card).length
    const visual = card.id ? art(card) : '<span class="hidden-card"></span>'
    let status = ''
    if (card.covered) status = '埋伏'
    else if (['attack','defense'].includes(zone)) status = (card.frozen?'冻结 ':card.tapped?'已攻 ':'')+card.ap+' / '+card.dp
    const title = card.name||'盖放卡牌'
    return btn('card',visual+'<span class="card-name">'+esc(status||title)+'</span>',
        'card '+extraClass+(available?' enabled':'')+(card.covered?' covered':''),
        'aria-label="'+esc(zoneNames[zone]+' '+(slot+1)+' '+title)+'" data-player="'+p+'" data-zone="'+zone+'" data-slot="'+slot+'"')
}
function pile(r,p,zone,total,desc) {
    const enabled = r.seat===p && r.game.actions.some(a=>a.zone===zone)
    return btn('pile','<span>'+desc+'</span><b>'+total+'</b>','pile'+(enabled?' enabled':''),
        'data-player="'+p+'" data-zone="'+zone+'"')
}
function half(r,p,bottom) {
    const s=r.game.sides[p]
    const bank=s.mana.map(el=>'<i class="el el-'+el+'">'+elements[el]+'</i>').join('')
    const rows = bottom ? ['attack','defense'] : ['defense','attack']
    return '<section class="half '+(bottom?'bottom':'top')+(p===r.game.actor?' active':'')+'">'+
        '<aside class="side-info"><div class="player-name"><span>'+esc(r.seats[p])+'</span><b>'+s.hp+'<small> HP</small></b></div>'+
        '<div class="counts">牌库 '+s.deck+'　手牌 '+s.handCount+'</div>'+
        '<div class="bank">'+bank+'</div>'+pile(r,p,'mana',s.mana.length,'法力')+'</aside>'+
        '<div class="field">'+rows.map(zone=>'<div class="row">'+s[zone].map((c,i)=>cardButton(r,p,zone,i,c)).join('')+'</div>').join('')+'</div>'+
        '<aside class="side-zones">'+pile(r,p,'extra',s.extraCount,'额外')+pile(r,p,'graveyard',s.graveyard.length,'墓地')+
        pile(r,p,'removed',s.removed.length,'移出')+pile(r,p,'magic',s.seaActive?s.sea:s.magic.filter(c=>c.id).length,s.seaActive?'命运海':'魔法')+
        (s.formation.id ? pile(r,p,'formation',1,'阵型'):'')+'</aside></section>'
}
function actionBar(r) {
    const g=r.game
    if (r.seat<0) return '<div class="observer">观战中 · 手牌及盖放内容保密</div>'
    if (g.actor!==r.seat) return '<div class="observer">等待 '+esc(r.seats[g.actor])+' 操作</div>'
    let simple='', other=0, defense=false
    g.actions.forEach((a,i)=>{
        if (directActions.has(a.kind)) simple+=actionButton(a,i)
        else {
            other++
            defense ||= a.kind==='defend'
        }
    })
    const label = defense ? '防守及响应' : simple ? '可用操作' : '选择操作'
    return (other?btn('choices',label+' · '+other,'primary'):'') + simple
}
function battle(r) {
    const bottom = r.seat<0?0:r.seat
    const g=r.game
    const here = g.actor===r.seat
    const hand = r.seat<0?[]:g.sides[bottom].hand
    const away = r.seats.filter(p=>r.away.includes(p))
    const line = g.chain.map(x=>esc(x.name)).join(' → ')
    return '<main class="arena'+(r.seat<0?' watching':'')+'"><div class="battle-head">'+
        btn('game-menu','☰ <span>#'+r.number+'</span>','game-menu','aria-label="房间菜单"')+
        '<div class="turn"><span>第 '+g.turn+' 回合</span>　'+esc(r.seats[g.active])+'</div>'+
        btn('journal','记录','link')+btn('audience','观战 '+r.watching,'link')+'</div>'+
        '<div class="board">'+half(r,1-bottom,false)+
        '<div class="turn-band '+(here?'mine':'')+'" title="'+esc(g.prompt)+'">'+esc(g.prompt)+' · '+(here?'你的操作':esc(r.seats[g.actor]))+
        (line?'　<span>连锁 '+line+'</span>':'')+
        (away.length?'<span>　'+away.map(esc).join('、')+' 暂时离线</span>':'')+'</div>'+
        half(r,bottom,true)+'</div>'+
        (hand.length?'<div class="hand" data-scroll="hand">'+hand.map((c,i)=>cardButton(r,bottom,'hand',i,c,'hand-card')).join('')+'</div>':
            r.seat>=0?'<div class="no-hand">没有手牌</div>':'')+
        '<div class="commands">'+actionBar(r)+'</div></main>'
}

function showChoices(r) {
    const groups=new Map()
    r.game.actions.forEach((a,i)=>{
        if (directActions.has(a.kind)) return
        const key = a.name ? (shortKinds[a.kind]||'')+' · '+a.name+'　'+zoneNames[a.zone]+(a.slot>=0?' '+(a.slot+1):'') : ''
        if (!groups.has(key)) groups.set(key,[])
        groups.get(key).push(actionButton(a,i))
    })
    showSheet('choices',r.game.prompt, '<div class="choice-list">'+Array.from(groups,([name,buttons])=>
        '<section>'+(name?'<h3>'+esc(name)+'</h3>':'')+'<div class="options">'+buttons.join('')+'</div></section>').join('')+'</div>',true)
}
function showCard(r,player,zone,slot) {
    const s=r.game.sides[player]
    const column=zone==='mana'?'stones':zone
    const card=zone==='formation'?s.formation:s[column]?.[slot]
    if (!card?.id) return notice('盖放卡牌仅对其控制者可见。')
    const actions=actionsFor(r,player,zone,slot,card)
    const stats = card.dp>0 && !card.covered ? '　攻 '+card.ap+'　防 '+card.dp : ''
    const attachments = [...(card.riders||[]),...(card.arms||[])]
    showSheet('card',card.name,
        '<div class="inspector"><div class="card-art">'+art(card,true)+'</div><div class="description">'+
        '<div class="eyebrow">'+esc(card.id)+' · '+esc(card.kind)+' · '+esc(card.color)+stats+'</div>'+
        (card.diyCredit?'<p>'+esc(card.diyCredit)+'</p>':'')+
        '<p>法力门槛　'+esc(card.cost)+'</p>'+
        (actions.length?'<div class="options">'+actions.map(a=>actionButton(a,a.i)).join('')+'</div>':'')+
        '<p class="effect">'+esc(card.effect||'无额外说明')+'</p>'+
        (attachments.length?'<p>搭载与武装　'+attachments.map(c=>esc(c.name)).join('、')+'</p>':'')+
        (card.enchantments?.length?'<p>结界　'+card.enchantments.map(c=>esc(c.name)).join('、')+'</p>':'')+
        (['hand','attack','defense'].includes(zone)?'':btn('pile','返回牌堆','link','data-player="'+player+'" data-zone="'+zone+'"'))+
        '</div></div>',true)
}
function showPile(r, player, zone) {
    const side=r.game.sides[player]
    if (zone==='formation') return showCard(r,player,zone,0)
    const cards=zone==='mana'?side.stones:side[zone]
    let hidden=''
    if (zone==='mana') hidden='属性 · '+(side.mana.map(i=>elements[i]).join(' ')||'暂无')
    if (zone==='extra' && player!==r.seat) hidden='剩余 '+side.extraCount+' 张，仅持有者可查看。'
    if (zone==='magic' && side.seaActive) hidden='命运之海 · '+side.sea+' 张盖放牌'
    let content=''
    if (Array.isArray(cards)) {
        cards.forEach((c,i)=>{
            if (!c.id) return
            const enabled = actionsFor(r,player,zone,i,c).length
            content+=btn('card',art(c)+'<span>'+esc(c.name)+'</span>',
                'pile-card'+(enabled?' enabled':''),'data-player="'+player+'" data-zone="'+zone+'" data-slot="'+i+'"')
        })
    }
    showSheet('pile',r.seats[player]+' · '+zoneNames[zone],
        (hidden?'<p>'+esc(hidden)+'</p>':'')+(content?'<div class="pile-grid">'+content+'</div>':hidden?'':'<p>当前区域为空。</p>'),true)
}
function confirmExit(kind) {
    const text = kind==='leave'?'认输并离开':'认输并回到房间'
    showSheet('exit','结束本局','<p>确认后本局将判对方获胜。</p><div class="options">'+
        btn('dismiss','继续对局')+btn('confirm-'+kind,text,'danger')+'</div>')
}
// 查看手牌不复用出牌按钮，不重建下层的效果表单或更改裁判步骤。
function closeHandView() {
    const view = shadow.querySelector('dialog.hand-view')
    if (view) {
        view.close()
        view.remove()
    }
}

function inspectHand(r,index=-1) {
    if (r.seat < 0 || !sheet.open) return
    const cards = r.game.sides[r.seat].hand
    let view = shadow.querySelector('dialog.hand-view')
    if (!view) {
        view = document.createElement('dialog')
        view.className = 'sheet wide hand-view'
        view.setAttribute('aria-label','我的手牌')
        view.addEventListener('cancel',event=>{event.preventDefault();closeHandView()})
        shadow.append(view)
    }
    const card = cards[index]
    const header = '<div class="sheet-title"><h2>我的手牌 · '+cards.length+'</h2>'+
        btn('close-hand','返回选择','primary')+'</div>'
    view.innerHTML = header + (card ?
        '<div class="inspector"><div class="card-art">'+art(card,true)+'</div><div class="description">'+
        btn('inspect-hand','返回手牌','link')+'<h3>'+esc(card.name)+'</h3><p>法力门槛　'+esc(card.cost)+
        '</p><p class="effect">'+esc(card.effect||'无额外说明')+'</p></div></div>' :
        cards.length ? '<div class="pile-grid">'+cards.map((c,i)=>btn('hand-detail',art(c)+'<span>'+esc(c.name)+'</span>',
            'pile-card','data-slot="'+i+'"')).join('')+'</div>' : '<p>当前没有手牌。</p>')
    if (!view.open) view.showModal()
    view.scrollTop = 0
}

function battleAction(type, data) {
    const r=state.room
    if (!r?.game) return
    switch(type) {
    case 'play':
        if (r.seat===r.game.actor && Number(data.step)===r.game.step)
            send('play',{step:r.game.step,index:Number(data.index)})
        return
    case 'inspect-hand': return inspectHand(r)
    case 'hand-detail': return inspectHand(r,Number(data.slot))
    case 'close-hand': return closeHandView()
    case 'choices': return showChoices(r)
    case 'card': return showCard(r,Number(data.player),data.zone,Number(data.slot))
    case 'pile': return showPile(r,Number(data.player),data.zone)
    case 'audience':
        return showSheet('audience','观战席 · '+r.watching,
            (r.watchers.length?'<div class="audience">'+r.watchers.map(name=>'<span>'+avatar(name)+esc(name)+'</span>').join('')+'</div>':'<p>暂无观战者</p>')+
            btn('invite','复制邀请链接','full'))
    case 'journal':
        return showSheet('journal','对战记录','<ol>'+[...r.game.history].reverse().map(item=>
            '<li><small>第 '+item.turn+' 回合</small> '+esc(r.seats[item.seat])+'　'+esc(item.text)+'</li>').join('')+'</ol>'+
            (r.game.history.length?'':'<p>正在确认起手。</p>'))
    case 'game-menu':
        return showSheet('menu',r.title,'<p>房间号 '+r.number+'　'+ruleLabel(r.rules)+'　'+
            (r.seat<0?'观战中':r.seat===0?'一号位':'二号位')+'</p><div class="menu-actions">'+
            btn('dismiss','继续'+(r.seat<0?'观战':'游戏'),'primary')+btn('invite','复制邀请链接')+
            (r.seat<0?'':btn('concede','认输'))+btn('leave',r.seat<0?'离开观战':'离开房间','danger')+'</div>')
    case 'concede': return confirmExit(type)
    case 'confirm-concede': return send('concede')
    case 'confirm-leave': return send('leave')
    }
}
