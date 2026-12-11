// Opening-hours helpers, evaluated in Toronto time.
export type Hours = { is_24_7?: boolean; open_days?: number[] | null; open_time?: string | null; close_time?: string | null }
const DAYS = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat']

function torontoNow() {
  const parts = new Intl.DateTimeFormat('en-CA', { timeZone: 'America/Toronto', weekday: 'short', hour: '2-digit', minute: '2-digit', hour12: false }).formatToParts(new Date())
  const get = (t: string) => parts.find(p => p.type === t)?.value ?? ''
  return { day: DAYS.indexOf(get('weekday')), minutes: (Number(get('hour')) % 24) * 60 + Number(get('minute')) }
}
const toMin = (t: string) => { const [h, m] = t.split(':').map(Number); return h * 60 + m }
const fmt = (t: string) => { const [h, m] = t.split(':').map(Number); const ap = h >= 12 ? 'PM' : 'AM'; const hh = h % 12 || 12; return m ? `${hh}:${String(m).padStart(2, '0')} ${ap}` : `${hh} ${ap}` }

export function isOpenNow(h: Hours) {
  if (h.is_24_7) return true
  if (!h.open_days?.length || !h.open_time || !h.close_time) return false
  const { day, minutes } = torontoNow()
  return h.open_days.includes(day) && minutes >= toMin(h.open_time) && minutes < toMin(h.close_time)
}

export function hoursLabel(h: Hours): { open: boolean; text: string } | null {
  if (h.is_24_7) return { open: true, text: 'Open 24/7' }
  if (!h.open_days?.length || !h.open_time || !h.close_time) return null
  if (isOpenNow(h)) return { open: true, text: `Open now · closes ${fmt(h.close_time)}` }
  const { day, minutes } = torontoNow()
  for (let i = 0; i < 8; i++) {
    const d = (day + i) % 7
    if (h.open_days.includes(d) && (i > 0 || minutes < toMin(h.open_time))) {
      return { open: false, text: `Closed · opens ${i === 0 ? 'today' : i === 1 ? 'tomorrow' : DAYS[d]} ${fmt(h.open_time)}` }
    }
  }
  return { open: false, text: 'Closed' }
}
