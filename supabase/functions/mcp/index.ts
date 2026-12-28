/**
 * Finoteku MCP server. The client's own model (Muse, Claude) reads the chat; this only
 * runs the tools, as the signed-in user, so RLS decides what they can touch.
 * Deployed with --no-verify-jwt: withSupabase checks the token, and OAuth discovery
 * has to answer requests that have none yet.
 */
import type { SupabaseClient } from 'https://esm.sh/@supabase/supabase-js@2';
import { createMcpHandler, McpServer } from 'npm:@modelcontextprotocol/server@2.6.0';
import { pipeline } from 'npm:@supabase/middleware@1.0.0';
import { withOAuthProtectedResource, withSupabase } from 'npm:@supabase/server@1.10.0';
import { z } from 'npm:zod@4.6.7';
import * as tools from './tools.ts';

const INSTRUCTIONS =
  `Finoteku adalah catatan keuangan pribadi pengguna. Semua nominal dalam rupiah.
Panggil get_context lebih dulu untuk mengetahui tanggal hari ini, dompet, saldo, dan kategori.`;

const json = (data: unknown) => ({ content: [{ type: 'text' as const, text: JSON.stringify(data) }] });

Deno.serve(
  pipeline(
    [withOAuthProtectedResource(), withSupabase({ auth: 'user' })],
    (req, { supabase, userClaims }) => {
      const db = supabase as unknown as SupabaseClient;
      const userId = userClaims!.id; // auth: 'user' never gets here without one

      const handler = createMcpHandler(() => {
        const server = new McpServer({ name: 'finoteku', version: '0.1.0' }, { instructions: INSTRUCTIONS });

        server.registerTool('get_context', {
          title: 'Dompet, saldo, dan kategori',
          description: 'Tanggal hari ini, daftar dompet beserta saldonya, dan kategori milik pengguna.',
          inputSchema: z.object({}),
          annotations: { readOnlyHint: true },
        }, async () => json(await tools.getContext(db, userId)));

        return server;
      }, { onerror: (error) => console.error('[mcp] request failed:', error) });

      return handler.fetch(req);
    },
  ),
);
