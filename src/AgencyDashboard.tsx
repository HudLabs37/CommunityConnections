import { useEffect, useState } from 'react'
import { supabase } from './supabase'

type Listing = { id: number; name: string; phone: string | null; website: string | null; description: string; is_24_7: boolean
  open_days: number[] | null; open_time: string | null; close_time: string | null; approved: boolean
  calls: number; website_visits: number; worked: number; searches_shown: number }
const DAYS = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat']

export default function AgencyDashboard() {
  const [rows, setRows] = useState<Listing[] | null>(null)
  const [msg, setMsg] = useState('')
  const load = () => supabase.rpc('my_agency_listings').then(({ data, error }) => { if (error) setMsg(error.message); setRows((data ?? []) as Listing[]) })
  useEffect(() => { load() }, [])

  async function save(l: Listing) {
    const { error } = await supabase.rpc('agency_update_listing', {
      p_id: l.id, p_phone: l.phone, p_website: l.website, p_description: l.description, p_is_24_7: l.is_24_7,
      p_open_days: l.open_days, p_open_time: l.open_time, p_close_time: l.close_time })
    setMsg(error ? error.message : `✅ Saved ${l.name}`)
  }
  const edit = (id: number, patch: Partial<Listing>) => setRows(rs => rs!.map(r => r.id === id ? { ...r, ...patch } : r))

  if (!rows) return <section className="agency"><p>Loading…</p></section>
  return (
    <section className="agency">
      <h3>🏛 Agency dashboard</h3>
      {rows.length === 0 && <p className="small">You haven't claimed a listing yet. Find your service in search and tap <strong>“🏛 Claim this listing”</strong>. An admin approves claims.</p>}
      {rows.map(l => (
        <div key={l.id} className="agency-row">
          <h4>{l.name} {l.approved ? <span className="source agency">🏛 Agency verified</span> : <span className="source">⏳ Claim pending approval</span>}</h4>
          {l.approved && (
            <>
              <div className="stats-grid">
                <div><strong>{l.searches_shown}</strong><span>times shown as best match</span></div>
                <div><strong>{l.calls}</strong><span>calls</span></div>
                <div><strong>{l.website_visits}</strong><span>website visits</span></div>
                <div><strong>{l.worked}</strong><span>“this worked”</span></div>
              </div>
              <label>Phone <input value={l.phone ?? ''} onChange={e => edit(l.id, { phone: e.target.value })} /></label>
              <label>Website <input value={l.website ?? ''} onChange={e => edit(l.id, { website: e.target.value })} /></label>
              <label>Description <textarea rows={2} value={l.description} onChange={e => edit(l.id, { description: e.target.value })} /></label>
              <label className="switch"><input type="checkbox" checked={l.is_24_7} onChange={e => edit(l.id, { is_24_7: e.target.checked })} /> Open 24/7</label>
              {!l.is_24_7 && (
                <>
                  <div className="chips">{DAYS.map((d, i) => {
                    const on = l.open_days?.includes(i)
                    return <button key={d} className={`chip ${on ? 'active' : ''}`} onClick={() => edit(l.id, { open_days: on ? (l.open_days ?? []).filter(x => x !== i) : [...(l.open_days ?? []), i].sort() })}>{d}</button>
                  })}</div>
                  <label>Opens <input type="time" value={l.open_time?.slice(0, 5) ?? ''} onChange={e => edit(l.id, { open_time: e.target.value })} /></label>
                  <label>Closes <input type="time" value={l.close_time?.slice(0, 5) ?? ''} onChange={e => edit(l.id, { close_time: e.target.value })} /></label>
                </>
              )}
              <button className="btn" onClick={() => save(l)}>Save changes</button>
            </>
          )}
        </div>
      ))}
      {msg && <p className="small">{msg}</p>}
    </section>
  )
}
