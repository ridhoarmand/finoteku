/** What each MCP tool does. No npm: imports here, so `bun test` can load it. */
import type { SupabaseClient } from 'https://esm.sh/@supabase/supabase-js@2';
import * as userData from '../finoteku-agent/data/users.ts';

/** Names only, no ids: the model sends names back and the server matches them. */
export async function getContext(supabase: SupabaseClient, userId: string) {
  const ctx = await userData.getContext(supabase, userId);
  if (!ctx) throw new Error('Data akun gagal dimuat. Coba lagi.');
  return {
    today: ctx.today,
    timezone: ctx.timezone,
    wallets: ctx.wallets.map((w) => ({ name: w.name, balance: w.balance })),
    categories: ctx.categories.map((c) => ({ name: c.name, type: c.type, parent: c.parent_name })),
  };
}
