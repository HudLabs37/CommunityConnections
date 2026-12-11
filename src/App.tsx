import { lazy, Suspense, useEffect, useState } from 'react'
import { supabase } from './supabase'
import type { User } from '@supabase/supabase-js'
import './index.css'
import { hoursLabel, isOpenNow } from './hours'
import { downloadReminder } from './ics'
import Eligibility from './Eligibility'
import { LANGS, translate, type Lang } from './i18n'
const AgencyDashboard = lazy(() => import('./AgencyDashboard'))
const MapView = lazy(() => import('./MapView'))

type Step = { step_no: number; instruction: string }
type Resource = {
  id: number; name: string; category: string; description: string
  who_qualifies: string | null; phone: string | null; email?: string | null; website: string | null
  agency_owned?: boolean; community_verified?: boolean; score: number; upvotes?: number; downvotes?: number; steps: Step[]; tips?: { body: string; demo?: boolean }[]
  is_24_7?: boolean; open_days?: number[] | null; open_time?: string | null; close_time?: string | null
}
type Who = 'me' | 'other'

const MEDICAL = /\b(sick|pain|symptom|fever|medic|medication|pills?|doctor|diagnos|injur|bleed|pregnan|disease|infection|rash|cough|health|dose|hurt)/i
const LEGAL = /\b(legal|lawyer|court|sue|sued|arrest|charged|custody|divorce|immigration|evict|lawsuit|contract|police|rights)/i

const EXAMPLES: Record<Who, string[]> = {
  me: [
    "I lost my job and can't pay rent",
    'I have nowhere to sleep tonight',
    'My landlord gave me an eviction notice',
    "I just moved to Canada and don't know where to start",
    'I want to volunteer this Saturday',
    'I want to find a donation centre near me that takes a TV',
  ],
  other: [
    "My aunts are seniors and they can't care for themselves",
    'I know someone experiencing food insecurity, what resources can I direct them to?',
    'My mom needs help cleaning and getting groceries',
    'My brother is in a mental health crisis',
  ],
}

type Answers = { urgency?: string; who?: string; contact?: string }
const QUESTIONS: { key: keyof Answers; q: string; options: string[] }[] = [
  { key: 'urgency', q: 'How urgent is it?', options: ['Today', 'This week', 'Planning ahead'] },
  { key: 'who', q: 'Who is the help for?', options: ['Senior', 'Adult', 'Youth', 'Family with kids'] },
  { key: 'contact', q: 'How do they prefer to reach out?', options: ['Phone', 'Online', 'In person'] },
]

function rerank(list: Resource[], a: Answers): Resource[] {
  const scored = list.map((r, idx) => {
    const t = `${r.name} ${r.category} ${r.description} ${r.who_qualifies ?? ''}`.toLowerCase()
    let s = r.score ?? 0
    if (a.urgency === 'Today') { if (/24\/7|crisis|shelter|tonight|any time|helpline/.test(t)) s += 0.5 }
    if (a.urgency === 'Planning ahead') { if (/pension|long-term|apply|application|training/.test(t)) s += 0.3 }
    if (a.who === 'Senior') { if (/senior|65|elder|home care/.test(t)) s += 0.5; if (/youth|kids help|children/.test(t)) s -= 0.6 }
    if (a.who === 'Youth') { if (/youth|young|kid|student/.test(t)) s += 0.5; if (/senior|65/.test(t)) s -= 0.6 }
    if (a.who === 'Family with kids') { if (/famil|kid|child|food/.test(t)) s += 0.4; if (/senior|65/.test(t)) s -= 0.4 }
    if (a.who === 'Adult') { if (/senior|65|youth|kids help/.test(t)) s -= 0.3 }
    if (a.contact === 'Phone' && r.phone) s += 0.25
    if (a.contact === 'Online' && r.website) s += 0.15
    if (a.contact === 'In person' && /visit|branch|drop|bring|arrive|store|depot|centre/.test(t + r.steps.map(x => x.instruction).join(' ').toLowerCase())) s += 0.3
    return { r, s, idx }
  })
  return scored.sort((x, y) => y.s - x.s || x.idx - y.idx).map(x => x.r)
}

const PROMPTS: { cat: string; icon: string; items: string[] }[] = [
  { cat: 'Food', icon: '🍎', items: ["My kids are hungry and the fridge is empty", 'My grandma needs meals delivered'] },
  { cat: 'Seniors', icon: '👵', items: ['My aunts are getting older, what help is out there?', 'My dad needs help cleaning his home'] },
  { cat: 'Housing', icon: '🏠', items: ["I'm behind on rent", 'I have nowhere to sleep tonight'] },
  { cat: 'Volunteer', icon: '🙌', items: ['I want to volunteer this Saturday', 'Where can I help sort food?'] },
  { cat: 'Donate', icon: '📦', items: ['Where can I donate a TV?', 'I want to give away an old couch'] },
  { cat: 'Jobs & money', icon: '💼', items: ['I just lost my job', 'How do I get my OAS pension?'] },
]

export default function App() {
  const [lang, setLang] = useState<Lang>(() => (localStorage.getItem('cc-lang') as Lang) || 'en')
  useEffect(() => { localStorage.setItem('cc-lang', lang); document.documentElement.lang = lang }, [lang])
  const t = translate(lang)
  const [openNow, setOpenNow] = useState(false)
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
  const [area, setArea] = useState(() => localStorage.getItem('cc-area') ?? '')
  const [areaDraft, setAreaDraft] = useState('')
  const [tipOpen, setTipOpen] = useState<number | null>(null)
  const [tipText, setTipText] = useState('')
  const [tipSent, setTipSent] = useState<Record<number, boolean>>({})
  const [user, setUser] = useState<User | null>(null)
  const [authOpen, setAuthOpen] = useState(false)
  const [email, setEmail] = useState('')
  const [authMsg, setAuthMsg] = useState('')
  const [saved, setSaved] = useState<{ id: number; query: string; created_at: string }[]>([])
  const [reviewsOpen, setReviewsOpen] = useState<Record<number, boolean>>({})
  const [myList, setMyList] = useState<Resource[]>(() => { try { return JSON.parse(localStorage.getItem('cc-list') ?? '[]') } catch { return [] } })
  const [trayOpen, setTrayOpen] = useState(false)
  useEffect(() => { localStorage.setItem('cc-list', JSON.stringify(myList)) }, [myList])
  const inList = (id: number) => myList.some(x => x.id === id)
  const toggleList = (r: Resource) => setMyList(l => l.some(x => x.id === r.id) ? l.filter(x => x.id !== r.id) : [...l, r])
  function printList() {
    document.documentElement.classList.add('print-list-mode')
    setTimeout(() => { window.print(); document.documentElement.classList.remove('print-list-mode') }, 50)
  }
  const [resCount, setResCount] = useState<number | null>(null)
  const [shared, setShared] = useState<number | null>(null)
  useEffect(() => {
    supabase.from('resources').select('id', { count: 'exact', head: true }).then(({ count }) => setResCount(count ?? null), () => {})
  }, [])
  async function share(r: Resource) {
    const text = `${r.name}\n${r.description}\n${r.phone ? 'Phone: ' + r.phone + '\n' : ''}${r.steps.map(s => `${s.step_no}. ${s.instruction}`).join('\n')}\n${r.website ?? ''}\n(via Community Connections)`
    try {
      if (navigator.share) await navigator.share({ title: r.name, text })
      else { await navigator.clipboard.writeText(text); setShared(r.id); setTimeout(() => setShared(null), 2500) }
    } catch { /* user cancelled */ }
  }
  const [answers, setAnswers] = useState<Answers>({})
  const [qStep, setQStep] = useState(0)
  const shown = results ? rerank(results, answers).filter(r => !openNow || isOpenNow(r)).slice(0, 6) : []
  const answered = Object.values(answers).filter(Boolean)
  const [eligOpen, setEligOpen] = useState(false)
  const [agencyOpen, setAgencyOpen] = useState(false)
  const [claimed, setClaimed] = useState<Record<number, boolean>>({})
  function needSignIn(reason: string) {
    if (user) return false
    setAuthOpen(true); setAuthMsg(reason); window.scrollTo({ top: 0, behavior: 'smooth' })
    return true
  }
  async function claim(id: number) {
    if (needSignIn('Sign in with your agency email to claim this listing.')) return
    const { error } = await supabase.from('agency_owners').insert({ resource_id: id })
    setClaimed(c => ({ ...c, [id]: true }))
    if (!error) setAgencyOpen(true)
  }
  const [mapOpen, setMapOpen] = useState(false)
  const [addOpen, setAddOpen] = useState(false)
  const [sub, setSub] = useState({ kind: 'resource', name: '', category: '', description: '', contact: '', steps: '' })
  const [subMsg, setSubMsg] = useState('')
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
    supabase.auth.getUser().then(({ data }) => setUser(data.user))
    const { data: sub } = supabase.auth.onAuthStateChange((_e, session) => setUser(session?.user ?? null))
    return () => sub.subscription.unsubscribe()
  }, [])

  useEffect(() => { if (user) loadSaved(); else setSaved([]) }, [user])

  async function loadSaved() {
    const { data } = await supabase.from('saved_searches').select('id, query, created_at').order('created_at', { ascending: false }).limit(20)
    setSaved(data ?? [])
  }

  async function signIn(e: React.FormEvent) {
    e.preventDefault()
    const { error } = await supabase.auth.signInWithOtp({ email, options: { emailRedirectTo: window.location.origin } })
    setAuthMsg(error ? error.message : '📬 Check your email for a sign-in link.')
  }

  useEffect(() => {
    supabase.rpc('list_categories').then(({ data }) => setCategories((data as string[] | null) ?? []))
  }, [])

  async function search(text: string, cat: string | null = null) {
    if (!text.trim()) return
    setProblem(text); setLastQuery(text); setCategory(cat)
    setLoading(true); setError(''); setDone({})
    const args: Record<string, unknown> = { problem: text, max_results: 12 }
    if (cat) args.filter_category = cat
    const { data, error } = await supabase.rpc('find_resources', args)
    setLoading(false)
    if (error) { setError(error.message); return }
    const list = (data ?? []) as Resource[]
    setResults(list); setAnswers({}); setQStep(0)
    if (!cat && user && !saved.some(x => x.query === text)) {
      supabase.from('saved_searches').insert({ query: text, area: area || null }).then(() => loadSaved())
    }
    if (!cat) supabase.from('searches').insert({ query: text, top_resource_id: list[0]?.id ?? null, area: area || null }).then(() => {})
  }

  async function rate(id: number, vote: 1 | -1) {
    if (voted[id]) return
    if (needSignIn('Sign in to rate. One vote per person keeps rankings fair.')) return
    setVoted(v => ({ ...v, [id]: vote }))
    await supabase.from('ratings').insert({ resource_id: id, vote })
  }

  function saveArea(v: string) {
    const clean = v.trim().toUpperCase().slice(0, 7)
    setArea(clean); localStorage.setItem('cc-area', clean)
  }

  function useMyLocation() {
    navigator.geolocation?.getCurrentPosition(
      pos => saveArea(`${pos.coords.latitude.toFixed(2)},${pos.coords.longitude.toFixed(2)}`),
      () => setError('Location permission denied. Type your postal code instead.'),
    )
  }

  function track(id: number, kind: 'call' | 'website') {
    supabase.from('clicks').insert({ resource_id: id, kind, area: area || null }).then(() => {})
  }

  function emailLink(r: Resource) {
    const subject = `Request for help: ${r.name}`
    const body = `Hello,\n\nI'm reaching out ${who === 'other' ? 'on behalf of a family member' : 'for myself'} about your ${r.name} service.\n\nWhat we need: ${lastQuery}\nArea: ${area || '(postal code)'}\nName: \nAddress: \nBest phone to reach us: \nAnything else (dietary needs, accessibility, language): \n\nCould you let us know the next step to get started?\n\nThank you!\n(Sent via Community Connections)`
    return `mailto:${r.email}?subject=${encodeURIComponent(subject)}&body=${encodeURIComponent(body)}`
  }

  function scrub(t: string) {
    return t
      .replace(/[\w.+-]+@[\w-]+\.[\w.]+/g, '[email]')
      .replace(/\+?1?[\s-.(]*\d{3}[\s-.)]*\d{3}[\s-.]*\d{4}/g, '[phone]')
      .replace(/\b[A-Za-z]\d[A-Za-z][ -]?\d[A-Za-z]\d\b/g, '[postal code]')
      .replace(/\b\d{1,5}\s+\w+\s+(street|st|avenue|ave|road|rd|blvd|drive|dr|crescent|cres)\b/gi, '[address]')
  }

  function openShare(id: number) {
    if (needSignIn('Sign in to share what worked. Your name is never shown.')) return
    setTipOpen(o => o === id ? null : id)
    setTipText(scrub(`I searched "${lastQuery}". What worked for me: `))
  }

  async function keepPrivate(id: number) {
    if (needSignIn('Sign in to vote.')) return
    // Counts as a private "this worked" signal: no text, not tied to the user.
    await supabase.from('ratings').insert({ resource_id: id, vote: 1 })
    setVoted(v => ({ ...v, [id]: 1 }))
    setTipSent(t => ({ ...t, [id]: true })); setTipOpen(null); setTipText('')
  }

  async function sendTip(id: number) {
    if (tipText.trim().length < 10) return
    const { error } = await supabase.from('tips').insert({ resource_id: id, body: scrub(tipText.trim()) })
    if (error) { alert(error.message); return }
    setTipSent(t => ({ ...t, [id]: true })); setTipOpen(null); setTipText('')
  }

  async function submitConnection(e: React.FormEvent) {
    e.preventDefault()
    if (needSignIn('Sign in to add a community connection.')) return
    const { error } = await supabase.from('submissions').insert({ ...sub, description: scrub(sub.description) })
    if (error) { setSubMsg(error.message.includes('Too many') ? error.message : 'Could not submit right now. Please try again.'); return }
    setSubMsg('🎉 Thanks! A volunteer will review it before it goes live.')
    setSub({ kind: 'resource', name: '', category: '', description: '', contact: '', steps: '' })
  }

  async function flag(id: number) {
    if (flagged[id]) return
    if (needSignIn('Please sign in to report a listing. It keeps reports honest.')) return
    setFlagged(f => ({ ...f, [id]: true }))
    await supabase.from('flags').insert({ resource_id: id, reason: lastQuery })
  }

  const resultCats = new Set(results?.map(r => r.category))
  const followUps = categories.length ? categories : [...resultCats]

  return (
    <main>
      <button className="a11y-btn" aria-expanded={a11yOpen} onClick={() => setA11yOpen(o => !o)}>♿ {t('a11y')}</button>
      <select className="lang" value={lang} onChange={e => setLang(e.target.value as Lang)} aria-label="Language">
        {Object.entries(LANGS).map(([k, v]) => <option key={k} value={k}>🌐 {v}</option>)}
      </select>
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
      <div className="account">
        {user ? (
          <span>👤 {user.email} <button className="link" onClick={() => setAgencyOpen(o => !o)}>🏛 Agency dashboard</button> <button className="link" onClick={() => supabase.auth.signOut()}>Sign out</button></span>
        ) : (
          <button className="link" onClick={() => setAuthOpen(o => !o)}>🔐 {t('signin')}</button>
        )}
        {!user && authOpen && (
          <form className="auth-form" onSubmit={signIn}>
            <input type="email" required value={email} onChange={e => setEmail(e.target.value)} placeholder="you@email.com" aria-label="Email" />
            <button className="chip active" type="submit">Email me a link</button>
            {authMsg && <span className="small">{authMsg}</span>}
            <span className="small muted">No password. Without signing in, searches stay anonymous and auto-delete.</span>
          </form>
        )}
      </div>

      <header className="hero">
        <span className="eyebrow">🤝 Free · Private · Toronto</span>
        <h1>Community <span>Connections</span></h1>
        <p className="tagline">{t('tagline')}</p>
        {resCount !== null && resCount > 0 && <p className="stats">📚 {resCount} community connections · {categories.length || ''} {categories.length ? 'categories · ' : ''}🆓 always free</p>}
        <p>{t('intro')}</p>
        {lang !== 'en' && <p className="small muted">{t('listingsNote')}</p>}
      </header>
      {user && agencyOpen && <Suspense fallback={null}><AgencyDashboard /></Suspense>}

      <section className="search-card">

      <div className="toggle" role="tablist">
        <button className={who === 'me' ? 'on' : ''} onClick={() => setWho('me')}>{t('me')}</button>
        <button className={who === 'other' ? 'on' : ''} onClick={() => setWho('other')}>{t('other')}</button>
      </div>

      <form onSubmit={e => { e.preventDefault(); search(problem) }}>
        <textarea
          value={problem}
          onChange={e => setProblem(e.target.value)}
          placeholder={who === 'me' ? t('placeholderMe') : t('placeholderOther')}
          rows={3}
        />
        <button disabled={loading}>{loading ? t('finding') : t('find')}</button>
      </form>

      <div className="chips">
        {EXAMPLES[who].map(x => <button key={x} className="chip" onClick={() => search(x)}>{x}</button>)}
      </div>

      </section>

      {!results && (
        <section className="prompts">
          <h3>{t('tryThese')}</h3>
          <div className="prompt-grid">
            {PROMPTS.map(g => (
              <div key={g.cat} className="prompt-group">
                <strong>{g.icon} {g.cat}</strong>
                {g.items.map(x => <button key={x} className="chip" onClick={() => search(x)}>{x}</button>)}
              </div>
            ))}
          </div>
        </section>
      )}

      <section className="add-cta">
        <div>
          <strong>Know a service or have a tip that helped you?</strong>
          <p className="small muted">Add a resource or a how-to guide. Volunteers review every submission.</p>
        </div>
        <button className="btn" onClick={() => { if (needSignIn('Sign in to add a community connection.')) return; setAddOpen(o => !o); setSubMsg('') }}>➕ {t('add')}</button>
      </section>
      {addOpen && (
        <form className="add-form" onSubmit={submitConnection}>
          <div className="toggle">
            <button type="button" className={sub.kind === 'resource' ? 'on' : ''} onClick={() => setSub(s => ({ ...s, kind: 'resource' }))}>A resource / service</button>
            <button type="button" className={sub.kind === 'guide' ? 'on' : ''} onClick={() => setSub(s => ({ ...s, kind: 'guide' }))}>A how-to guide</button>
          </div>
          <input required placeholder={sub.kind === 'resource' ? 'Name, e.g. Parkdale Community Food Bank' : 'Title, e.g. How to apply for the Ontario Trillium Benefit'} value={sub.name} onChange={e => setSub(s => ({ ...s, name: e.target.value }))} />
          <input placeholder="Category, e.g. Food, Seniors, Housing" value={sub.category} onChange={e => setSub(s => ({ ...s, category: e.target.value }))} />
          <textarea required rows={3} placeholder="What is it and who is it for?" value={sub.description} onChange={e => setSub(s => ({ ...s, description: e.target.value }))} />
          <input placeholder="Website, phone or email (optional)" value={sub.contact} onChange={e => setSub(s => ({ ...s, contact: e.target.value }))} />
          <textarea rows={3} placeholder="Step-by-step: how do people access it?" value={sub.steps} onChange={e => setSub(s => ({ ...s, steps: e.target.value }))} />
          <button type="submit">Submit for review</button>
          {subMsg && <p className="small">{subMsg}</p>}
        </form>
      )}

      {user && saved.length > 0 && (
        <div className="saved">
          <strong>🕘 My saved searches</strong>
          <div className="chips">
            {saved.map(x => <button key={x.id} className="chip" onClick={() => search(x.query)}>{x.query}</button>)}
          </div>
        </div>
      )}

      <div className="location">
        {area ? (
          <span>📍 Showing help for <strong>{area}</strong> <button className="link" onClick={() => saveArea('')}>change</button></span>
        ) : (
          <form className="loc-form" onSubmit={e => { e.preventDefault(); saveArea(areaDraft) }}>
            <span>📍 Set your location once:</span>
            <input value={areaDraft} onChange={e => setAreaDraft(e.target.value)} placeholder="Postal code, e.g. M6J" aria-label="Postal code" />
            <button type="submit" className="chip">Save</button>
            <button type="button" className="chip" onClick={useMyLocation}>Use my location</button>
          </form>
        )}
      </div>

      <button className="map-toggle elig-toggle" onClick={() => setEligOpen(o => !o)}>✅ {eligOpen ? 'Hide eligibility check' : t('elig')}</button>
      {eligOpen && <Eligibility onSearch={q => { search(q); setEligOpen(false) }} />}

      <button className="map-toggle" onClick={() => setMapOpen(o => !o)}>🗺️ {mapOpen ? 'Hide map' : t('map')}</button>
      {mapOpen && <Suspense fallback={<p className="small">Loading map…</p>}><MapView /></Suspense>}

      <p className="emergency">{lang === 'en' ? <>In immediate danger? Call <a href="tel:911">9-1-1</a>. Thinking about suicide? Call or text <a href="tel:988">9-8-8</a>.</> : t('emergency')}</p>

      {error && <p className="error">{error}</p>}

      {results && (MEDICAL.test(lastQuery) || LEGAL.test(lastQuery)) && (
        <div className="disclaimer" role="note">
          {MEDICAL.test(lastQuery) && <p>⚕️ <strong>This isn't medical advice. We're not doctors.</strong> For health questions, call <a href="tel:811">Health811 (8-1-1)</a> to talk to a nurse 24/7, or 9-1-1 in an emergency.</p>}
          {LEGAL.test(lastQuery) && <p>⚖️ <strong>This isn't legal advice. We're not lawyers.</strong> For free legal help, call <a href="tel:18006688258">Legal Aid Ontario (1-800-668-8258)</a>.</p>}
        </div>
      )}

      {results && (
        <section className="followup">
          <p><strong>{t('kind')}</strong></p>
          <div className="chips">
            <button className={`chip ${openNow ? 'active open-chip' : ''}`} onClick={() => setOpenNow(o => !o)}>🟢 Open now</button>
            <button className={`chip ${!category ? 'active' : ''}`} onClick={() => search(lastQuery)}>Best matches</button>
            {followUps.map(c => (
              <button key={c} className={`chip ${category === c ? 'active' : ''}`} onClick={() => search(lastQuery, c)}>{c}</button>
            ))}
          </div>
        </section>
      )}

      {results && results.length === 0 && (
        <div className="card nomatch">
          <h2>🌱 Thanks for asking!</h2>
          <p>We're still building community answers for "<em>{lastQuery}</em>". Your question has been noted so volunteers can add the right resources.</p>
          <p><strong>Know something that helps?</strong> Add it for the next person.</p>
          <button className="btn" onClick={() => { if (needSignIn('Sign in to add a community connection.')) return; setSub(s => ({ ...s, description: lastQuery })); setAddOpen(true); setSubMsg(''); setTimeout(() => document.querySelector('.add-form')?.scrollIntoView({ behavior: 'smooth' }), 50) }}>➕ Add a community connection</button>
          <p className="small muted" style={{ marginTop: 12 }}>Need help right now? Call or text <strong>2-1-1</strong> (24/7, 150+ languages), or browse the categories above.</p>
        </div>
      )}

      {results && results.length > 1 && (
        <section className="narrow">
          {qStep < QUESTIONS.length ? (
            <>
              <p className="small muted">Help us narrow it down · {qStep + 1} of {QUESTIONS.length}</p>
              <p><strong>{QUESTIONS[qStep].q}</strong></p>
              <div className="chips">
                {QUESTIONS[qStep].options.map(o => (
                  <button key={o} className="chip" onClick={() => { setAnswers(a => ({ ...a, [QUESTIONS[qStep].key]: o })); setQStep(s => s + 1) }}>{o}</button>
                ))}
                <button className="chip skip" onClick={() => setQStep(s => s + 1)}>Skip</button>
              </div>
            </>
          ) : (
            <p className="small">✨ Results tailored{answered.length ? ' for: ' : ''}<strong>{answered.join(' · ')}</strong>
              {' '}<button className="link" onClick={() => { setAnswers({}); setQStep(0) }}>start over</button></p>
          )}
          {qStep > 0 && qStep < QUESTIONS.length && answered.length > 0 && <p className="small muted">So far: {answered.join(' · ')}</p>}
        </section>
      )}

      {results && results.length > 0 && openNow && shown.length === 0 && (
        <div className="card"><p>Nothing in these results is open right now. 24/7 help: call or text <strong>2-1-1</strong>, or <strong>9-8-8</strong> in a crisis. <button className="link" onClick={() => setOpenNow(false)}>Show all</button></p></div>
      )}

      {results && results.length > 0 && (
        <div className="print-bar">
          <button className="chip" onClick={() => window.print()}>🖨 Save / print this list</button>
          <span className="small muted">Social workers: save as PDF to hand to a client. · 🧪 Ratings, badges and comments include demo data.</span>
        </div>
      )}

      {shown.map((r, i) => (
        <article key={r.id} className={`card ${i === 0 ? 'best' : ''}`}>
          {i === 0 && <span className="badge">{t('best')}</span>}
          <button className={`add-list ${inList(r.id) ? 'on' : ''}`} onClick={() => toggleList(r)}>{inList(r.id) ? '✓ In my list' : '➕ Add to my list'}</button>
          <div className="meta">
            <span className="category">{r.category}</span>
            {r.community_verified && <span className="source verified">✅ Verified by community</span>}
            <span className={`source ${r.agency_owned ? 'agency' : ''}`}>
              {r.agency_owned ? '🏛 Agency verified' : 'Community-curated info'}
            </span>
          </div>
          <h2>{r.name}</h2>
          {(() => { const up = r.upvotes ?? 0, down = r.downvotes ?? 0, n = up + down; return n > 0 && (
            <button className="rating-summary" onClick={() => setReviewsOpen(o => ({ ...o, [r.id]: !o[r.id] }))}>
              🙌 {up} {up === 1 ? 'person says' : 'people say'} this worked · {Math.round((up / n) * 100)}% helpful · {r.tips?.length ?? 0} comment{(r.tips?.length ?? 0) === 1 ? '' : 's'} ›
            </button>) })()}
          {(() => { const h = hoursLabel(r); return h && <p className={`hours ${h.open ? 'open' : 'closed'}`}>{h.open ? '🟢' : '🔴'} {h.text}</p> })()}
          {area && <p className="near">📍 Serves {area} · all of Toronto</p>}
          <p>{r.description}</p>
          {r.who_qualifies && <p className="muted"><strong>{t('whoFor')}</strong> {r.who_qualifies}</p>}
          <h3>{t('howTo')}</h3>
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
          {(reviewsOpen[r.id] || (i === 0 && !!r.tips?.length)) && (
            <div className="tips">
              <h4>⭐ Ratings & comments</h4>
              <div className="bar"><div style={{ width: `${(r.upvotes ?? 0) + (r.downvotes ?? 0) ? Math.round(((r.upvotes ?? 0) / ((r.upvotes ?? 0) + (r.downvotes ?? 0))) * 100) : 0}%` }} /></div>
              <p className="small">👍 {r.upvotes ?? 0} helpful · 👎 {r.downvotes ?? 0} not helpful</p>
              {r.tips?.length ? r.tips.map((t, k) => <blockquote key={k}>“{t.body}”<span> · Anonymous community member{t.demo && <em className="demo-tag">Demo</em>}</span></blockquote>)
                : <p className="small muted">No comments yet. Tap "This worked for me" to share yours.</p>}
            </div>
          )}
          <div className="actions">
            {r.email && <a className="btn email" onClick={() => track(r.id, 'website')} href={emailLink(r)}>✉️ Email them for me</a>}
            {r.phone && <a className="btn" onClick={() => track(r.id, 'call')} href={`tel:${r.phone.replace(/[^0-9]/g, '')}`}>{t('call')} {r.phone}</a>}
            <button className="btn share" onClick={() => downloadReminder(r.name, r.phone, r.steps.map(s => s.instruction))}>⏰ Remind me</button>
            <button className="btn share" onClick={() => share(r)}>{shared === r.id ? '✓ Copied!' : '📤 Share'}</button>
            {r.website && <a className="btn secondary" onClick={() => track(r.id, 'website')} href={r.website} target="_blank" rel="noreferrer">{t('website')}</a>}
          </div>
          <div className="rate">
            {voted[r.id] ? (
              <span>Thanks! Your rating helps the community rank the best services.</span>
            ) : (
              <>
                <span>{t('helpful')}</span>
                <button onClick={() => rate(r.id, 1)}>👍 {(r.upvotes ?? 0) || ''}</button>
                <button onClick={() => rate(r.id, -1)}>👎</button>
              </>
            )}
            {!r.agency_owned && <button className="flag" onClick={() => claim(r.id)} disabled={claimed[r.id]}>{claimed[r.id] ? '🏛 Claim sent' : '🏛 Claim this listing'}</button>}
            <button className="flag" onClick={() => openShare(r.id)} disabled={tipSent[r.id]}>
              {tipSent[r.id] ? '✅ Thanks for helping the community!' : '✅ This worked for me'}
            </button>
            <button className="flag" onClick={() => flag(r.id)} disabled={flagged[r.id]}>
              {flagged[r.id] ? '❗ Reported. 3 reports sends this to admin review.' : <><span className="bang">!</span> Report</>}
            </button>
          </div>
          {tipOpen === r.id && (
            <div className="tip-form">
              <p className="small"><strong>How do you want to share?</strong></p>
              <button className="btn secondary" onClick={() => keepPrivate(r.id)}>🔒 Keep it private</button>
              <p className="small muted">Just counts as "this worked" to rank it higher. Nothing you typed is shared.</p>
              <hr />
              <p className="small"><strong>🌍 Or share your steps publicly, anonymously.</strong> We removed emails, phone numbers, postal codes and addresses. Edit out anything else personal (like names) before posting. It's never linked to your account.</p>
              <textarea rows={4} value={tipText} onChange={e => setTipText(e.target.value)} />
              <button className="btn" onClick={() => sendTip(r.id)}>Post anonymously (after review)</button>
            </div>
          )}
        </article>
      ))}

      {myList.length > 0 && (
        <div className="tray">
          {trayOpen && (
            <div className="tray-panel">
              <strong>📋 My list</strong>
              <ul>{myList.map(x => <li key={x.id}>{x.name} <button className="link" onClick={() => toggleList(x)}>remove</button></li>)}</ul>
              <button className="btn" onClick={printList}>🖨 Print / save as PDF</button>
              <button className="link" onClick={() => setMyList([])}>Clear list</button>
            </div>
          )}
          <button className="tray-btn" onClick={() => setTrayOpen(o => !o)}>📋 My list ({myList.length})</button>
        </div>
      )}

      <section className="print-list">
        <h1>Community Connections: resources for you</h1>
        <p>Prepared {new Date().toLocaleDateString()}. Always confirm details with the service.</p>
        {myList.map(x => (
          <div key={x.id} className="pl-item">
            <h2>{x.name}</h2>
            <p>{x.description}</p>
            {x.who_qualifies && <p><strong>Who it's for:</strong> {x.who_qualifies}</p>}
            <ol>{x.steps.map(s => <li key={s.step_no}>{s.instruction}</li>)}</ol>
            <p>{x.phone && <>📞 {x.phone} </>}{x.email && <>✉️ {x.email} </>}{x.website && <>🌐 {x.website}</>}</p>
          </div>
        ))}
      </section>

      <footer>Powered by Supabase · Postgres full-text search, Row Level Security, community ratings · Always confirm details with the service.</footer>
    </main>
  )
}
