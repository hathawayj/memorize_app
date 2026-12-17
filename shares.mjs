import {calendarDay} from './schedule.mjs'
export const levels={week:'Share my week',box:'Share my box',progress:'Share my box and progress'}
const fields=['id','ref','chapter','number','edition','text','bookName']
export function weekStart(day=calendarDay()){
  return day-(new Date(day*86400000).getUTCDay()+6)%7
}
export function snapshot(name,cards,level,day=calendarDay()){
  const week=weekStart(day)
  const selected=level==='week'?cards.filter(c=>c.studies.some(d=>d>=week && d<=day)):cards
  return {format:'everleaf-share',version:1,level,name,day,cards:selected.map(card=>{
    const copy=Object.fromEntries(fields.filter(f=>card[f]!=null).map(f=>[f,card[f]]))
    if(level==='progress'){copy.start=card.start;copy.studies=[...card.studies]}
    return copy
  })}
}
export function readShare(data){
  if(data?.format!=='everleaf-share'||data.version!==1||!Object.hasOwn(levels,data.level)||
    typeof data.name!=='string'||!Number.isSafeInteger(data.day)||Math.abs(data.day)>1000000||!Array.isArray(data.cards)) throw Error('Choose a MemoryVerse card share.')
  const seen=new Set()
  const cards=data.cards.map(c=>{
    if(!c || !['id','ref','text','edition','chapter'].every(k=>typeof c[k]==='string' && c[k].length)||
       !['string','number'].includes(typeof c.number)||seen.has(c.id))throw Error('Invalid shared card.')
    seen.add(c.id)
    const card=Object.fromEntries(fields.filter(k=>typeof c[k]==='string'||typeof c[k]==='number').map(k=>[k,c[k]]))
    if(data.level==='progress'){
      if(!Number.isSafeInteger(c.start)||Math.abs(c.start)>1000000||!Array.isArray(c.studies)||!c.studies.every(d=>Number.isSafeInteger(d)&&d>=c.start&&d<=data.day))throw Error('Invalid review history.')
      card.start=c.start;card.studies=[...new Set(c.studies)]
    }
    return card
  })
  return {format:data.format,version:1,name:data.name,level:data.level,day:data.day,cards}
}
