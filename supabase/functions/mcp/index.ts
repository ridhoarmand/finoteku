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
- Panggil get_context lebih dulu untuk mengetahui tanggal hari ini, dompet, saldo, kategori, aturan, dan kebiasaan pengguna. Pakai nama dompet dan kategori persis seperti di sana.
- "15rb" atau "15k" berarti 15000, "2jt" berarti 2000000. Jangan mengarang nominal: kalau tidak disebut atau tidak terbaca, tanyakan.
- Pindah uang antar dompet sendiri, termasuk top up dan tarik tunai, dicatat dengan record_transfer, bukan sebagai pengeluaran.
- Supaya pencatatan konsisten: ikuti rules (aturan tertulis pengguna) lebih dulu, lalu habits (catatan yang berulang beserta kategori dan dompet biasanya). Untuk catatan yang mirip tapi tidak sama, tiru kebiasaan yang paling dekat dan pakai gaya catatan yang sama: pendek, tanpa nominal atau nama dompet.
- Mencatat selalu dua langkah. Panggilan pertama record_transactions atau record_transfer hanya mengembalikan preview dan confirm_code, belum menyimpan. Tampilkan preview itu ke pengguna (jenis, nominal, kategori, dompet, tanggal, catatan) dan tanyakan apakah sudah sesuai. Panggil lagi dengan isi yang sama ditambah confirm_code HANYA setelah pengguna menjawab setuju di pesan berikutnya. Kalau pengguna mengoreksi, kirim isi yang sudah diperbaiki tanpa confirm_code, lalu tampilkan preview barunya. Jangan bilang sudah tercatat sebelum hasilnya berisi ID.
- Kalau dompet tidak disebut, kosongkan wallet: server memakai dompet yang biasa dipakai untuk catatan itu, atau dompet tunai. Selalu beri tahu pengguna dompet dan kategori yang dipakai.
- Kalau preview berisi usual_category, beri tahu pengguna bahwa biasanya catatan itu masuk ke kategori tersebut dan tawarkan untuk mengubahnya.
- Kalau pencatatan gagal tanpa jawaban yang jelas, cek list_transactions sebelum mencoba lagi. Server menahan catatan yang sama persis dengan yang baru dicatat; pakai allow_duplicate hanya setelah pengguna memastikan itu memang transaksi kedua.
- Minta persetujuan pengguna sebelum menghapus.`;

const date = z.iso.date().describe('Tanggal, YYYY-MM-DD');
const amount = z.number().positive().max(9_999_999_999_999).describe('Nominal rupiah, selalu positif, misalnya 15000');
const type = z.enum(['income', 'expense']).describe('income = pemasukan, expense = pengeluaran');
const wallet = z.string().min(1).max(100).describe('Nama dompet dari get_context');
const category = z.string().min(1).max(200).describe('Nama kategori dari get_context, atau "Induk > Kategori" kalau namanya dipakai dua kali');
const notes = z.string().max(500).describe('Catatan singkat, misalnya "kopi susu"');
const allowDuplicate = z.boolean().optional()
  .describe('Isi true hanya setelah pengguna memastikan ini transaksi kedua, bukan pengulangan');
const confirmCode = z.string().max(50).optional()
  .describe('confirm_code dari preview. Isi hanya setelah pengguna melihat rinciannya dan setuju. Tanpa ini tidak ada yang disimpan');
const id = z.uuid().describe('ID dari hasil record_transactions, record_transfer, atau list_transactions');

const READ = { readOnlyHint: true, openWorldHint: false };
const ADD = { readOnlyHint: false, destructiveHint: false, openWorldHint: false };
const CHANGE = { readOnlyHint: false, destructiveHint: true, openWorldHint: false };

const json = (data: unknown) => ({ content: [{ type: 'text' as const, text: JSON.stringify(data) }] });

Deno.serve(
  pipeline(
    [withOAuthProtectedResource(), withSupabase({ auth: 'user' })],
    (req, { supabase, userClaims }) => {
      const db = supabase as unknown as SupabaseClient;
      const userId = userClaims!.id; // auth: 'user' never gets here without one

      const handler = createMcpHandler(() => {
        const server = new McpServer({ name: 'finoteku', version: '0.5.0' }, { instructions: INSTRUCTIONS });

        server.registerTool('get_context', {
          title: 'Dompet, saldo, kategori, dan kebiasaan',
          description: 'Tanggal hari ini, dompet beserta saldonya, kategori, aturan tertulis pengguna, dan kebiasaan dari catatan yang berulang.',
          inputSchema: z.object({}),
          annotations: READ,
        }, async () => json(await tools.getContext(db, userId)));

        server.registerTool('list_transactions', {
          title: 'Riwayat transaksi',
          description: 'Transaksi dan transfer terbaru lebih dulu, beserta ID-nya. "more": true berarti masih ada yang lain.',
          inputSchema: z.object({
            start: date.optional(),
            end: date.optional(),
            wallet: wallet.optional(),
            category: category.optional(),
            search: z.string().min(1).max(100).optional().describe('Kata yang dicari di catatan'),
            limit: z.number().int().min(1).max(100).optional().describe('Jumlah baris, bawaan 20'),
          }),
          annotations: READ,
        }, async (input) => json(await tools.listTransactions(db, userId, input)));

        server.registerTool('get_summary', {
          title: 'Ringkasan pemasukan dan pengeluaran',
          description: 'Total pemasukan, pengeluaran, dan per kategori untuk satu rentang. Tanpa tanggal: bulan ini. Transfer tidak dihitung.',
          inputSchema: z.object({ start: date.optional(), end: date.optional() }),
          annotations: READ,
        }, async (input) => json(await tools.getSummary(db, userId, input)));

        server.registerTool('get_budgets', {
          title: 'Anggaran bulan ini',
          description: 'Anggaran bulan ini, yang sudah terpakai, dan sisanya. Sisa negatif berarti lewat anggaran.',
          inputSchema: z.object({}),
          annotations: READ,
        }, async () => json(await tools.getBudgets(db, userId)));

        server.registerTool('record_transactions', {
          title: 'Catat pemasukan atau pengeluaran',
          description:
            'Mencatat satu atau beberapa transaksi sekaligus, dalam dua langkah: tanpa confirm_code hanya menampilkan rincian untuk disetujui pengguna, dengan confirm_code baru disimpan. Kategori dan dompet yang dikosongkan diisi dari kebiasaan pengguna untuk catatan yang sama. Kalau ada satu yang salah, tidak ada yang disimpan.',
          inputSchema: z.object({
            items: z.array(z.object({
              type,
              amount,
              category: category.optional(),
              wallet: wallet.optional(),
              date: date.optional(),
              notes: notes.optional(),
            })).min(1).max(50),
            confirm_code: confirmCode,
            allow_duplicate: allowDuplicate,
          }),
          annotations: ADD,
        }, async (input) => json(await tools.recordTransactions(db, userId, input.items, input)));

        server.registerTool('record_transfer', {
          title: 'Catat pindah uang antar dompet',
          description: 'Mencatat perpindahan uang antar dompet milik pengguna di catatan Finoteku. Tidak memindahkan uang sungguhan. Tanpa confirm_code hanya menampilkan rincian untuk disetujui pengguna.',
          inputSchema: z.object({
            from_wallet: wallet,
            to_wallet: wallet,
            amount,
            date: date.optional(),
            notes: notes.optional(),
            confirm_code: confirmCode,
            allow_duplicate: allowDuplicate,
          }),
          annotations: ADD,
        }, async (input) => json(await tools.recordTransfer(db, userId, input)));

        server.registerTool('update_transaction', {
          title: 'Ubah transaksi',
          description: 'Mengubah kolom yang diisi saja pada satu transaksi. Tidak untuk transfer.',
          inputSchema: z.object({
            id,
            type: type.optional(),
            amount: amount.optional(),
            category: category.optional(),
            wallet: wallet.optional(),
            date: date.optional(),
            notes: notes.optional(),
          }),
          annotations: CHANGE,
        }, async (input) => json(await tools.updateTransaction(db, userId, input)));

        server.registerTool('delete_transaction', {
          title: 'Hapus transaksi atau transfer',
          description: 'Menghapus satu transaksi atau transfer secara permanen. Saldo dompet ikut dikembalikan.',
          inputSchema: z.object({ id }),
          annotations: CHANGE,
        }, async ({ id }) => json(await tools.deleteTransaction(db, userId, id)));

        return server;
      }, { onerror: (error) => console.error('[mcp] request failed:', error) });

      return handler.fetch(req);
    },
  ),
);
