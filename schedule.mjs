export function calendarDay(date = new Date()) {
  return Math.floor(Date.UTC(date.getFullYear(), date.getMonth(), date.getDate()) / 86400000)
}
export function phase(start, today) {
  const age = today - start
  if (age < 0) return null
  if (age < 7) return 'Daily'
  if (age <= 28) return age % 7 === 0 ? 'Weekly' : null
  if (age <= 35) return null
  const date = new Date(today * 86400000)
  const anchor = new Date(start * 86400000).getUTCDate()
  const last = new Date(Date.UTC(date.getUTCFullYear(), date.getUTCMonth() + 1, 0)).getUTCDate()
  return date.getUTCDate() === Math.min(anchor, last) ? 'Monthly' : null
}
