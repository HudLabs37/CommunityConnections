import { useEffect, useState } from 'react'
import { supabase } from './supabase'
import './index.css'

type Step = { step_no: number; instruction: string }
type Resource = {
  id: number; name: string; category: string; description: string
  who_qualifies: string | null; phone: string | null; website: string | null
  agency_owned?: boolean; score: number; upvotes?: number; downvotes?: number; steps: Step[]
}
type Who = 'me' | 'other'

const EXAMPLES: Record<Who, string[]> = {
  me: [
    "I lost my job and can't pay rent",
    'I have nowhere to sleep tonight',
    'My landlord gave me an eviction notice',
    "I just moved to Canada and don't know where to start",
    'I want to volunteer this Saturday',
  ],
  other: [
    "My aunts are seniors and they can't care for themselves",
    "My friend's kids are hungry and they're out of money",
    'My mom needs help cleaning and getting groceries',
    'My brother is in a mental health crisis',
  ],
}

export default function App() {
  const [who, setWho] = useState<Who>('me')
  const [problem, setProblem] = useState('')
  const [lastQuery, setLastQuery] = useState('')
  const [category, setCategory] = useState<string | null>(null)
  const [categories, setCategories] = useState<string[]>([])
  const [results, setResults] = useState<Resource[] | null>(null)
  const [loading, setLoading] = useState(false)
  const [error, setError] = useState('')
  const [done, setDone] = useState<Record<string, boolean>>({})
  const [voted, setVoted] = useState<Record<number, 1 | -1>>({})
  const [flagged, setFlagged] = useState<Record<number, boolean>>({})
  const [a11yOpen, setA11yOpen] = useState(false)
  const [contrast, setContrast] = useState(() => localStorage.getItem('cc-contrast') === '1')
  const [size, setSize] = useState(() => Number(localStorage.getItem('cc-size') ?? '100'))

  useEffect(() => {
    document.documentElement.style.fontSize = `${size}%`
    document.documentElement.classList.toggle('high-contrast', contrast)
    localStorage.setItem('cc-size', String(size))
    localStorage.setItem('cc-contrast', contrast ? '1' : '0')
  }, [size, contrast])

  useEffect(() => {
    supabase.rpc('list_categories').then(({ data }) => setCategories((data as string[] | null) ?? []))
  }, [])

  async function search(text: string, cat: string | null = null) {
    if (!text.trim()) return
    setProblem(text); setLastQuery(text); setCategory(cat)
    setLoading(true); setError(''); setDone({})
    const args: Record<string, unknown> = { problem: text, max_results: 6 }
    if (cat) args.filter_category = cat
    const { data, error } = await supabase.rpc('find_resources', args)
    setLoading(false)
    if (error) { setError(error.message); return }
    const list = (data ?? []) as Resource[]
    setResults(list)
    if (!cat) supabase.from('searches').insert({ query: text, top_resource_id: list[0]?.id ?? null }).then(() => {})
  }

  async function rate(id: number, vote: 1 | -1) {
    if (voted[id]) return
    setVoted(v => ({ ...v, [id]: vote }))
    await supabase.from('ratings').insert({ resource_id: id, vote, query: lastQuery })
  }

  async function flag(id: number) {
    if (flagged[id]) return
    setFlagged(f => ({ ...f, [id]: true }))
    await supabase.from('flags').insert({ resource_id: id, reason: lastQuery })
  }

  const resultCats = new Set(results?.map(r => r.category))
  const followUps = categories.length ? categories : [...resultCats]

  return (
    <main>
      <button className="a11y-btn" aria-expanded={a11yOpen} onClick={() => setA11yOpen(o => !o)}>♿ Accessibility</button>
      {a11yOpen && (
        <div className="a11y-panel" role="dialog" aria-label="Accessibility options">
          <p><strong>Text size</strong></p>
          <div className="chips">
            {[100, 125, 150].map(n => (
              <button key={n} className={`chip ${size === n ? 'active' : ''}`} onClick={() => setSize(n)}>{n === 100 ? 'A' : n === 125 ? 'A+' : 'A++'}</button>
            ))}
          </div>
          <label className="switch"><input type="checkbox" checked={contrast} onChange={e => setContrast(e.target.checked)} /> High contrast</label>
          <p className="muted small">Need another language? Use your browser's Translate button (Chrome: right-click › Translate). Works on library and public computers too.</p>
        </div>
      )}
      <header className="hero">
        <span className="eyebrow">🤝 Free · Private · Toronto</span>
        <h1>Community <span>Connections</span></h1>
        <p>Tell us what's going on. We'll connect you to the best free local services and show you exactly how to get them, step by step.</p>
      </header>
      <section className="search-card">

      <div className="toggle" role="tablist">
        <button className={who === 'me' ? 'on' : ''} onClick={() => setWho('me')}>I need help</button>
        <button className={who === 'other' ? 'on' : ''} onClick={() => setWho('other')}>I'm helping someone else</button>
      </div>

      <form onSubmit={e => { e.preventDefault(); search(problem) }}>
        <textarea
          value={problem}
          onChange={e => setProblem(e.target.value)}
          placeholder={who === 'me' ? "e.g. I lost my job and I'm behind on rent" : 'e.g. My aunts are seniors and can no longer care for themselves'}
          rows={3}
        />
        <button disabled={loading}>{loading ? 'Finding help…' : 'Find help'}</button>
      </form>

      <div className="chips">
        {EXAMPLES[who].map(x => <button key={x} className="chip" onClick={() => search(x)}>{x}</button>)}
      </div>

      </section>

      <p className="emergency">In immediate danger? Call <a href="tel:911">9-1-1</a>. Thinking about suicide? Call or text <a href="tel:988">9-8-8</a>.</p>

      {error && <p className="error">{error}</p>}

      {results && (
        <section className="followup">
          <p><strong>What kind of help are you looking for?</strong></p>
          <div className="chips">
            <button className={`chip ${!category ? 'active' : ''}`} onClick={() => search(lastQuery)}>Best matches</button>
            {followUps.map(c => (
              <button key={c} className={`chip ${category === c ? 'active' : ''}`} onClick={() => search(lastQuery, c)}>{c}</button>
            ))}
          </div>
        </section>
      )}

      {results && results.length === 0 && (
        <div className="card">
          <h2>We couldn't find an exact match</h2>
          <p>Try one of the categories above, or call or text <strong>2-1-1</strong> (24/7, 150+ languages).</p>
        </div>
      )}

      {results?.map((r, i) => (
        <article key={r.id} className={`card ${i === 0 ? 'best' : ''}`}>
          {i === 0 && <span className="badge">Best match</span>}
          <div className="meta">
            <span className="category">{r.category}</span>
            <span className={`source ${r.agency_owned ? 'agency' : ''}`}>
              {r.agency_owned ? '✓ Agency-owned info' : 'Community-curated info'}
            </span>
          </div>
          <h2>{r.name}</h2>
          <p>{r.description}</p>
          {r.who_qualifies && <p className="muted"><strong>Who it's for:</strong> {r.who_qualifies}</p>}
          <h3>How to get it</h3>
          <ol className="steps">
            {r.steps.map(s => {
              const key = `${r.id}-${s.step_no}`
              return (
                <li key={key} className={done[key] ? 'done' : ''}>
                  <label>
                    <input type="checkbox" checked={!!done[key]} onChange={() => setDone(d => ({ ...d, [key]: !d[key] }))} />
                    {s.instruction}
                  </label>
                </li>
              )
            })}
          </ol>
          <div className="actions">
            {r.phone && <a className="btn" href={`tel:${r.phone.replace(/[^0-9]/g, '')}`}>Call {r.phone}</a>}
            {r.website && <a className="btn secondary" href={r.website} target="_blank" rel="noreferrer">Visit website</a>}
          </div>
          <div className="rate">
            {voted[r.id] ? (
              <span>Thanks! Your rating helps the community rank the best services.</span>
            ) : (
              <>
                <span>Was this helpful?</span>
                <button onClick={() => rate(r.id, 1)}>👍 {(r.upvotes ?? 0) || ''}</button>
                <button onClick={() => rate(r.id, -1)}>👎</button>
              </>
            )}
            <button className="flag" onClick={() => flag(r.id)} disabled={flagged[r.id]}>
              {flagged[r.id] ? '🚩 Flagged. 3 flags sends this to moderator review.' : '🚩 Report wrong info'}
            </button>
          </div>
        </article>
      ))}

      <footer>Powered by Supabase · Postgres full-text search, Row Level Security, community ratings · Always confirm details with the service.</footer>
    </main>
  )
}
