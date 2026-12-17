import {setupSharing} from './sharing.js'
import {calendarDay, phase} from './schedule.mjs'
const $ = id => document.getElementById(id)
const settings = (()=>{try{return JSON.parse(localStorage.getItem('mv.settings')||'{}')}catch{return {}}})()
function applySettings(){
  document.documentElement.style.fontSize=(settings.size||16)+'px'
  if(settings.theme&&settings.theme!=='auto') document.documentElement.dataset.theme=settings.theme
  else delete document.documentElement.dataset.theme
}
applySettings()
const esc = value => String(value).replace(/[&<>"']/g, c => ({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'})[c])
const options = (values, selected) => values.map(([id,name]) => `<option value="${esc(id)}" ${id===selected?'selected':''}>${esc(name)}</option>`).join('')
const modes = ['Read','Blanks','Initials','Recall']
let blankStep = 3
let round = 1
const stepLabel = n => n===1?'every word':'every '+n+(n===2?'nd':'rd')+' word'
// A card is in a hand when the schedule says so, or when it was marked "Needs work" yesterday.
const isDue=(card,date)=>Boolean(phase(card.start,date)) || card.retry===date
const demo = new URLSearchParams(location.search).get('demo') === 'six-months'
const yearFamily=new URLSearchParams(location.search).get('demo')==='family-year'
const samplePeople=[{id:'owner',name:'My profile'},{id:'avery',name:'Avery'},{id:'jordan',name:'Jordan'},{id:'sam',name:'Sam'}]
const familyKey=yearFamily?'everleaf.yearFamily.people':demo?'everleaf.demo.family':'everleaf.family'
const initialFamily={active:'owner',people:yearFamily?samplePeople:[samplePeople[0]]}
const readFamily=()=>JSON.parse(localStorage.getItem(familyKey) || JSON.stringify(initialFamily))
const family=readFamily()
const person=family.people.find(item=>item.id===family.active) || family.people[0]
const ownerCardKey=yearFamily?'everleaf.yearFamily.cards':demo?'everleaf.demo.sixMonths.cards':'everleaf.cards'
function cardsFor(id){return id==='owner'?ownerCardKey:ownerCardKey+'.'+id}
const cardKey=cardsFor(person.id)
let cards = JSON.parse(localStorage.getItem(cardKey) || '[]')
let day = calendarDay(), page = 'study', mode = 0, revealed = false, index = 0
let pack, book, chapter, current, suggested, sharingUI
if(yearFamily){
  document.querySelector('.brand').href='?demo=family-year'
  $('date').insertAdjacentHTML('beforebegin','<div class="demo-note">One-year family sample <a href="./">My personal box</a></div>')
} else if (demo) {
  document.querySelector('.brand').href = '?demo=six-months'
  $('date').insertAdjacentHTML('beforebegin','<div class="demo-note">Six-month sample history <a href="./">Back to my cards</a></div>')
}
const db = new Promise((resolve,reject) => {
  const req = indexedDB.open('everleaf',1)
  req.onupgradeneeded = () => req.result.createObjectStore('packs')
  req.onsuccess = () => resolve(req.result)
  req.onerror = () => reject(req.error)
})
const builtinPack='bible-kjv-1769-en'
const legacyScope=yearFamily?'yearFamily':demo?'demo':'active'
const activeKey=person.id==='owner'?legacyScope:legacyScope+'.'+person.id
const catalog=new Map()
let packBusy=false,ready=false
async function readStored(key,all=false) {
  const store=(await db).transaction('packs').objectStore('packs')
  const request=all?store.getAll(key):store.get(key)
  return new Promise((resolve,reject)=>{
    request.onsuccess=()=>resolve(request.result)
    request.onerror=()=>reject(request.error)
  })
}
async function rememberPack(meta,file){
  const bytes=file && await file.arrayBuffer()
  const tx=(await db).transaction('packs','readwrite')
  const store=tx.objectStore('packs')
  if(file){
    store.put(bytes,[activeKey,'file',meta.id])
    store.put({id:meta.id,title:meta.title || meta.id},[activeKey,'title',meta.id])
  }
  store.put(meta.id,activeKey)
  await new Promise((resolve,reject)=>{
    tx.oncomplete=resolve
    tx.onabort=()=>reject(tx.error)
  })
  catalog.set(meta.id,meta.title || meta.id)
}
async function loadEdition(id){
  const stored=await readStored([activeKey,'file',id])
  if(stored) return readPack(stored)
  if(id!==builtinPack) throw Error('This pack is unavailable on this device.')
  const response=await fetch('assets/kjv.scripturepack')
  if(!response.ok) throw Error('Could not load the included Bible.')
  return readPack(await response.blob())
}
async function openLibrary(){
  const titles=await readStored(IDBKeyRange.bound([activeKey,'title'],[activeKey,'title',[]]),true)
  for(const item of titles) catalog.set(item.id,item.title)
  const saved=await readStored(activeKey)
  if(saved instanceof Blob){
    const data=await readPack(saved)
    await rememberPack(data.meta,saved)
    return data
  }
  return saved && catalog.has(saved)?loadEdition(saved):null
}
async function readPack(file) {
  const zip = readZip(file instanceof ArrayBuffer ? file : await file.arrayBuffer())
  const meta = JSON.parse(await zip.text('manifest.json'))
  if (typeof meta.id!=='string' || !meta.id || !meta.books?.length) throw Error('Choose a scripturepack containing scripture text.')
  const books = []
  for (const b of meta.books) {
    const path = 'books/'+b.code+'.jsonl'
    if (!zip.has(path)) continue
    const rows = (await zip.text(path)).trim().split(/\r?\n/).filter(Boolean).map(JSON.parse)
    // A verse that closes a book can come as blocks (verse plus a colophon) instead of text; only fill gaps, since Psalm 119 headings also use blocks.
    const hasText = new Set(rows.filter(v => v.c && v.v && typeof v.text==='string').map(v => v.c+':'+v.v))
    const usable = rows.filter(v => v.c && v.v).flatMap(v => {
      if (typeof v.text==='string') return [v]
      const first = (v.blocks||[]).find(x => x.type==='prose' && x.text)
      if (!first || hasText.has(v.c+':'+v.v)) return []
      hasText.add(v.c+':'+v.v)
      return [{...v, text:first.text}]
    })
    const verses = usable.map(v => ({
      id:JSON.stringify([meta.id,b.code,v.c,v.v]), chapter:String(v.c), number:v.v,
      bookName:b.name, ref:b.name+' '+v.c+':'+v.v, edition:meta.abbreviation || meta.title,
      text:v.text.replace(/\{n\|[^}]*\}/g,'').replace(/\{(?:sc|i)\|([^{}]*)\}/g,'$1').replace(/\\([{}\\])/g,'$1')
    }))
    if (verses.length) books.push({...b,verses})
  }
  if (!books.length) throw Error('This pack has no selectable verses.')
  return {meta,books}
}
function activate(data) {
  pack=data
  book=data.books.find(b=>b.code==='PSA') || data.books[0]
  suggested=book.verses.find(v=>v.chapter==='23' && v.number===1) || book.verses[0]
  chapter=suggested.chapter
}
let sampleSources
async function loadSampleSources(){
  if(sampleSources)return sampleSources
  const sources=await Promise.all(['lds-bom-1920-en','lds-dc-1921-en'].map(async id=>{
    const response=await fetch('assets/'+id+'.scripturepack')
    if(!response.ok)throw Error('Could not open the family sample scriptures.')
    const data=await readPack(await response.blob())
    return data.books.filter(book=>book.code!=='OFD').flatMap(book=>book.verses)
  }))
  sampleSources=sources
  return sources
}
async function yearDeck(memberIndex){
  const sources=await loadSampleSources()
  const first=day-364
    // Each pair of days introduces one verse from each collection. Weekly
    // stretches of consecutive verses give each person chapters to revisit.
    const deck=[], used=new Set()
    for(let i=0;i<365;i++){
      const source=sources[i%2]
      const pair=Math.floor(i/2)
      const shared=pair%7<3
      let position=(Math.floor(pair/7)*239+pair%7+(shared?0:memberIndex*541))%source.length
      while(used.has(source[position].id)) position=(position+1)%source.length
      const verse=source[position],start=first+i,studies=[]
      used.add(verse.id)
      for(let date=start;date<day;date++){
        if(phase(start,date) && (date*7+i+memberIndex*11)%[23,13,17,19][memberIndex]!==0) studies.push(date)
      }
      deck.push({...verse,start,studies})
    }
    return deck
}
async function seedFamilyYear(){
  const marker=familyKey+'.initialized'
  if(localStorage.getItem(marker))return
  for(const [memberIndex,member] of samplePeople.entries()){
    const deck=await yearDeck(memberIndex)
    const memberKey=cardsFor(member.id)
    if(!localStorage.getItem(memberKey))localStorage.setItem(memberKey,JSON.stringify(deck))
  }
  if(!localStorage.getItem(familyKey))localStorage.setItem(familyKey,JSON.stringify(initialFamily))
  localStorage.setItem(marker,'1')
  cards=JSON.parse(localStorage.getItem(cardKey)||'[]')
}
async function fillSampleHistory() {
  const seedKey = cardKey + '.sixMonthsInitialized'
  if (localStorage.getItem(seedKey) || (demo && localStorage.getItem(cardKey) !== null)) return
  const first = new Date(day * 86400000)
  first.setUTCMonth(first.getUTCMonth()-6,1)
  const originalDate = new Date(day * 86400000).getUTCDate()
  const monthEnd = new Date(Date.UTC(first.getUTCFullYear(),first.getUTCMonth()+1,0)).getUTCDate()
  first.setUTCDate(Math.min(originalDate,monthEnd))
  const start = first.getTime()/86400000
  const readings = [['PSA',23],['MAT',5],['PRO',3],['JHN',15],['ROM',8],['PHP',4],['ISA',40],['PSA',119]]
  const verses = readings.flatMap(([code,chapter]) => pack.books.find(b=>b.code===code)?.verses.filter(v=>v.chapter===String(chapter)) || [])
  const occupied = new Set(cards.map(card=>card.start))
  const used = new Set(cards.map(card=>card.id))
  const end = day + (demo ? 7 : 0)
  const dates = []
  for(let date=start;date<=end;date++) {
    if(!occupied.has(date)) dates.push(date)
  }
  const selected = []
  function takeVerses(candidates) {
    for(const verse of candidates) {
      if(selected.length===dates.length) return
      if(used.has(verse.id)) continue
      selected.push(verse)
      used.add(verse.id)
    }
  }
  takeVerses(verses)
  for(const book of pack.books) takeVerses(book.verses)
  if(selected.length<dates.length) {
    const fallback=await readPack(await (await fetch('assets/kjv.scripturepack')).blob())
    for(const book of fallback.books) takeVerses(book.verses)
  }
  const history = selected.map((verse,i)=>{
    const added=dates[i]
    const studies=[]
    for(let date=added;date<day;date++) {
      if(phase(added,date)) studies.push(date)
    }
    return {...verse,start:added,studies}
  })
  if(history.length && !commit([...cards,...history].sort((a,b)=>a.start-b.start))) return false
  localStorage.setItem(seedKey,'1')
  return true
}
async function includeLongVerse() {
  const edition='bible-kjv-1769-en'
  const id=JSON.stringify([edition,'EST',8,9])
  let card=cards.find(item=>item.id===id)
  if(!card) {
    const source=pack?.meta.id===edition ? pack : await readPack(await (await fetch('assets/kjv.scripturepack')).blob())
    const verse=source.books.find(book=>book.code==='EST').verses.find(item=>item.id===id)
    card={...verse,start:day,studies:[]}
    if(!commit([card,...cards])) return false
  }
  if(!card.studies.includes(day)) {
    const position=cards.filter(item=>isDue(item,day)).indexOf(card)
    if(position>=0) index=position
  }
  return true
}
function commit(next) {
  try { localStorage.setItem(cardKey,JSON.stringify(next)); cards=next; sharingUI?.sync(); return true }
  catch { $('message').textContent='Device storage is full. Your changes could not be saved.'; return false }
}
function add(verse) {
  const [card]=chapterPlan([verse])
  if (!card || !commit([...cards,card])) return
  if(card.start===day){
    index=cards.filter(c=>isDue(c,day)).length-1
    activeView='hand';navigate('study')
  }else{
    library()
    $('packStatus').textContent=card.ref+' is scheduled for '+formatDay(card.start)+'.'
    const filedButton=Array.from(document.querySelectorAll('[data-add]')).find(button=>button.getAttribute('aria-label')==='Filed '+card.ref)
    const row=filedButton?.closest('.verse')
    if(row){row.tabIndex=-1;row.focus({preventScroll:true})}
  }
}
const dateLabel = new Intl.DateTimeFormat(undefined,{month:'short',day:'numeric',year:'numeric',timeZone:'UTC'})
function formatDay(value) { return dateLabel.format(new Date(value*86400000)) }

function trackingStrip(card) {
  const start = card.start
  const studied = new Set(card.studies)
  const firstDay = new Date(start * 86400000)
  function box(label, date) {
    const complete = studied.has(date)
    const description = formatDay(date) + (complete ? ' · studied' : ' · unmarked')
    return `<span class="track-box ${complete?'inked':''}" role="img" aria-label="${description}" title="${description}">${label}</span>`
  }
  const weekdays = ['M','T','W','Th','F','S','Su']
  const daily = weekdays.map((label,i) => box(label,start + (i+8-firstDay.getUTCDay())%7))
  const weekly = [1,2,3,4].map(i => box(i,start+7*i))
  const monthly = [...studied].filter(date => phase(start,date)==='Monthly')
  const tallies = monthly.map((date,i) => `<i class="${i%5===4?'fifth':''}" title="${formatDay(date)}"></i>`).join('')
  return `<div class="tracking"><div><small>Daily</small><div class="track-row">${daily.join('')}</div></div>
    <div><small>Weekly</small><div class="track-row">${weekly.join('')}</div></div>
    <div><small>Monthly · day ${firstDay.getUTCDate()}</small><div class="tallies" role="img" aria-label="${monthly.length} monthly reviews">${tallies || '—'}</div></div></div>`
}

function chapterPlan(rows) {
  const existing = new Set(cards.map(card => card.id))
  const reserved = new Set(cards.map(card => card.start))
  let start = day
  const plan = []
  for (const verse of rows) {
    if (existing.has(verse.id)) continue
    while (reserved.has(start)) start++
    plan.push({...verse,start,studies:[]})
    existing.add(verse.id)
    start++
  }
  return plan
}

let boxIndex = 0
let boxQuery = ''
let bundleOpen=false
let handDate=null
let activeView = 'hand'
let lastLinkedCard
function showView(view,linkHand=true){
  activeView=view
  const inBox=view==='box'
  $('practicePane').hidden=view!=='hand'
  $('quizPane').hidden=view!=='quiz'
  if(view==='quiz') startQuiz()
  $('cardBox').hidden=!inBox
  if(inBox && linkHand && current?.id!==lastLinkedCard){
    const at=cards.findIndex(card=>card.id===current?.id)
    if(at>=0){boxIndex=at;handDate=null;cardBox()}
  }
  if(inBox){
    lastLinkedCard=current?.id
    centerDateTab()
  }
  syncTabs()
  resetClock()
}
function centerDateTab(){
  const rail=$('dateRail'),tab=rail?.querySelector('[aria-pressed="true"]')
  if(tab && rail.clientWidth) rail.scrollLeft+=tab.getBoundingClientRect().left-rail.getBoundingClientRect().left-(rail.clientWidth-tab.offsetWidth)/2
}
const paperStocks = [
  {minimum:12, name:'amber', label:'12+'},
  {minimum:7, name:'honey', label:'7–11'},
  {minimum:1, name:'cream', label:'1–6'},
  {minimum:0, name:'ivory', label:'0'}
]
function paperStock(card) {
  const count = card.studies?.length || 0
  return paperStocks.find(stock=>count>=stock.minimum).name
}
function paperKey() {
  return '<div class="paper-key"><strong>Study days</strong>' + paperStocks.slice().reverse().map(stock=>
    `<span data-stock="${stock.name}"><i aria-hidden="true"></i>${stock.label}</span>`).join('') + '</div>'
}
function countLabel(n,unit){return n.toLocaleString()+' '+unit+(n===1?'':'s')}

function searchBox(filed,selectCard){
  const input=$('searchCards'), outline=$('boxOutline')
  input.value=boxQuery
  function filter(){
    boxQuery=input.value
    const term=boxQuery.trim().toLocaleLowerCase()
    const books=new Map()
    let chapters=0, verses=0, reviews=0
    const flat=[]
    filed.forEach((card,index)=>{
      const suffix=' '+card.chapter+':'+card.number
      const name=card.bookName || card.ref.slice(0,-suffix.length)
      const reference=card.ref.toLocaleLowerCase()
      const exactPassage=/\s\d+(?::\d+)?$/.test(term)
      if(term && !(exactPassage ? reference===term || reference.startsWith(term+':') :
        [reference,card.text,card.edition].some(value=>value.toLocaleLowerCase().includes(term)))) return
      if(!books.has(name)) books.set(name,{chapters:new Map(),verses:0,reviews:0})
      const book=books.get(name)
      if(!book.chapters.has(card.chapter)){
        book.chapters.set(card.chapter,{entries:[],reviews:0})
        chapters++
      }
      const chapter=book.chapters.get(card.chapter)
      const times=card.studies.length
      flat.push({card,index})
      chapter.entries.push({card,index})
      chapter.reviews+=times
      book.verses++;book.reviews+=times
      verses++;reviews+=times
    })
    $('boxTotals').textContent=[countLabel(books.size,'book'),countLabel(chapters,'chapter'),countLabel(verses,'verse'),countLabel(reviews,'review')].join(' · ')
    const results=$('searchResults')
    if(term){
      results.hidden=false
      results.innerHTML=flat.slice(0,30).map(({card,index})=>`<button data-match="${index}"><span><b>${esc(card.ref)}</b> · ${esc(card.edition)}<em>${esc(card.text)}</em></span><small>${countLabel(card.studies.length,'review')}</small></button>`).join('')
        +(flat.length>30?`<p class="muted">Showing 30 of ${flat.length}. Type more to narrow it down.</p>`:'')
        ||'<p class="muted">No filed verses match this search.</p>'
    }else{results.hidden=true;results.innerHTML=''}
    $('boxGroups').innerHTML=Array.from(books).sort(([a],[b])=>a.localeCompare(b)).map(([name,book])=>{
      const chapterList=Array.from(book.chapters).sort(([a],[b])=>a.localeCompare(b,undefined,{numeric:true})).map(([number,chapter])=>{
        const rows=chapter.entries.sort((a,b)=>Number(a.card.number)-Number(b.card.number)).map(({card,index})=>
          `<button data-match="${index}"><span><b>${esc(card.ref)}</b> · ${esc(card.edition)}<em>${esc(card.text)}</em></span><small>${countLabel(card.studies.length,'review')}</small></button>`).join('')
        return `<details ${term && verses<=40?'open':''}><summary>Chapter ${esc(number)} <small>${countLabel(chapter.entries.length,'verse')} · ${countLabel(chapter.reviews,'review')}</small></summary>${rows}</details>`
      }).join('')
      return `<details ${term?'open':''}><summary>${esc(name)} <small>${countLabel(book.chapters.size,'chapter')} · ${countLabel(book.verses,'verse')} · ${countLabel(book.reviews,'review')}</small></summary>${chapterList}</details>`
    }).join('') || '<p>No filed verses match this search.</p>'
  }
  input.oninput=filter
  const pick=e=>{
    const match=e.target.closest('[data-match]')
    if(!match) return
    selectCard(Number(match.dataset.match))
    outline.open=false
    input.value='';filter()
    const face=$('boxFace')
    face.tabIndex=-1;face.focus({preventScroll:true});face.scrollIntoView({block:'center',behavior:'smooth'})
  }
  $('boxGroups').onclick=pick
  $('searchResults').onclick=pick
  filter()
}
function datedHand(host){
  const iso=new Date(handDate*86400000).toISOString().slice(0,10)
  const label=new Date(handDate*86400000).toLocaleDateString(undefined,{weekday:'long',month:'long',day:'numeric',year:'numeric',timeZone:'UTC'})
  const hand=cards.filter(card=>phase(card.start,handDate))
  const reviewed=hand.filter(card=>card.studies.includes(handDate)).length
  function jump(date,open=false){handDate=date;bundleOpen=open;cardBox()}
  const monday=handDate-(new Date(handDate*86400000).getUTCDay()+6)%7
  host.insertAdjacentHTML('beforeend',`<div class="hand-calendar"><label>Practice date<input id="handDate" type="date" value="${iso}"></label><button id="todayHand">Today</button></div>`)
  $('handDate').onchange=e=>{
    const value=e.target.valueAsNumber
    if(!Number.isFinite(value)){e.target.value=iso;return}
    jump(value/86400000,true)
  }
  $('todayHand').onclick=()=>jump(day,true)
  if(!bundleOpen){
    const bundles=Array.from({length:7},(_,offset)=>{
      const date=monday+offset
      const d=new Date(date*86400000)
      const weekday=d.toLocaleDateString(undefined,{weekday:'long',timeZone:'UTC'})
      const stamp=d.toLocaleDateString(undefined,{month:'short',day:'numeric',timeZone:'UTC'})
      const filed=cards.filter(c=>phase(c.start,date))
      const completed=filed.filter(c=>c.studies.includes(date)).length
      return `<button class="day-bundle" data-date="${date}" ${filed.length?'':'disabled'} aria-label="${weekday}, ${formatDay(date)}, ${countLabel(filed.length,'card')}"><span class="bundle-paper"><small>${weekday}</small><strong>${stamp}</strong><span>${countLabel(filed.length,'card')}</span></span><em>${!filed.length?'No hand':date>day?'Scheduled':completed+' reviewed'}</em></button>`
    }).join('')
    host.insertAdjacentHTML('beforeend',`<div class="week-browser"><button id="bundlePrev" aria-label="Previous week">‹</button><strong>Week of ${formatDay(monday)}</strong><button id="bundleNext" aria-label="Next week">›</button></div><div class="bundle-shelf">${bundles}</div>`)
    $('bundlePrev').onclick=()=>jump(handDate-7)
    $('bundleNext').onclick=()=>jump(handDate+7)
    host.querySelectorAll('[data-date]').forEach(btn=>btn.onclick=()=>jump(Number(btn.dataset.date),true))
    return
  }
  host.insertAdjacentHTML('beforeend',`<button id="closeBundle">← Week’s stacks</button><h3 class="dated-title">${label}</h3><p class="muted">${countLabel(hand.length,'scheduled card')}${handDate<=day?' · '+reviewed+' reviewed':''}</p>${hand.length?'<article id="datedFace" class="flash"></article>':'<p class="empty">No cards scheduled for this date.</p>'}`)
  $('closeBundle').onclick=()=>{jump(handDate);host.querySelector('[data-date="'+handDate+'"]:enabled')?.focus()}
  function select(at,initialPage=0){
    const card=hand[at]
    const asOf={...card,studies:card.studies.filter(date=>date<=handDate)}
    const face=$('datedFace')
    verseObserver.unobserve(face)
    face.dataset.stock=paperStock(asOf)
    const status=card.studies.includes(handDate)?'Reviewed':handDate<day?'No review recorded':'Scheduled'
    face.innerHTML=`<div class="ref card-heading">${esc(card.ref)} <small>${esc(card.edition)}</small></div><p class="quote" dir="auto">${esc(card.text)}</p><div class="foot"><span>${phase(card.start,handDate)} practice</span><span>${status}</span></div>${trackingStrip(asOf)}`
    watchVerse(face.querySelector('.quote'),at,hand.length,initialPage,delta=>select(at+delta,delta<0?Infinity:0))
  }
  if(hand.length) select(0)
}
function cardBox() {
  const host=$('cardBox')
  const previous=host.querySelector('article')
  if(previous) verseObserver.unobserve(previous)
  host.innerHTML=`<div class="row"><h2>Card box</h2><div class="box-mode" role="group" aria-label="Browse box"><button id="allCards" aria-pressed="${handDate===null}">All cards</button><button id="byDate" aria-pressed="${handDate!==null}">Hand by date</button></div></div>`
  $('allCards').onclick=()=>{handDate=null;cardBox()}
  $('byDate').onclick=()=>{handDate??=day;bundleOpen=false;cardBox()}
  if(handDate!==null){datedHand(host);return}
  host.insertAdjacentHTML('beforeend',`<div class="box-search"><input id="searchCards" type="search" aria-label="Search filed verses" placeholder="Search by book, reference, or verse text"><div id="searchResults" class="search-results" role="region" aria-label="Search results" hidden></div><p id="boxTotals" role="status"></p><details id="boxOutline"><summary>Browse by book</summary><div id="boxGroups"></div></details></div>`)
  if(!cards.length){
    searchBox([],()=>{})
    host.insertAdjacentHTML('beforeend','<p class="empty">Choose a verse in the scripture library to start your box.</p>')
    return
  }
  boxIndex=Math.min(boxIndex,cards.length-1)
  const filed=cards.slice().sort((a,b)=>a.start-b.start)
  const select=mountBox(host,filed,{initial:filed.indexOf(cards[boxIndex])})
  searchBox(filed,select)
}

function mountBox(host,filed,{initial=0,shared=false,onCard}={}){
  if(!filed.length){
    host.innerHTML='<p class="empty">No cards in this selection.</p>'
    return
  }
  const dated=Number.isInteger(filed[0].start)
  const months=new Map()
  for(const [i,card] of filed.entries()) {
    const key=dated?new Date(card.start*86400000).toISOString().slice(0,7):''
    if(!months.has(key)) months.set(key,{first:i, size:0, key})
    months.get(key).size++
  }
  const monthLabel=new Intl.DateTimeFormat(undefined,{timeZone:'UTC',month:'short'})
  const groups=[...months.values()]
  const rowCount=Math.ceil(groups.length/3)
  const stack=groups.map(({first,size,key},group)=>{
    const row=Math.floor(group/3)
    const lane=group%3
    const base=row*46+lane*5
    const label=dated?monthLabel.format(new Date(filed[first].start*86400000)):''
    const divider=!dated?'':`<i class="divider-sheet" aria-hidden="true" style="top:${base+29}px"></i><button class="month-tab" data-first="${first}" data-month="${key}" aria-label="Browse ${label} ${key.slice(0,4)}" style="--lane:${lane};--depth:${base}px">${label}</button>`
    const edges=filed.slice(first,first+size).map((card,j)=>{
      const level=(group+j/size)/groups.length
      return `<span aria-hidden="true" data-stock="${paperStock(card)}" style="--inset:${(1-level)*8}%;--level:${level*96}%;z-index:${first+j+1}"></span>`
    }).join('')
    return {divider,edges}
  })
  host.insertAdjacentHTML('beforeend',`<div class="case${localStorage.getItem('mv.trayCompact')?' compact':''}" style="--heft:${Math.min(1,filed.length/300)}"><div class="file-index" style="--rows:${rowCount}"><div class="stack-depth" aria-hidden="true">${stack.map(group=>group.edges).join('')}</div><div class="month-tabs" role="group" aria-label="Browse by start month">${stack.map(group=>group.divider).join('')}</div></div><div class="date-index" ${dated?'':'hidden'}><div class="month-nav"><button id="prevMonth" aria-label="Previous month">‹</button><strong id="dateMonth"></strong><button id="nextMonth" aria-label="Next month">›</button><button id="trayToggle" class="tray-toggle" aria-pressed="${localStorage.getItem('mv.trayCompact')?'true':'false'}">${localStorage.getItem('mv.trayCompact')?'Show dividers':'Hide dividers'}</button></div><div class="date-rail" id="dateRail" role="group" aria-label="Browse by start date"></div></div><article class="flash box-face" id="boxFace"></article><div class="stack-below" aria-hidden="true"></div><div class="case-front" aria-hidden="true"><span>${countLabel(filed.length,'card')}</span></div></div>${dated?paperKey():''}`)
  let currentGroup=0
  function selectCard(i,initialPage=0){
    const card=filed[i]
    if(!shared)boxIndex=cards.indexOf(card)
    let next=Math.max(day+1,card.start)
    while(dated && !phase(card.start,next)) next++
    const due=dated && isDue(card,day)
    const status=shared?'Filed '+(dated?formatDay(card.start):''):due?(card.studies.includes(day)?'Studied today':'Due today'):(card.start>day?'Starts ':'Returns ')+formatDay(next)
    const lastScore=recallLabel(Object.values(card.ratings || {}).at(-1))
    const old=$('boxQuote')
    if(old) verseObserver.unobserve(old.closest("article"))
    $('boxFace').dataset.stock=paperStock(card)
    $('boxFace').innerHTML=`<div class="ref card-heading">${esc(card.ref)} <small>${esc(card.edition)}</small></div><p class="quote" id="boxQuote" dir="auto">${esc(card.text)}</p>${shared?'':`<div class="card-actions">${due?'<button id="openPractice">Practice this card ↑</button>':''}<button id="manageCard">Manage…</button></div>`}${dated?`<div class="foot"><span>${status}${shared?'':' · Start '+formatDay(card.start)}</span><span>${card.studies.length} study days${lastScore?' · Recall: '+lastScore:''}</span></div>${trackingStrip(card)}` : ''}`
    if(!shared) $('manageCard').onclick=()=>manageCard(card)
    if(!shared && due) $('openPractice').onclick=()=>{
      index=cards.filter(c=>isDue(c,day)).indexOf(card)
      showView('hand');revealed=false;study();$('practicePane').scrollIntoView({block:'nearest'})
    }
    if(dated){
    const monthKey=new Date(card.start*86400000).toISOString().slice(0,7)
    host.querySelectorAll('.month-tab').forEach(tab=>tab.setAttribute('aria-pressed',String(tab.dataset.month===monthKey)))
    const rail=$('dateRail')
    if(rail.dataset.month!==monthKey){
      const group=months.get(monthKey)
      let previousDate=null
      rail.innerHTML=filed.slice(group.first,group.first+group.size).map((entry,offset)=>{
        if(entry.start===previousDate) return ''
        previousDate=entry.start
        return `<button data-day="${entry.start}" data-index="${group.first+offset}" aria-label="${formatDay(entry.start)}">${new Date(entry.start*86400000).getUTCDate()}</button>`
      }).join('')
      rail.dataset.month=monthKey
      $('dateMonth').textContent=new Date(card.start*86400000).toLocaleDateString(undefined,{month:'long',year:'numeric',timeZone:'UTC'})
      rail.onclick=e=>{
        const tab=e.target.closest('[data-index]')
        if(tab) selectCard(Number(tab.dataset.index))
      }
    }
    rail.querySelectorAll('button').forEach(tab=>tab.setAttribute('aria-pressed',String(Number(tab.dataset.day)===card.start)))
    currentGroup=groups.findIndex(group=>group.key===monthKey)
    $('prevMonth').disabled=currentGroup<=0
    $('nextMonth').disabled=currentGroup>=groups.length-1
    centerDateTab()
    }
    onCard?.(card)
    watchVerse($('boxQuote'),i,filed.length,initialPage,delta=>selectCard(i+delta,delta<0?Infinity:0))
    $('boxFace').classList.remove('pulled');void $('boxFace').offsetWidth;$('boxFace').classList.add('pulled')
  }
  host.querySelectorAll('.month-tab').forEach(tab=>tab.onclick=()=>selectCard(Number(tab.dataset.first)))
  if(dated){
    $('prevMonth').onclick=()=>{if(currentGroup>0) selectCard(groups[currentGroup-1].first)}
    $('nextMonth').onclick=()=>{if(currentGroup<groups.length-1) selectCard(groups[currentGroup+1].first)}
    $('trayToggle').onclick=()=>{
      const compact=host.querySelector('.case').classList.toggle('compact')
      if(compact) localStorage.setItem('mv.trayCompact','1'); else localStorage.removeItem('mv.trayCompact')
      $('trayToggle').setAttribute('aria-pressed',String(compact))
      $('trayToggle').textContent=compact?'Show dividers':'Hide dividers'
    }
  }
  selectCard(initial)
  return selectCard
}

let managing=null
function manageCard(card){
  managing=card
  $('cardMenuRef').textContent=card.ref+' · '+card.edition+' · starts '+formatDay(card.start)+' · '+countLabel(card.studies.length,'study day')
  $('moveDate').value=new Date(card.start*86400000).toISOString().slice(0,10)
  $('removeCard').textContent='Remove from my box'
  $('removeCard').dataset.armed=''
  $('cardMenuMsg').textContent=''
  $('cardMenu').showModal()
}
$('closeCardMenu').onclick=()=>$('cardMenu').close()
$('moveForm').onsubmit=e=>{
  e.preventDefault()
  const target=$('moveDate').valueAsNumber/86400000
  if(!Number.isInteger(target)) return
  if(cards.some(c=>c.id!==managing.id && c.start===target)){
    $('cardMenuMsg').textContent='Another verse already starts on that day. Pick a free day.'
    return
  }
  // Reviews before the new start day no longer make sense, so they are dropped.
  const updated={...managing,start:target,studies:managing.studies.filter(date=>date>=target)}
  if(!commit(cards.map(c=>c.id===updated.id?updated:c))) return
  $('cardMenu').close()
  boxIndex=cards.findIndex(c=>c.id===updated.id);handDate=null
  render()
  $('message').textContent='Moved '+updated.ref+' to start on '+formatDay(target)+'.'
}
$('removeCard').onclick=()=>{
  if(!$('removeCard').dataset.armed){
    $('removeCard').dataset.armed='1'
    $('removeCard').textContent='Tap again to remove '+managing.ref
    return
  }
  if(!commit(cards.filter(c=>c.id!==managing.id))) return
  $('cardMenu').close()
  boxIndex=Math.max(0,boxIndex-1);index=0;handDate=null
  render()
  $('message').textContent='Removed '+managing.ref+' from your box.'
}
function navigate(next) {
  page=next; revealed=false; $('message').textContent=''; render()
}
function library() {
  if(!pack){
    $('content').innerHTML='<section class="library"><h2>Your scripture packs</h2><p>Import a scripturepack to choose verses for your box.</p><button id="import" class="primary">Import packs</button><div id="packStatus" role="status"></div></section>'
    $('import').onclick=()=>$('file').click()
    return
  }
  const chapters=[...new Set(book.verses.map(v=>v.chapter))]
  const rows=book.verses.filter(v=>v.chapter===chapter)
  const plan=chapterPlan(rows)
  $('content').innerHTML=`<section class="library"><div class="pack-bar"><label>Scripture pack<select id="packSelect" ${packBusy?'disabled':''}>${options([...catalog].sort((a,b)=>a[1].localeCompare(b[1])),pack.meta.id)}</select></label><button id="import" ${packBusy?'disabled':''}>Import packs</button></div><div id="packStatus" role="status"></div><div class="row"><details id="passage"><summary>${esc(book.name)} ${esc(chapter)} ▾</summary><div class="filters"><select aria-label="Book" id="book">${options(pack.books.map(b=>[b.code,b.name]),book.code)}</select><select aria-label="Chapter" id="chapter">${options(chapters.map(c=>[c,'Chapter '+c]),chapter)}</select></div></details><button class="primary" id="addChapter" ${plan.length?'':'disabled'}>${plan.length?'Add chapter':'✓ Chapter filed'}</button></div><p class="muted">${plan.length?'One new verse per day, starting '+formatDay(plan[0].start)+'.':''}</p>${rows.map((v,i)=>`<div class="verse"><p><sup>${esc(v.number)}</sup>${esc(v.text)}</p><button aria-label="${cards.some(c=>c.id===v.id)?'Filed':'Add'} ${esc(v.ref)}" data-add="${i}" ${cards.some(c=>c.id===v.id)?'disabled':''}>${cards.some(c=>c.id===v.id)?'✓':'+ Add'}</button></div>`).join('')}</section>`
  $('addChapter').onclick=()=>{
    if (!plan.length || !commit([...cards,...plan])) return
    boxIndex=cards.length-plan.length
    activeView='box';navigate('study');window.scrollTo(0,0)
    $('message').textContent='Scheduled '+plan.length+' new '+(plan.length===1?'verse':'verses')+' from '+book.name+' '+chapter+', one per day starting '+formatDay(plan[0].start)+'.'
  }
  $('import').onclick=()=>$('file').click()
  $('packSelect').onchange=e=>changePacks([],e.target.value)
  $('book').onchange=e=>{book=pack.books.find(b=>b.code===e.target.value);chapter=book.verses[0].chapter;library();$('passage').open=true;$('book').focus()}
  $('chapter').onchange=e=>{chapter=e.target.value;library();$('passage').querySelector('summary').focus()}
  document.querySelectorAll('[data-add]').forEach(btn=>btn.onclick=()=>add(rows[btn.dataset.add]))
}
const passages=new WeakMap()
function fitVerse(element) {
  const state=passages.get(element)
  if(!state || !element.clientHeight || !element.isConnected) return
  const fits=()=>element.scrollHeight<=element.clientHeight && element.scrollWidth<=element.clientWidth
  const minimum=Math.round(parseFloat(getComputedStyle(document.documentElement).fontSize)*1.125)
  let low=minimum,high=Math.max(42,minimum)
  element.textContent=state.text
  while(low<high){
    const size=Math.ceil((low+high)/2)
    element.style.fontSize=size+'px'
    if(fits()) low=size
    else high=size-1
  }
  element.style.fontSize=low+'px'
  if(fits()){state.pages=[state.text];displayPage(element,0);return}
  const words=state.text.split(/\s+/)
  const pages=[]
  for(let start=0;start<words.length;){
    let left=start+1,right=words.length
    while(left<right){
      const end=Math.ceil((left+right)/2)
      element.textContent=words.slice(start,end).join(' ')
      if(fits()) left=end
      else right=end-1
    }
    let end=left
    if(end<words.length){
      const earliest=start+Math.ceil((end-start)*0.72)
      for(let at=end;at>=earliest;at--){
        if(/[.,;:!?]$/u.test(words[at-1])){end=at;break}
      }
    }
    pages.push(words.slice(start,end).join(' '))
    start=end
  }
  state.pages=pages
  displayPage(element,state.page)
}
function displayPage(element,at){
  const state=passages.get(element)
  state.page=Math.max(0,Math.min(at,state.pages.length-1))
  element.textContent=state.pages[state.page]
  const part=state.pages.length>1?`Page ${state.page+1}/${state.pages.length} · `:''
  state.counter.textContent=part+`Card ${state.index+1}/${state.total}`
  state.back.disabled=!state.wrap && state.page===0 && state.index===0
  state.forward.disabled=!state.wrap && state.page===state.pages.length-1 && state.index===state.total-1
}
const verseObserver=new ResizeObserver(entries=>entries.forEach(entry=>{
  const quote=entry.target.querySelector(".quote")
  if(quote) fitVerse(quote)
}))
function watchVerse(element,index,total,initialPage,changeCard,wrap=false) {
  const face=element.closest('article')
  const counter=document.createElement('output')
  counter.className='card-count'
  counter.setAttribute('aria-live','polite')
  face.append(counter)
  function tapZone(delta,label){
    const button=document.createElement('button')
    button.className='tap-zone '+(delta<0?'left':'right')
    button.setAttribute('aria-label',label)
    button.onclick=()=>{
      const state=passages.get(element)
      const next=state.page+delta
      if(next>=0 && next<state.pages.length) displayPage(element,next)
      else if((wrap && total>1) || (index+delta>=0 && index+delta<total)){
        const keyboardFocus=button.matches(':focus-visible')
        changeCard(delta)
        if(keyboardFocus){
          const pane=page==='friends' && element.id!=='boxQuote'?$('sharedHand'):face.id==='datedFace'?$('datedFace'):element.id==='boxQuote'?$('boxFace'):face.closest('#quizPane') || (activeView==='quiz'?$('quizPane'):$('practicePane'))
          const target=pane.querySelector(delta<0?'.tap-zone.left':'.tap-zone.right')
          ;(target.disabled?pane.querySelector('.tap-zone:not(:disabled)'):target)?.focus({preventScroll:true})
        }
      }
    }
    face.append(button)
    return button
  }
  let swipe=null
  face.addEventListener('pointerdown',e=>{swipe={x:e.clientX,y:e.clientY}})
  face.addEventListener('pointerup',e=>{
    if(!swipe) return
    const dx=e.clientX-swipe.x,dy=e.clientY-swipe.y
    swipe=null
    if(Math.abs(dx)>48 && Math.abs(dx)>Math.abs(dy)*1.5){
      const zone=face.querySelector(dx<0?'.tap-zone.right':'.tap-zone.left')
      if(zone && !zone.disabled) zone.click()
    }
  })
  face.addEventListener('pointercancel',()=>{swipe=null})
  const back=tapZone(-1,'Go back one page or card')
  const forward=tapZone(1,'Go forward one page or card')
  passages.set(element,{text:element.textContent,page:initialPage,pages:[],index,total,counter,back,forward,wrap:wrap&&total>1})
  fitVerse(element)
  verseObserver.observe(face)
}
document.fonts.addEventListener('loadingdone',()=>document.querySelectorAll('.quote').forEach(fitVerse))
function recallLabel(value) {
  if(value==='Got it' || value===3 || value===4) return 'Got it'
  if(value==='Needs work' || value===1 || value===2) return 'Needs work'
  return ''
}
let exposureId, visibleMs=0, lastTick=performance.now()
function resetClock(){lastTick=performance.now()}
document.addEventListener('visibilitychange',resetClock)
window.addEventListener('blur',resetClock)
window.addEventListener('focus',resetClock)
setInterval(()=>{
  const now=performance.now()
  const elapsed=Math.min(now-lastTick,500)
  lastTick=now
  const face=document.querySelector('#practicePane .study-desk article')
  if(!face || $('sharing').open || $('familyDialog').open || activeView!=='hand' || document.hidden || !document.hasFocus() || current?.start==null || current.studies.includes(day)) return
  if(day!==calendarDay()) return refreshDay()
  const rect=face.getBoundingClientRect()
  const visibleHeight=Math.min(rect.bottom,innerHeight)-Math.max(rect.top,0)
  if(visibleHeight<Math.min(innerHeight,rect.height)/2) return
  visibleMs+=elapsed
  if(visibleMs<10000) return
  visibleMs=0
  recordReview()
},250)
function studyDesk(current,mode,revealed,preview,owner=''){
  let word=0
  const verse=mode===3&&!revealed?'Recite the verse from memory.':current.text.replace(/[\p{L}\p{M}\p{N}]+/gu,w=>{
    if(revealed) return w
    if(mode===1 && ++word%blankStep===0) return '＿＿'
    return mode===2?w[0]:w
  })
  return `<div class="study-desk"><div class="controls" role="group" aria-label="Memory tools">${modes.map((m,i)=>`<button data-mode="${i}" class="${i===mode?'active':''}" aria-pressed="${i===mode}" aria-label="${m}"><span>${m}</span></button>`).join('')}</div><article class="flash" data-stock="${paperStock(current)}"><h1 class="ref card-heading${owner?' signed-heading':''}"><span>${esc(current.ref)} <small>${esc(current.edition)}</small></span>${owner?`<span class="owner-name" dir="auto">${esc(owner)}</span>`:''}</h1><p class="quote" dir="auto">${esc(verse)}</p>${mode?`<div class="reading-tools"><button class="reveal" id="reveal">${revealed?'Hide again':'Reveal verse'}</button>${mode===1?`<button class="reveal" data-blank-step>Blanks: ${stepLabel(blankStep)}</button>`:''}</div>`:''}${!preview&&!owner&&current.studies?.includes(day)?'<span class="counted">✓ Counted today</span>':''}<div class="foot"><span>${preview?(owner?'Shared verse':'Ready to begin'): 'Added '+new Date(current.start*86400000).toLocaleDateString(undefined,{timeZone:'UTC',month:'short',day:'numeric',year:'numeric'})}</span><span>Studied ${current.studies?.length||0} ${current.studies?.length===1?'time':'times'}</span></div>${preview?'':trackingStrip(current)}</article></div>`
}

function sharedHand(host,deck,owner,viewDay,turns=false){
  let at=0, mode=0, revealed=false
  if(!deck.length){host.innerHTML='<p class="empty">No cards in this hand.</p>';return}
  function draw(initialPage=0){
    const previous=host.querySelector('article')
    if(previous) verseObserver.unobserve(previous)
    const source=deck[at]
    const card=source.studies?{...source,studies:source.studies.filter(date=>date<=viewDay)}:source
    host.innerHTML=(turns?`<p class="turn-note"><b>${at%2===0?'You read first':esc(owner)+' reads first'}.</b> Then swap for the next verse. ${at+1} of ${deck.length}.</p>`:'')+studyDesk(card,mode,revealed,!card.studies,owner)
    if(!card.studies)host.querySelector('.foot').remove()
    host.querySelectorAll('[data-mode]').forEach(btn=>btn.onclick=()=>{mode=Number(btn.dataset.mode);revealed=false;draw()})
    const reveal=host.querySelector('#reveal')
    if(reveal) reveal.onclick=()=>{revealed=!revealed;draw()}
    host.querySelector('[data-blank-step]')?.addEventListener('click',()=>{blankStep=blankStep===1?3:blankStep-1;draw()})
    watchVerse(host.querySelector('.quote'),at,deck.length,initialPage,delta=>{at+=delta;revealed=false;draw(delta<0?Infinity:0)})
  }
  draw()
}
function handProgress(due){
  const reviewed=due.filter(card=>card.studies.includes(day)).length
  return reviewed===due.length?'Today’s hand complete · '+reviewed+' reviewed':reviewed+' of '+due.length+' reviewed today'
}
function nextHandDay(){
  for(let d=day+1;d<=day+400;d++) if(cards.some(c=>isDue(c,d))) return d
  return null
}
function handIsComplete(){
  const due=cards.filter(c=>isDue(c,day))
  return due.length>0 && due.every(c=>c.studies.includes(day))
}
function doneBanner(){
  const next=nextHandDay()
  return `<div class="done-banner" role="status"><strong>Today’s hand is complete.</strong><span>${next?'Next hand: '+formatDay(next)+'. ':'Add more verses in the Library whenever you like. '}Keep going: swipe past the last card to go around again.</span></div>`
}
// Counts today's review for the open card, from the 10-second timer or the Done button.
function recordReview(){
  if(!current || current.start==null || current.studies.includes(day)) return false
  const updated={...current,studies:[...current.studies,day]}
  if(!commit(cards.map(c=>c.id===updated.id?updated:c))) return false
  current=updated
  const face=document.querySelector('#practicePane .study-desk article')
  if(face){
    face.dataset.stock=paperStock(current)
    face.querySelector('.foot span:last-child').textContent='Studied '+current.studies.length+(current.studies.length===1?' time':' times')
    face.querySelector('.tracking').outerHTML=trackingStrip(current)
    if(!face.querySelector('.counted')) face.querySelector('.foot').insertAdjacentHTML('beforebegin','<span class="counted">✓ Counted today</span>')
    $('autoStatus').textContent=handProgress(cards.filter(card=>isDue(card,day)))+(round>1?' · Round '+round:'')
    $('autoStatus').nextElementSibling.textContent='Swipe or tap the card edges to turn. This card was reviewed today.'
    if($('doneCard')) $('doneCard').textContent='Next card →'
    if(handIsComplete() && !document.querySelector('.done-banner')) $('autoStatus').insertAdjacentHTML('beforebegin',doneBanner())
  }
  cardBox()
  return true
}
function study(initialPage=0) {
  const previous=document.querySelector('.study-desk .quote')
  if(previous) verseObserver.unobserve(previous.closest("article"))
  const due=cards.filter(c=>isDue(c,day))
  index=Math.min(index,Math.max(0,due.length-1))
  if(!due.length){
    current=null
    const next=nextHandDay()
    $('practicePane').innerHTML=cards.length
      ?`<section class="welcome"><h2>All caught up</h2><p>No cards are due today.${next?' Your next hand is on '+formatDay(next)+'.':''}</p><button class="primary" id="chooseLib">Add verses in the Library</button><button id="openBoxHome">Browse my box</button></section>`
      :`<section class="welcome"><h2>Learn one verse a day</h2><ol class="steps"><li><b>1</b><span>Pick a verse, or a whole chapter, in the Library. One new verse is filed each day.</span></li><li><b>2</b><span>Practice it daily for a week, weekly for a month, then monthly for as long as you like.</span></li><li><b>3</b><span>Your hand holds only the cards due today. Reading one for 10 seconds counts it.</span></li></ol>${suggested?`<button class="primary" id="startSuggested">Start with ${esc(suggested.ref)}</button>`:''}<button id="chooseLib">Choose from the Library</button></section>`
    if($('chooseLib')) $('chooseLib').onclick=()=>{navigate('library');window.scrollTo(0,0)}
    if($('openBoxHome')) $('openBoxHome').onclick=()=>{showView('box')}
    if($('startSuggested')) $('startSuggested').onclick=()=>add(suggested)
    return
  }
  current=due[index]
  if(exposureId!==current.id){
    exposureId=current.id
    visibleMs=0
    resetClock()
  }
  const studied=current.studies.includes(day)
  const last=index===due.length-1
  const lap=due.length>1&&last&&handIsComplete()
  $('practicePane').innerHTML=`${studyDesk(current,mode,revealed,false)}${mode===3&&revealed?rateRow(current):''}<div class="hand-actions"><button class="primary" id="doneCard">${studied?(lap?'Go around again ↻':'Next card →'):'Done · count it'}</button></div>${handIsComplete()?doneBanner():''}<p id="autoStatus" class="hand-counts" role="status">${handProgress(due)}${round>1?' · Round '+round:''}</p><p class="hand-counts">Swipe or tap the card edges to turn. ${studied?'This card was reviewed today.':'Reading for 10 seconds records a review.'}</p>`
  document.querySelectorAll('[data-mode]').forEach(btn=>btn.onclick=()=>{mode=Number(btn.dataset.mode);revealed=false;study()})
  if($('reveal')) $('reveal').onclick=()=>{revealed=!revealed;study()}
  document.querySelector('[data-blank-step]')?.addEventListener('click',()=>{blankStep=blankStep===1?3:blankStep-1;study()})
  wireRate($('practicePane'),current)
  $('doneCard').onclick=()=>{
    recordReview()
    if(due.length>1){
      if(index===due.length-1) round++
      index=(index+1)%due.length;revealed=false;study();window.scrollTo(0,0)
    }else study()
  }
  watchVerse(document.querySelector('.study-desk .quote'),index,Math.max(1,due.length),initialPage,delta=>{
    if(delta>0 && index===due.length-1) round++
    index=(index+delta+due.length)%due.length;revealed=false;study(delta<0?Infinity:0)
  },true)
}
function rateRow(card){
  const last=recallLabel(Object.values(card.ratings||{}).at(-1))
  return `<div class="rate-row" role="group" aria-label="How did recall go?"><span>How did it go?</span><button data-rate="Got it" aria-pressed="${last==='Got it'&&card.ratings?.[day]!==undefined}">Got it</button><button data-rate="Needs work" aria-pressed="${last==='Needs work'&&card.ratings?.[day]!==undefined}">Needs work</button></div><p class="rate-note" role="status"></p>`
}
// "Needs work" brings the card back into tomorrow's hand; the regular schedule is untouched.
function rateCard(card,value){
  const updated={...card,ratings:{...card.ratings,[day]:value}}
  if(value==='Needs work') updated.retry=day+1
  else if(card.retry===day+1) delete updated.retry
  if(!commit(cards.map(c=>c.id===updated.id?updated:c))) return card
  if(current?.id===updated.id) current=updated
  return updated
}
function wireRate(host,card,onRated){
  host.querySelectorAll('[data-rate]').forEach(btn=>btn.onclick=()=>{
    const updated=rateCard(card,btn.dataset.rate)
    host.querySelectorAll('[data-rate]').forEach(b=>b.setAttribute('aria-pressed',String(b===btn)))
    const note=host.querySelector('.rate-note')
    if(note) note.textContent=btn.dataset.rate==='Needs work'?'Marked. This card will return in tomorrow’s hand.':'Nice. It stays on its regular schedule.'
    onRated?.(updated)
  })
}
function startQuiz(){
  const deck=cards.filter(card=>card.studies?.length)
  const pane=$('quizPane')
  if(!deck.length){
    pane.innerHTML='<section class="welcome"><h2>Quiz yourself</h2><p>Practice a verse in Hand first. Verses you have reviewed appear here, with the ones that need work first.</p><button class="primary">Open hand</button></section>'
    pane.querySelector('button').onclick=()=>{showView('hand')}
    return
  }
  for(let i=deck.length-1;i>0;i--){
    const j=Math.floor(Math.random()*(i+1))
    const swap=deck[i];deck[i]=deck[j];deck[j]=swap
  }
  const needs=card=>recallLabel(Object.values(card.ratings||{}).at(-1))==='Needs work'?1:0
  deck.sort((x,y)=>needs(y)-needs(x))
  let at=0
  function draw(stage='prompt',initialPage=0){
    const old=pane.querySelector('article')
    if(old) verseObserver.unobserve(old)
    const card=deck[at]
    const hint=card.text.trim().split(/\s+/)[0]
    const text=stage==='revealed'?card.text:stage==='hint'?hint+' …':'Recite this verse from memory.'
    pane.innerHTML=`<article class="flash" data-stock="${paperStock(card)}"><h1 class="ref card-heading">${esc(card.ref)} <small>${esc(card.edition)}</small></h1><p class="quote" dir="auto">${esc(text)}</p><div class="quiz-tools">${stage==='prompt'?'<button id="quizHint">First word</button>':''}${stage!=='revealed'?'<button class="primary" id="quizReveal">Reveal verse</button>':''}${at===deck.length-1?'<button id="quizRestart">Shuffle again</button>':''}</div></article>${stage==='revealed'?rateRow(card):''}`
    if($('quizHint')) $('quizHint').onclick=()=>draw('hint')
    if($('quizReveal')) $('quizReveal').onclick=()=>draw('revealed')
    if($('quizRestart')) $('quizRestart').onclick=startQuiz
    wireRate(pane,card,updated=>{deck[at]=updated})
    watchVerse(pane.querySelector('.quote'),at,deck.length,initialPage,delta=>{
      at+=delta;draw()
    })
  }
  draw()
}
function render(){
  verseObserver.disconnect()
  $('date').textContent=new Date().toLocaleDateString(undefined,{weekday:'long',month:'long',day:'numeric'})
  $('date').hidden=true
  $('title').hidden=true
  $('title').textContent={study:'Daily practice',library:'Scripture library',box:'Card box'}[page]
  syncTabs()
  if(!ready) return
  if(page==='library') return library()
  if(page==='friends') return sharingUI.friends($('content'))
  $('content').innerHTML='<div class="workspace"><section id="practicePane"></section><aside id="cardBox"></aside><section id="quizPane" hidden></section></div>'
  study()
  cardBox()
  showView(activeView,false)
}
function syncTabs(){
  const key=page==='study'?activeView:page
  document.querySelectorAll('#tabbar [data-tab]').forEach(tab=>{
    if(tab.dataset.tab===key) tab.setAttribute('aria-current','page'); else tab.removeAttribute('aria-current')
  })
}
$('tabbar').onclick=e=>{
  const tab=e.target.closest('[data-tab]')
  if(!tab) return
  const key=tab.dataset.tab
  if(key==='hand'||key==='box'||key==='quiz'){
    if(page==='study'){showView(key);syncTabs()}
    else{activeView=key;navigate('study')}
  }else navigate(key)
  window.scrollTo(0,0)
}
async function changePacks(files,id){
  if(packBusy) return
  packBusy=true
  for(const control of [$('packSelect'),$('import')]) if(control) control.disabled=true
  const errors=[]
  let loaded=0
  function announce(text){($('packStatus') || $('message')).textContent=text}
  try{
    if(files.length){
      for(const file of files){
        announce('Importing '+file.name+'…')
        try{
          const data=await readPack(file)
          await rememberPack(data.meta,file)
          activate(data)
          loaded++
        }catch(err){errors.push(file.name+' — '+err.message)}
      }
    }else{
      announce('Opening pack…')
      const data=await loadEdition(id)
      await rememberPack(data.meta)
      activate(data)
    }
  }catch(err){errors.push(err.message)}
  finally{
    packBusy=false
    if(loaded && $('retry')) page='library'
    render()
    announce([loaded?'Imported '+countLabel(loaded,'pack')+'.':'',...errors].filter(Boolean).join(' '))
  }
}
$('file').onchange=async e=>{
  const files=Array.from(e.target.files)
  e.target.value=''
  if(files.length) await changePacks(files)
}
function initials(name){
  return name.split(/\s+/u).slice(0,2).map(word=>Array.from(word)[0]).join('').toLocaleUpperCase()
}
function showIdentity(){
  $('familyButton').textContent=initials(person.name)
  $('familyButton').setAttribute('aria-label','Family profiles, current profile '+person.name)
  $('familyButton').title=person.name
}
function saveFamily(next){
  try{localStorage.setItem(familyKey,JSON.stringify(next));return true}
  catch{$('familyError').textContent='Could not save the profile on this device.';return false}
}
function listPeople(){
  $('people').innerHTML=readFamily().people.map(member=>{
    const box=JSON.parse(localStorage.getItem(cardsFor(member.id)) || '[]')
    
    return `<button data-person="${esc(member.id)}" aria-pressed="${member.id===person.id}"><span class="monogram">${esc(initials(member.name))}</span><span><strong>${esc(member.name)}</strong><small>${member.id===person.id?countLabel(box.length,'verse'):'Switch profile'}</small></span></button>`
  }).join('')
}
showIdentity()
$('familyButton').onclick=()=>{
  listPeople();$('familyError').textContent='';$('newPerson').value=''
  $('renamePerson').value=person.name
  $('familyDialog').showModal()
}
$('closeFamily').onclick=()=>$('familyDialog').close()
$('textSize').value=String(settings.size||16)
$('appearance').value=settings.theme||'auto'
for(const [id,key] of [['textSize','size'],['appearance','theme']]){
  $(id).onchange=e=>{
    settings[key]=key==='size'?Number(e.target.value):e.target.value
    try{localStorage.setItem('mv.settings',JSON.stringify(settings))}catch{}
    applySettings()
    if(key==='size') render()
  }
}
$('people').onclick=e=>{
  const button=e.target.closest('[data-person]')
  if(!button)return
  if(button.dataset.person===person.id){$('familyDialog').close();return}
  const next=readFamily()
  next.active=button.dataset.person
  if(saveFamily(next)) location.reload()
}
function profileName(field){
  const name=field.value.trim()
  field.setCustomValidity(name?'':'Enter a name.');field.reportValidity()
  return name
}
for(const id of ['newPerson','renamePerson']) $(id).oninput=e=>e.target.setCustomValidity('')
$('addPerson').onsubmit=e=>{
  e.preventDefault()
  const name=profileName($('newPerson'))
  if(!name)return
  const next=readFamily()
  const id=crypto.randomUUID()
  next.people.push({id,name});next.active=id
  if(saveFamily(next))location.reload()
}
$('renameForm').onsubmit=e=>{
  e.preventDefault()
  const name=profileName($('renamePerson'))
  if(!name)return
  const next=readFamily()
  next.people.find(item=>item.id===person.id).name=name
  if(saveFamily(next)){person.name=name;showIdentity();listPeople();$('renamePanel').open=false}
}
function refreshDay(){if(calendarDay()!==day){day=calendarDay();index=0;round=1;revealed=false;render()}}
window.addEventListener('focus',refreshDay)
setInterval(refreshDay,10000)
render()
$('message').textContent='Opening scripture library…'
try {
  const edition=await openLibrary()
  // The historical example is a box of snapshots, independent of Library access.
  if(yearFamily) await seedFamilyYear()
  else if(person.id==='owner'){
    if(edition) activate(edition)
    else if(!localStorage.getItem(cardKey+'.sixMonthsInitialized') || !cards.some(c=>c.ref==='Esther 8:9')){
      activate(await loadEdition(builtinPack))
    }
    if(await fillSampleHistory()===false || await includeLongVerse()===false) throw Error('Could not save the example box.')
  }
  if(edition) activate(edition)
  else if(!pack){activate(await loadEdition(builtinPack));catalog.set(pack.meta.id,pack.meta.title||pack.meta.id)}
  ready=true;navigate(page)
  $('familyButton').disabled=false
} catch(err){ready=true;pack=null;suggested=null;navigate('study');$('familyButton').disabled=false;$('message').textContent='Library could not be opened. '+err.message}

sharingUI=setupSharing({mountBox,sharedHand,personalExamples:!yearFamily?samplePeople.slice(1).map((member,i)=>({name:member.name,loadCards:()=>yearDeck(i+1)})):[],person,readFamily,cardsFor,samplePeers:yearFamily && samplePeople.some(p=>p.id===person.id)?samplePeople.map(p=>p.id):[],getCards:()=>cards,esc,formatDay,receive(card){
  // Shared history belongs to the sender. A copy starts on the recipient's schedule.
  const {start:sourceStart,studies:sourceStudies,...verse}=card
  const plan=chapterPlan([verse])
  if(!plan.length)return null
  if(!commit([...cards,...plan]))throw Error('Could not save this card.')
  if(page!=='friends') render()
  return plan[0].start
}})
sharingUI.sync()
if(location.hash==='#friends')navigate('friends')
