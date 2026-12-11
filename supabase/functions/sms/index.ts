// Text-message version of Community Connections.
// Someone texts their problem to your Twilio number; Twilio POSTs here; we reply with the top match by SMS.
// Setup: see README "SMS line". Not deployed by default.
import { createClient } from 'npm:@supabase/supabase-js@2'

const supabase = createClient(Deno.env.get('SUPABASE_URL')!, Deno.env.get('SUPABASE_ANON_KEY')!)

const xml = (s: string) => s.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;')
const twiml = (msg: string) =>
  new Response(`<?xml version="1.0" encoding="UTF-8"?><Response><Message>${xml(msg)}</Message></Response>`,
    { headers: { 'Content-Type': 'text/xml' } })

Deno.serve(async (req) => {
  const form = await req.formData()
  const body = String(form.get('Body') ?? '').trim()
  // TODO before going live: verify the X-Twilio-Signature header with your Twilio auth token.

  if (!body || /^(help|hi|hello|start)$/i.test(body)) {
    return twiml('Community Connections: text what you need, like "food bank" or "my mom needs home care". In danger? Call 911. Crisis? Call or text 988.')
  }

  const { data, error } = await supabase.rpc('find_resources', { problem: body, max_results: 2 })
  if (error || !data?.length) {
    return twiml("We're still building answers for that. Call or text 211 (24/7, 150+ languages) for help finding services.")
  }
  const [top, next] = data as { name: string; phone: string | null; website: string | null; steps: { instruction: string }[] }[]
  const steps = top.steps.slice(0, 3).map((s, i) => `${i + 1}. ${s.instruction}`).join('\n')
  const msg = `${top.name}${top.phone ? ' - ' + top.phone : ''}\n${steps}${next ? `\nAlso: ${next.name}${next.phone ? ' ' + next.phone : ''}` : ''}\nReply with another question anytime.`
  return twiml(msg.slice(0, 1500))
})
