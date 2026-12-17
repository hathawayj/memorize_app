import {snapshot,readShare,levels,weekStart} from './shares.mjs'
import {calendarDay,phase} from './schedule.mjs'
export function setupSharing({mountBox,sharedHand,personalExamples,person,readFamily,cardsFor,samplePeers,getCards,receive,esc,formatDay}){
  const $=id=>document.getElementById(id)
  const key=cardsFor(person.id)
  const read=(k,initial)=>JSON.parse(localStorage.getItem(k) || JSON.stringify(initial))
  const put=(k,v)=>localStorage.setItem(k,JSON.stringify(v))
  const say=text=>{$('shareMessage').textContent=text}
  const guarded=fn=>async(...args)=>{try{await fn(...args)}catch(e){if(e.name!=='AbortError')say(e.message)}}
  const build=level=>snapshot(person.name,getCards(),level)
  let lastUpload='',busy=false
  async function api(method,token,data,origin=location.origin){
    const res=await fetch(origin+'/api/week',{method,headers:{...(token?{Authorization:'Bearer '+token}:{}),...(data?{'Content-Type':'application/json'}:{})},body:data?JSON.stringify(data):undefined})
    if(!res.ok)throw Error(method==='GET'?'This weekly link is unavailable.':'Weekly links require the MemoryVerse sharing server. You can also share a file now.')
    return res.json()
  }
  async function sync(){
    const live=read(key+'.live',null)
    if(!live || busy)return
    const body=build('week'), encoded=JSON.stringify(body)
    if(encoded===lastUpload)return
    busy=true
    try{await api('PUT',live.writer,body);lastUpload=encoded}finally{busy=false}
  }
  async function sendFile(data){
    const file=new File([JSON.stringify(data)],'MemoryVerse-'+data.level+'.memoryverse',{type:'application/json'})
    if(navigator.canShare?.({files:[file]})){await navigator.share({files:[file],title:levels[data.level]});return 'Shared'}
    else{
      const a=document.createElement('a');a.href=URL.createObjectURL(file);a.download=file.name;a.click()
      setTimeout(()=>URL.revokeObjectURL(a.href),30000)
      return 'Downloaded'
    }
  }
  function preview(data){
    const view=$('sharePreview')
    const detail=data.level==='week'?'Week of '+formatDay(weekStart(data.day)):levels[data.level]
    view.innerHTML=`<h3>${esc(data.name)} · ${esc(detail)}</h3><p>${data.cards.length} verses</p>`+data.cards.map((c,i)=>
      `<article><strong>${esc(c.ref)} · ${esc(c.edition)}</strong><p dir="auto">${esc(c.text)}</p>${data.level==='progress'?`<p class="muted">Started ${formatDay(c.start)} · ${c.studies.length} reviews${c.studies.length?' · '+c.studies.map(formatDay).join(', '):''}</p>`:''}<button data-copy="${i}" ${getCards().some(v=>v.id===c.id)?'disabled':''}>${getCards().some(v=>v.id===c.id)?'In my box':'Add to my box'}</button></article>`).join('')
    view.onclick=guarded(e=>{
      const btn=e.target.closest('[data-copy]');if(!btn)return
      const start=receive(data.cards[Number(btn.dataset.copy)])
      if(start!=null){btn.disabled=true;btn.textContent='In my box';say('Scheduled for '+formatDay(start)+'.')}
    })
  }
  function receivedCollections(){
    const items=read(key+'.inbox',[])
    const feeds=read(key+'.feeds',[])
    const local=readFamily().people.filter(member=>read(cardsFor(member.id)+'.always',[]).includes(person.id))
    const examples=readFamily().people.filter(member=>member.id!==person.id && samplePeers.includes(member.id))
    return [
      ...examples.map(member=>({name:member.name,level:'progress',stamp:'Sample history',
        load:()=>snapshot(member.name,read(cardsFor(member.id),[]),'progress')})),
      ...items.map(d=>({name:d.name,level:d.level,stamp:formatDay(d.day),load:()=>d})),
      ...local.map(member=>({name:member.name,level:'week',stamp:'Weekly update',load:()=>{
        if(!read(cardsFor(member.id)+'.always',[]).includes(person.id))throw Error('This weekly share has ended.')
        return snapshot(member.name,read(cardsFor(member.id),[]),'week')
      }})),
      ...feeds.map(feed=>({name:feed.name,level:'week',stamp:'Weekly link',load:async()=>{
        const data=readShare(await api('GET',feed.token))
        if(weekStart(data.day)<weekStart(calendarDay())){data.cards=[];data.day=calendarDay()}
        return data
      }}))
    ]
  }
  function inbox(){
    const rows=receivedCollections().map(item=>({label:item.name+' · '+levels[item.level]+' · '+item.stamp,open:async()=>preview(await item.load())}))
    $('inbox').innerHTML=rows.map((r,i)=>`<button data-item="${i}">${esc(r.label)}</button>`).join('') || '<p class="muted">No shares received yet.</p>'
    $('inbox').onclick=guarded(async e=>{const btn=e.target.closest('[data-item]');if(btn)await rows[Number(btn.dataset.item)].open()})
  }
  function subscriptions(){
    const ids=read(key+'.always',[]),live=read(key+'.live',null)
    $('subscriptions').innerHTML=ids.map(id=>`<button data-stop="${esc(id)}">Stop weekly sharing with ${esc(readFamily().people.find(p=>p.id===id)?.name || 'profile')}</button>`).join('')+(live?'<button id="copyLive">Show weekly link</button><button id="stopLive">Stop weekly link</button>':'')
    $('subscriptions').onclick=guarded(async e=>{
      if(e.target.dataset.stop){put(key+'.always',ids.filter(id=>id!==e.target.dataset.stop));subscriptions()}
      if(e.target.id==='stopLive'){await api('DELETE',live.writer);localStorage.removeItem(key+'.live');subscriptions();say('Weekly link stopped.')}
      if(e.target.id==='copyLive')showLink(live)
    })
  }
  function showLink(live){
    const url=new URL(location.pathname,location.origin);url.hash='week='+live.reader
    const local=['localhost','127.0.0.1','[::1]'].includes(url.hostname)
    say((local?'Local preview link. Use a reachable HTTPS host to share with another phone. ':'Anyone with this link can read your current week. ')+url.href)
    if(navigator.share)return navigator.share({url:url.href,title:person.name+' · MemoryVerse week'}).catch(()=>{})
  }
  function configure(){
    const level=$('shareLevel').value
    const count=build(level).cards.length
    const recipient=$('recipient').selectedOptions[0]
    const who=recipient?.value?recipient.textContent.split(' · ')[0]:'Whoever opens the file'
    const n=count+' '+(count===1?'verse':'verses')
    const detail={
      week:n+' you practiced this week, with the scripture text. No start dates or study history.',
      box:n+' from your box, with the scripture text. No start dates or study history. They can file their own copy.',
      progress:n+' from your box, plus the day you started each one and every day you studied it.'}[level]
    $('scopeNote').textContent=who+' will see '+detail
    $('sendShare').textContent=recipient?.value?'Send to '+recipient.textContent.split(' · ')[0]:'Share card file'
    $('sendShare').disabled=!count
    $('alwaysShare').hidden=level!=='week'
  }
  function setShareMode(mode){
    const send=mode==='send'
    $('sendPanel').hidden=!send;$('receivedPanel').hidden=send
    $('showSend').setAttribute('aria-pressed',String(send))
    $('showReceived').setAttribute('aria-pressed',String(!send))
    say('')
  }
  $('showSend').onclick=()=>setShareMode('send')
  $('showReceived').onclick=()=>setShareMode('received')
  $('recipient').onchange=configure
  function open(mode='send'){
    setShareMode(mode==='received'?'received':'send')
    $('shareTitle').textContent='Sharing · '+person.name
    $('familyDialog').close()
    $('recipient').innerHTML='<option value="">Another device</option>'+readFamily().people.filter(p=>p.id!==person.id).map(p=>`<option value="${esc(p.id)}">${esc(p.name)} · this device</option>`).join('')
    $('sharePreview').replaceChildren();say('');configure();subscriptions();inbox()
    if(!$('sharing').open)$('sharing').showModal()
  }
  $('shareSettings').onclick=open
  $('shareTop').onclick=open
  $('shareTop').disabled=false
  $('closeShare').onclick=()=>$('sharing').close()
  $('shareLevel').onchange=configure
  $('sendShare').onclick=guarded(async()=>{
    const id=$('recipient').value,data=build($('shareLevel').value)
    if(!id){const action=await sendFile(data);say(action+' '+data.cards.length+' '+(data.cards.length===1?'card':'cards')+'. Recipients can open the file in Sharing → Received.');return}
    const dest=cardsFor(id)+'.inbox'
    put(dest,[data,...read(dest,[])]);say('Delivered to '+readFamily().people.find(p=>p.id===id).name+'.')
  })
  $('alwaysShare').onclick=guarded(async()=>{
    const id=$('recipient').value
    if(id){put(key+'.always',[...new Set([...read(key+'.always',[]),id])]);say('Weekly sharing is on.')}
    else{
      let live=read(key+'.live',null)
      if(!live){live=await api('POST',null,build('week'));put(key+'.live',live)}
      await showLink(live)
    }
    subscriptions()
  })
  $('receiveFile').onclick=()=>$('shareFile').click()
  $('shareFile').onchange=guarded(async e=>{
    const file=e.target.files[0];e.target.value='';if(!file)return
    const data=readShare(JSON.parse(await file.text()))
    put(key+'.inbox',[data,...read(key+'.inbox',[])]);inbox();preview(data)
  })
  async function acceptLink(){
    const match=/^#week=([A-Za-z0-9_-]{43})$/.exec(location.hash)
    if(!match)return
    open('received')
    const token=match[1], data=readShare(await api('GET',token))
    const feeds=read(key+'.feeds',[]).filter(f=>f.token!==token)
    put(key+'.feeds',[...feeds,{name:data.name,token}])
    history.replaceState(null,'',location.pathname+location.search);inbox()
    if(weekStart(data.day)===weekStart(calendarDay()))preview(data)
    else say('Connected. No update for this week yet.')
  }
  guarded(acceptLink)()
  window.addEventListener('focus',()=>sync().catch(()=>{}))
  setInterval(()=>sync().catch(()=>{}),30000)
  let shelfMode='box'
  function friends(host){
    const examples=personalExamples.map(example=>({name:example.name,level:'progress',stamp:'One-year sample',
      load:async()=>snapshot(example.name,await example.loadCards(),'progress')}))
    const entries=[...receivedCollections(),...examples]
    const allCollections=[...entries.filter(item=>item.level!=='week'),...entries.filter(item=>item.level==='week'),
      ...entries.filter(item=>item.level==='progress').map(item=>({...item,weeklyHand:true}))]
    host.innerHTML=`<section class="friends-page"><div class="row"><h1>Friends &amp; Family</h1><button id="familyShares">Sharing</button></div><div class="shelf-switch view-switch" role="group" aria-label="Family collection view"><button data-kind="hand" aria-controls="collectionShelf"><img src="assets/hand.svg" width="45" height="39" alt="">Hand</button><button data-kind="box" aria-controls="collectionShelf"><img src="assets/box.svg" width="45" height="39" alt="">Box</button></div><div id="collectionShelf"></div><div id="friendDetail"></div></section>`
    $('familyShares').onclick=open
    const shelf=$('collectionShelf'), detail=$('friendDetail')
    let collections=[]
    host.querySelectorAll('[data-kind]').forEach(tab=>tab.onclick=()=>{
      shelfMode=tab.dataset.kind
      showShelf()
    })
    function showShelf(){
      collections=allCollections.filter(item=>Boolean(item.level==='week'||item.weeklyHand)===(shelfMode==='hand'))
      host.querySelectorAll('[data-kind]').forEach(tab=>tab.setAttribute('aria-pressed',String(tab.dataset.kind===shelfMode)))
      detail.replaceChildren()
      shelf.hidden=false
      shelf.className='collection-shelf '+shelfMode+'-shelf'
      shelf.innerHTML=collections.map((item,i)=>{
        const week=item.level==='week'||item.weeklyHand
        const kind=week?'Weekly hand':item.level==='progress'?'Box and progress':'Card box'
        return `<button class="shelf-object ${week?'bound-hand':'archive-box'}" data-shelf="${i}"><span class="object-label"><strong>${esc(item.name)}</strong><small>${kind} · ${esc(item.stamp)}</small></span></button>`
      }).join('') || `<div class="shelf-empty"><h2>No shared ${shelfMode==='hand'?'hands':'boxes'} yet</h2><button class="primary" id="receiveShelf">Open a shared card file</button></div>`
      if($('receiveShelf')) $('receiveShelf').onclick=()=>{open('received');$('receiveFile').click()}
    }
    shelf.onclick=async event=>{
      const button=event.target.closest('[data-shelf]')
      if(!button)return
      const item=collections[Number(button.dataset.shelf)]
      button.disabled=true
      try{
        const data=await item.load()
        if(!button.isConnected)return
        shelf.hidden=true
        let filter='all', tableOpen=false, selectedDay=data.day
        let monday=weekStart(data.day)
        const firstWeek=weekStart(data.cards.reduce((first,c)=>Math.min(first,c.start??data.day),data.day))
        const weekday=new Intl.DateTimeFormat(undefined,{weekday:'short',timeZone:'UTC'})
        function daySelector(){
          const weeks=`<div class="week-browser"><button data-week="-1" aria-label="Previous week" ${monday<=firstWeek?'disabled':''}>‹</button><strong>Week of ${formatDay(monday)}</strong><button data-week="1" aria-label="Next week" ${monday>=weekStart(data.day)?'disabled':''}>›</button></div>`
          return weeks+'<div class="week-days" role="group" aria-label="Choose a daily hand">'+Array.from({length:7},(_,i)=>{
            const d=monday+i
            return `<button data-hand-day="${d}" aria-label="${formatDay(d)}" aria-pressed="${d===selectedDay}">${weekday.format(new Date(d*86400000))}<b>${new Date(d*86400000).getUTCDate()}</b></button>`
          }).join('')+'</div>'
        }
        let displayedCard
        function summary(keepId){
          const mine=new Map(getCards().map(c=>[c.id,c]))
          const shown=item.weeklyHand?data.cards.filter(c=>phase(c.start,selectedDay)):data.cards
          if(item.weeklyHand || data.level==='week'){
            detail.innerHTML=`<button id="backShelf">← Family hands</button><div class="workspace" id="sharedHand"></div>${item.weeklyHand?daySelector():'<p class="muted">Week of '+formatDay(weekStart(data.day))+'</p>'}`
            sharedHand($('sharedHand'),shown,data.name,selectedDay)
            return
          }
          const common=shown.filter(c=>mine.has(c.id))
          const fresh=shown.length-common.length
          const books=new Set(shown.map(c=>c.bookName || c.ref.slice(0,-(c.chapter+':'+c.number).length).trim()))
          const chapters=new Set(shown.map(c=>c.ref.slice(0,c.ref.lastIndexOf(':'))))
          const progress=data.level==='progress'
          const reviews=list=>list.reduce((sum,c)=>sum+c.studies.length,0)
          const subset=shown.filter(c=>filter==='all'||filter==='reviews'||(filter==='common')===mine.has(c.id))
          if(progress)subset.sort((a,b)=>a.start-b.start)
          const stat=(group,label,n,caption)=>`<button class="summary-note" data-filter="${group}" aria-pressed="${filter===group}"><small>${label}</small><strong>${n}</strong><span>${caption}</span></button>`
          detail.innerHTML=`<button id="backShelf">← Shared shelf</button><h2>${esc(data.name)}’s ${data.level==='week'||item.weeklyHand?'weekly hand':'box'}</h2><p class="muted">${data.level==='week'?'Week of '+formatDay(weekStart(data.day)):'Shared '+formatDay(data.day)}</p>
          ${item.weeklyHand?daySelector():''}
          ${item.weeklyHand?`<p>${selectedDay>data.day?'Scheduled for '+formatDay(selectedDay):shown.filter(c=>c.studies.includes(selectedDay)).length+' of '+shown.length+' reviewed on '+formatDay(selectedDay)}</p>`:''}
          <div class="workspace shared-box" id="friendBox"></div>
          <div class="shared-copy"><button id="saveFront">Add to my box</button><span id="copyNotice" role="status"></span></div>
          <h3>Inside this ${item.weeklyHand||data.level==='week'?'hand':'box'}</h3>
          <div class="summary-deck">${stat('all','All verses',shown.length,books.size+' books · '+chapters.size+' chapters')}${stat('common','In common',common.length,'In both boxes')}${stat('new','New to me',fresh,'To discover')}
          ${progress?stat('reviews','Recorded reviews',reviews(shown),reviews(common)+' theirs / '+reviews(common.map(c=>mine.get(c.id)))+' yours on shared verses'):''}</div><div id="statTable"></div>`
          if(tableOpen){
            const titles={all:'All verses',common:'Verses in common',new:'Verses new to me',reviews:'Recorded reviews'}
            const rows=filter==='reviews'?[...subset].sort((a,b)=>b.studies.length-a.studies.length):subset
            $('statTable').innerHTML=`${filter==='common' && rows.length?'<button class="primary" id="practiceTogether">Practice together</button>':''}<table><caption>${titles[filter]} · ${rows.length}</caption><thead><tr><th>Verse</th>${progress?'<th>'+esc(data.name)+'’s reviews</th>':''}<th>My box</th></tr></thead><tbody>${rows.map(c=>{
              const myCard=mine.get(c.id)
              return `<tr><th scope="row">${esc(c.ref)} <small>${esc(c.edition)}</small></th>${progress?'<td>'+c.studies.length+'</td>':''}<td>${myCard?myCard.studies.length+' reviews':'New to me'}</td></tr>`
            }).join('') || '<tr><td colspan="3">No verses in this group.</td></tr>'}</tbody></table>`
          }
          displayedCard=null
          const save=$('saveFront')
          save.hidden=!subset.length
          mountBox($('friendBox'),subset,{shared:true,initial:Math.max(0,subset.findIndex(c=>c.id===keepId)),onCard:card=>{
            displayedCard=card
            save.disabled=mine.has(card.id)
            save.textContent=save.disabled?'In my box':'Add to my box'
            $('copyNotice').textContent=''
          }})

        }
        detail.onclick=e=>{
          if(e.target.closest('#backShelf')){showShelf();shelf.querySelector('[data-shelf="'+button.dataset.shelf+'"]')?.focus();return}
          if(e.target.closest('#practiceTogether')){
            const myIds=new Set(getCards().map(c=>c.id))
            const overlap=data.cards.filter(c=>myIds.has(c.id))
            detail.innerHTML=`<button id="returnToComparison">← Back to comparison</button><h2>Practice with ${esc(data.name)}</h2><p class="muted">Take turns reciting the verses in both boxes.</p><div class="workspace" id="sharedHand"></div>`
            sharedHand($('sharedHand'),overlap,data.name,data.day,true)
            $('returnToComparison').focus()
            return
          }
          if(e.target.closest('#returnToComparison')){summary();$('practiceTogether')?.focus();return}
          const weekTab=e.target.closest('[data-week]')
          if(weekTab){const delta=Number(weekTab.dataset.week)*7;monday+=delta;selectedDay+=delta;summary();detail.querySelector('[aria-pressed="true"][data-hand-day]').focus();return}
          const dayTab=e.target.closest('[data-hand-day]')
          if(dayTab){selectedDay=Number(dayTab.dataset.handDay);summary();detail.querySelector('[data-hand-day="'+selectedDay+'"]').focus();return}
          const tab=e.target.closest('[data-filter]')
          if(tab){
            filter=tab.dataset.filter;tableOpen=true;summary()
            $('statTable').scrollIntoView({block:'nearest'})
          }
          if(e.target.closest('#saveFront') && displayedCard){
            try{
              const id=displayedCard.id,start=receive(displayedCard)
              summary(id)
              $('copyNotice').textContent=start==null?'Already in your box.':'Added for '+formatDay(start)+'.'
            }catch(error){$('copyNotice').textContent=error.message}
          }
        }
        summary();$('backShelf').focus({preventScroll:true})
      }catch(error){if(button.isConnected)detail.textContent=error.message}
      finally{button.disabled=false}
    }
    showShelf()
    $('sharing').onclose=()=>{if(shelf.isConnected)friends(host);else $('sharing').onclose=null}
  }
  return {friends,sync:()=>sync().catch(()=>{})}
}
