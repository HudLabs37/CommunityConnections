import { useState } from 'react'
import { supabase } from './supabase'
import './index.css'

type Step = { step_no: number; instruction: string }
type Resource = {
  id: number; name: string; category: string; description: string
  who_qualifies: string | null; phone: string | null; website: string | null
  score: number; steps: Step[]
}

const EXAMPLES = [
  "I lost my job and can't pay rent",
  'I have nowhere to sleep tonight',
  "My kids are hungry and I'm out of money",
  'My landlord gave me an eviction notice',
  "I just moved to Canada and don't know where to start",
]

export default function App() {
  const [problem, setProblem] = useState('')
  const [results, setResults] = useState<Resource[] | null>(null)
  const [loading, setLoading] = useState(false)
  const [error, setError] = useState('')
  const [done, setDone] = useState<Record<string, boolean>>({})

  async function search(text: string) {
    if (!text.trim()) return
    setProblem(text)
    setLoading(true); setError(''); setDone({})
    const { data, error } = await supabase.rpc('find_resources', { problem: text, max_results: 3 })
    setLoading(false)
    if (error) { setError(error.message); return }
    const list = (data ?? []) as Resource[]
    setResults(list)
    supabase.from('searches').insert({ query: text, top_resource_id: list[0]?.id ?? null }).then(() => {})
  }

  return (
    <main>
      <header>
        <h1>Find Help Toronto</h1>
        <p>Tell us what's going on. We'll point you to a free local service and show you exactly how to get it.</p>
      </header>

      <form onSubmit={e => { e.preventDefault(); search(problem) }}>
        <textarea
          value={problem}
          onChange={e => setProblem(e.target.value)}
          placeholder="e.g. I lost my job and I'm behind on rent"
          rows={3}
        />
        <button disabled={loading}>{loading ? 'Finding help…' : 'Find help'}</button>
      </form>

      <div className="chips">
        {EXAMPLES.map(x => <button key={x} className="chip" onClick={() => search(x)}>{x}</button>)}
      </div>

      <p className="emergency">In immediate danger? Call <a href="tel:911">9-1-1</a>. Thinking about suicide? Call or text <a href="tel:988">9-8-8</a>.</p>

      {error && <p className="error">{error}</p>}

      {results && results.length === 0 && (
        <div className="card">
          <h2>We couldn't find an exact match</h2>
          <p>Call or text <strong>2-1-1</strong> (24/7, 150+ languages). They can connect you to any service in Toronto.</p>
        </div>
      )}

      {results?.map((r, i) => (
        <article key={r.id} className={`card ${i === 0 ? 'best' : ''}`}>
          {i === 0 && <span className="badge">Best match</span>}
          <span className="category">{r.category}</span>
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
        </article>
      ))}

      <footer>Built with Supabase · Information may change, always confirm with the service.</footer>
    </main>
  )
}
