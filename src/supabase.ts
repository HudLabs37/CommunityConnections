import { createClient } from '@supabase/supabase-js'

// Publishable key: safe to ship in the browser (access is limited by Row Level Security).
export const supabase = createClient(
  import.meta.env.VITE_SUPABASE_URL ?? 'https://kaylnzrocezlipndcban.supabase.co',
  import.meta.env.VITE_SUPABASE_ANON_KEY ?? 'sb_publishable_KqlUn-JezpuEDYyh9KL5tg_0Ds4aBG8',
)
