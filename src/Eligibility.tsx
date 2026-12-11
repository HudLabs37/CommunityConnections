import { useState } from 'react'

type A = { age?: string; income?: string; housing?: string }
type Program = { name: string; why: string; query: string }

function check(a: A): Program[] {
  const out: Program[] = []
  const low = a.income === 'Under $25k' || a.income === '$25k–$50k'
  const veryLow = a.income === 'Under $25k'
  if (a.age === '65+') out.push({ name: 'Old Age Security (OAS)', why: 'Most Canadians 65+ qualify.', query: 'OAS pension' })
  if (a.age === '65+' && low) out.push({ name: 'Guaranteed Income Supplement (GIS)', why: '65+ with lower income.', query: 'GIS pension' })
  if (a.age !== '65+' && veryLow) out.push({ name: 'Ontario Works', why: 'Help with basic needs and rent when income is very low.', query: 'Ontario Works money' })
  if ((a.age === '18–24' || a.age === '25–64') && low) out.push({ name: 'Toronto Fair Pass (TTC discount)', why: 'Lower-income adults in Toronto.', query: 'TTC fare discount' })
  if (low) out.push({ name: 'Ontario Electricity Support Program', why: 'Monthly credit on hydro bills for lower-income households.', query: 'hydro electricity bill' })
  if (a.housing === 'Renting' && low) out.push({ name: 'Toronto Rent Bank', why: 'Interest-free help if you fall behind on rent.', query: 'rent arrears' })
  if (a.age === 'Under 18') out.push({ name: 'Kids Help Phone', why: 'Free 24/7 support for young people.', query: 'youth counselling' })
  if (a.age === '65+') out.push({ name: 'Ontario Health atHome', why: 'Home care if they need help at home.', query: 'senior home care' })
  out.push({ name: '211 Toronto', why: 'Anyone can call for help finding services.', query: 'help services information' })
  return out
}

const Q: { key: keyof A; q: string; opts: string[] }[] = [
  { key: 'age', q: 'Age of the person who needs help?', opts: ['Under 18', '18–24', '25–64', '65+'] },
  { key: 'income', q: 'Household income per year (roughly)?', opts: ['Under $25k', '$25k–$50k', '$50k–$80k', 'Over $80k'] },
  { key: 'housing', q: 'Housing situation?', opts: ['Renting', 'Own home', 'No stable housing'] },
]

export default function Eligibility({ onSearch }: { onSearch: (q: string) => void }) {
  const [a, setA] = useState<A>({})
  const done = Q.every(q => a[q.key])
  return (
    <section className="elig">
      <h3>✅ What might you qualify for?</h3>
      <p className="small muted">3 quick questions. Nothing is saved or sent anywhere.</p>
      {Q.map(q => (
        <div key={q.key} className="elig-q">
          <p><strong>{q.q}</strong></p>
          <div className="chips">{q.opts.map(o => <button key={o} className={`chip ${a[q.key] === o ? 'active' : ''}`} onClick={() => setA(x => ({ ...x, [q.key]: o }))}>{o}</button>)}</div>
        </div>
      ))}
      {done && (
        <div className="elig-results">
          <p><strong>You may qualify for:</strong></p>
          <ul>{check(a).map(p => <li key={p.name}><strong>{p.name}</strong>: {p.why} <button className="link" onClick={() => onSearch(p.query)}>How to apply ›</button></li>)}</ul>
          <p className="small muted">This is a rough guide, not a decision. Each program confirms eligibility when you apply.</p>
        </div>
      )}
    </section>
  )
}
