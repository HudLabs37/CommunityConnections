// Builds a calendar reminder (.ics) for "remind me to call".
export function downloadReminder(name: string, phone: string | null, steps: string[]) {
  const start = new Date(); start.setDate(start.getDate() + 1); start.setHours(10, 0, 0, 0)
  const end = new Date(start.getTime() + 15 * 60000)
  const stamp = (d: Date) => d.toISOString().replace(/[-:]/g, '').replace(/\.\d{3}/, '')
  const esc = (s: string) => s.replace(/[\\,;]/g, m => '\\' + m).replace(/\n/g, '\\n')
  const desc = esc(`${phone ? 'Call ' + phone + '\n' : ''}${steps.map((s, i) => `${i + 1}. ${s}`).join('\n')}\n(via Community Connections)`)
  const ics = ['BEGIN:VCALENDAR', 'VERSION:2.0', 'PRODID:-//Community Connections//EN', 'BEGIN:VEVENT',
    `UID:${Date.now()}@communityconnections`, `DTSTAMP:${stamp(new Date())}`, `DTSTART:${stamp(start)}`, `DTEND:${stamp(end)}`,
    `SUMMARY:${esc('Reach out: ' + name)}`, `DESCRIPTION:${desc}`,
    'BEGIN:VALARM', 'TRIGGER:-PT10M', 'ACTION:DISPLAY', `DESCRIPTION:${esc('Reach out: ' + name)}`, 'END:VALARM',
    'END:VEVENT', 'END:VCALENDAR'].join('\r\n')
  const url = URL.createObjectURL(new Blob([ics], { type: 'text/calendar' }))
  const a = document.createElement('a'); a.href = url; a.download = `${name.replace(/[^\w]+/g, '-')}-reminder.ics`; a.click()
  setTimeout(() => URL.revokeObjectURL(url), 1000)
}
