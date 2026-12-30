/** What each MCP tool does. No npm: imports here, so `bun test` can load it. */
import type { SupabaseClient } from 'https://esm.sh/@supabase/supabase-js@2';
import type { CategoryRecord } from '../finoteku-agent/data/categories.ts';
import { createTransfer, getHistory } from '../finoteku-agent/data/transactions.ts';
import * as userData from '../finoteku-agent/data/users.ts';
import { getBalances, type WalletRecord } from '../finoteku-agent/data/wallets.ts';
import { monthRange } from '../finoteku-agent/nlu/date.ts';
import { cashWallet, findWallets, type HistoryRow } from '../finoteku-agent/nlu/match.ts';
import { FILLER, normalize, tokens } from '../finoteku-agent/nlu/text.ts';

type TxType = 'income' | 'expense';

export interface RecordItem {
  type: TxType;
  amount: number;
  category?: string;
  wallet?: string;
  date?: string;
  notes?: string;
}
export interface TransferItem {
  from_wallet: string;
  to_wallet: string;
  amount: number;
  date?: string;
  notes?: string;
  allow_duplicate?: boolean;
  confirm_code?: string;
}
export interface ListFilter {
  start?: string;
  end?: string;
  wallet?: string;
  category?: string;
  search?: string;
  limit?: number;
}
export interface TransactionChange extends Partial<RecordItem> {
  id: string;
}

/** The columns of the ledger_entries view used here. */
interface LedgerRow {
  entry_id: string;
  kind: 'transaction' | 'transfer_out' | 'transfer_in';
  wallet_id: string;
  wallet_name: string | null;
  counterpart_wallet_id: string | null;
  category_name: string;
  category_type: TxType | null;
  category_parent: string | null;
  amount: number;
  date: string;
  notes: string | null;
}

async function load(supabase: SupabaseClient, userId: string) {
  const ctx = await userData.getContext(supabase, userId);
  if (!ctx) throw new Error('Data akun gagal dimuat. Coba lagi.');
  return ctx;
}

interface Habit {
  notes: string;
  category: CategoryRecord;
  wallet: WalletRecord | null;
  times: number;
}

/** "Beli kopi susu 2" and "kopi susu" are the same thing. */
const noteKey = (notes: string) => tokens(notes).filter((w) => !FILLER.has(w) && !/^\d/.test(w)).join(' ');

/**
 * Where the user usually files the same note, from at least two earlier transactions.
 * The newest counts 1, the one before 1/2, then 1/3: two corrections outweigh a long old habit.
 */
function findHabits(history: HistoryRow[], categories: CategoryRecord[], wallets: WalletRecord[]): Habit[] {
  const groups = new Map<string, { notes: string; cats: Map<string, number>; wals: Map<string, number>; sum: number; times: number }>();
  for (const h of history) { // newest first
    const category = categories.find((c) => c.id === h.category_id);
    const notes = noteKey(h.notes ?? '');
    if (!category || !notes) continue;
    const key = `${category.type}:${notes}`;
    const g = groups.get(key) ?? { notes, cats: new Map(), wals: new Map(), sum: 0, times: 0 };
    const weight = 1 / ++g.times;
    g.sum += weight;
    g.cats.set(category.id, (g.cats.get(category.id) ?? 0) + weight);
    if (h.wallet_id) g.wals.set(h.wallet_id, (g.wals.get(h.wallet_id) ?? 0) + weight);
    groups.set(key, g);
  }
  const top = (m: Map<string, number>) => [...m].sort((a, b) => b[1] - a[1])[0];
  return [...groups.values()].filter((g) => g.times > 1).sort((a, b) => b.times - a.times).map((g) => {
    const wallet = top(g.wals);
    return {
      notes: g.notes,
      category: categories.find((c) => c.id === top(g.cats)[0])!,
      // paid from anywhere is not a habit
      wallet: wallet && wallet[1] > g.sum / 2 ? wallets.find((w) => w.id === wallet[0]) ?? null : null,
      times: g.times,
    };
  });
}

async function loadWithHabits(supabase: SupabaseClient, userId: string) {
  const [ctx, history] = await Promise.all([load(supabase, userId), getHistory(supabase, userId, 1000)]);
  return { ...ctx, habits: findHabits(history, ctx.categories, ctx.wallets) };
}

const label = (name: string, parent: string | null) => parent ? `${parent} > ${name}` : name;
const quoted = (names: string[]) => names.map((n) => `"${n}"`).join(', ') || '(belum ada)';

/** Exact name first, then a known alias ("tunai", "go pay"). Never a guess from part of the name. */
function pickWallet(name: string, wallets: WalletRecord[]): WalletRecord {
  const wanted = normalize(name);
  const exact = wallets.filter((w) => normalize(w.name) === wanted);
  const plain = normalize(wanted.replace(/[^a-z0-9 ]/g, ' '));
  const hits = exact.length ? exact : findWallets(name, wallets).filter((h) => h.raw === plain).map((h) => h.wallet as WalletRecord);
  if (hits.length === 1) return hits[0];
  throw new Error(
    hits.length
      ? `Dompet "${name}" cocok dengan lebih dari satu: ${quoted(hits.map((w) => w.name))}.`
      : `Dompet "${name}" tidak dikenal. Pilihan: ${quoted(wallets.map((w) => w.name))}.`,
  );
}

function matchCategories(name: string, categories: CategoryRecord[]): CategoryRecord[] {
  const wanted = normalize(name).replace(/ ?> ?/g, ' > ');
  return categories.filter((c) => [c.name, label(c.name, c.parent_name)].some((n) => normalize(n) === wanted));
}

function pickCategory(name: string, type: TxType, categories: CategoryRecord[]): CategoryRecord {
  const ofType = categories.filter((c) => c.type === type);
  const hits = matchCategories(name, ofType);
  if (hits.length === 1) return hits[0];
  const names = (list: CategoryRecord[]) => quoted(list.map((c) => label(c.name, c.parent_name)));
  throw new Error(
    hits.length
      ? `Kategori "${name}" ada lebih dari satu. Tulis lengkap dengan induknya: ${names(hits)}.`
      : `Kategori ${type} "${name}" tidak dikenal. Pilihan: ${names(ofType)}.`,
  );
}

/**
 * New balances of the named wallets. Null when they cannot be read: the change is already
 * saved by then, and an error would make the client send it again.
 */
async function balancesOf(supabase: SupabaseClient, userId: string, names: string[]) {
  const { data } = await getBalances(supabase, userId);
  return data && Object.fromEntries(
    [...new Set(names)].map((name) => [name, data.find((w) => w.name === name)?.balance ?? null]),
  );
}

function describe(row: LedgerRow, wallets: WalletRecord[]) {
  const base = { id: row.entry_id, date: row.date, amount: Number(row.amount), notes: row.notes };
  if (row.kind === 'transaction') {
    return { ...base, type: row.category_type, category: label(row.category_name, row.category_parent), wallet: row.wallet_name };
  }
  const other = wallets.find((w) => w.id === row.counterpart_wallet_id)?.name ?? '(utang-piutang)';
  const [from_wallet, to_wallet] = row.kind === 'transfer_out' ? [row.wallet_name, other] : [other, row.wallet_name];
  return { ...base, type: 'transfer' as const, from_wallet, to_wallet };
}

/** Names only, no ids: the model sends names back and the server matches them. */
export async function getContext(supabase: SupabaseClient, userId: string) {
  const ctx = await loadWithHabits(supabase, userId);
  return {
    today: ctx.today,
    timezone: ctx.timezone,
    wallets: ctx.wallets.map((w) => ({ name: w.name, balance: w.balance })),
    categories: ctx.categories.map((c) => ({ name: c.name, type: c.type, parent: c.parent_name })),
    rules: ctx.agentTraining.systemInstructions,
    habits: ctx.habits.slice(0, 60).map((h) => ({
      notes: h.notes,
      type: h.category.type,
      category: label(h.category.name, h.category.parent_name),
      wallet: h.wallet?.name ?? null,
      times: h.times,
    })),
  };
}

export async function listTransactions(supabase: SupabaseClient, userId: string, filter: ListFilter) {
  const ctx = await load(supabase, userId);
  const limit = filter.limit ?? 20;
  let query = supabase.from('ledger_entries').select('*').eq('user_id', userId);
  if (filter.start) query = query.gte('date', filter.start);
  if (filter.end) query = query.lte('date', filter.end);
  if (filter.search) query = query.ilike('notes', `%${filter.search.replace(/[\\%_]/g, '\\$&')}%`);
  // a transfer is two rows in the view, one per wallet: show it once
  query = filter.wallet
    ? query.eq('wallet_id', pickWallet(filter.wallet, ctx.wallets).id)
    : query.neq('kind', 'transfer_in');
  if (filter.category) {
    const own = matchCategories(filter.category, ctx.categories);
    if (!own.length) {
      throw new Error(`Kategori "${filter.category}" tidak dikenal. Pilihan: ${quoted(ctx.categories.map((c) => label(c.name, c.parent_name)))}.`);
    }
    const children = ctx.categories.filter((c) => own.some((o) => !o.parent_name && o.name === c.parent_name && o.type === c.type));
    query = query.in('category_id', [...own, ...children].map((c) => c.id));
  }
  // entry_id breaks date ties, like the app's own list
  const { data, error } = await query.order('date', { ascending: false }).order('entry_id').limit(limit + 1);
  if (error) throw new Error(error.message);
  const rows = data as LedgerRow[];
  return { entries: rows.slice(0, limit).map((r) => describe(r, ctx.wallets)), more: rows.length > limit };
}

export async function getSummary(supabase: SupabaseClient, userId: string, range: { start?: string; end?: string }) {
  const { today } = await load(supabase, userId);
  const month = monthRange(Number(today.slice(0, 4)), Number(today.slice(5, 7)));
  const start = range.start ?? month.start;
  const end = range.end ?? month.end;
  if (start > end) throw new Error('Tanggal start harus sebelum atau sama dengan end.');

  const groups = new Map<string, { type: TxType; category: string; total: number; count: number }>();
  // PostgREST caps the rows per request, so keep asking until nothing comes back
  for (let from = 0;;) {
    const { data, error } = await supabase.from('ledger_entries')
      .select('entry_id, amount, category_name, category_type, category_parent')
      .eq('user_id', userId).eq('kind', 'transaction').gte('date', start).lte('date', end)
      .order('date').order('entry_id').range(from, from + 999);
    if (error) throw new Error(error.message);
    if (!data.length) break;
    for (const row of data as LedgerRow[]) {
      const type = row.category_type!;
      const category = label(row.category_name, row.category_parent);
      const group = groups.get(`${type}:${category}`) ?? { type, category, total: 0, count: 0 };
      group.total += Number(row.amount);
      group.count++;
      groups.set(`${type}:${category}`, group);
    }
    from += data.length;
  }

  const cents = (n: number) => Math.round(n * 100) / 100;
  const list = [...groups.values()].map((g) => ({ ...g, total: cents(g.total) })).sort((a, b) => b.total - a.total);
  const sum = (type: TxType) => cents(list.filter((g) => g.type === type).reduce((s, g) => s + g.total, 0));
  const income = sum('income'), expense = sum('expense');
  return { start, end, income, expense, net: cents(income - expense), by_category: list };
}

export async function getBudgets(supabase: SupabaseClient, userId: string) {
  const { today } = await load(supabase, userId);
  const [progress, categories] = await Promise.all([
    supabase.rpc('get_budget_progress', { p_month: `${today.slice(0, 7)}-01` }),
    supabase.from('categories').select('id, name').eq('user_id', userId), // hidden ones can have a budget too
  ]);
  const error = progress.error ?? categories.error;
  if (error) throw new Error(error.message);
  const names = new Map((categories.data ?? []).map((c: { id: string; name: string }) => [c.id, c.name]));
  type Progress = { budget_id: string | null; category_id: string | null; amount: number; spent: number };
  return {
    month: today.slice(0, 7),
    budgets: (progress.data as Progress[]).filter((b) => b.budget_id).map((b) => ({
      category: b.category_id ? names.get(b.category_id) ?? '(kategori terhapus)' : 'Semua pengeluaran',
      amount: Number(b.amount),
      spent: Number(b.spent),
      remaining: Number(b.amount) - Number(b.spent),
    })),
  };
}

const DUPLICATE_MINUTES = 10;

/**
 * What was recorded just now, by anyone: a client that lost the reply sends the same call again.
 * shortcut: checked before the insert, so two calls at the very same moment both pass;
 * needs a unique key in the database if that ever happens.
 */
async function justRecorded(supabase: SupabaseClient, userId: string, table: 'transactions' | 'transfers') {
  const since = new Date(Date.now() - DUPLICATE_MINUTES * 60_000).toISOString();
  const { data, error } = await supabase.from(table).select('*').eq('user_id', userId).gte('created_at', since);
  if (error) throw new Error(`Tidak ada yang disimpan. ${error.message}`);
  return data;
}

/**
 * Ties a save to the details the user saw: any other content gives another code, so it is shown again.
 * It keeps the client from skipping the preview; whether the user really agreed is up to the client.
 */
async function confirmCode(userId: string, details: unknown): Promise<string> {
  const digest = await crypto.subtle.digest('SHA-256', new TextEncoder().encode(JSON.stringify([userId, details])));
  return [...new Uint8Array(digest)].slice(0, 6).map((b) => b.toString(16).padStart(2, '0')).join('');
}

const askFirst = <T>(preview: T, confirm_code: string, duplicates: string[]) => ({
  saved: false as const,
  preview,
  confirm_code,
  ...(duplicates.length && { possible_duplicates: duplicates }),
  next: 'BELUM DISIMPAN. Tampilkan semua rincian ini ke pengguna, lalu tunggu jawabannya. ' +
    'Kalau setuju, panggil lagi dengan isi yang sama ditambah confirm_code. ' +
    'Kalau ada koreksi, panggil lagi dengan isi yang sudah diperbaiki tanpa confirm_code, lalu tampilkan rincian barunya.' +
    (duplicates.length
      ? ' possible_duplicates sudah tercatat beberapa menit lalu: tanyakan apakah ini memang transaksi kedua, dan kalau ya sertakan juga allow_duplicate: true.'
      : ''),
});

const duplicateError = (found: string[]) =>
  new Error(
    `Belum ada yang disimpan: sama dengan yang dicatat dalam ${DUPLICATE_MINUTES} menit terakhir.\n${found.join('\n')}\n` +
      'Kalau ini pengulangan, catatan itu sudah tersimpan: jangan kirim lagi, cukup kirim yang belum tersimpan. ' +
      'Kalau mungkin memang terjadi dua kali, tanyakan ke pengguna, lalu kirim ulang dengan allow_duplicate: true.',
  );

export async function recordTransactions(
  supabase: SupabaseClient,
  userId: string,
  items: RecordItem[],
  { allow_duplicate = false, confirm_code }: { allow_duplicate?: boolean; confirm_code?: string } = {},
) {
  const [ctx, recent] = await Promise.all([
    loadWithHabits(supabase, userId),
    allow_duplicate ? [] : justRecorded(supabase, userId, 'transactions'),
  ]);
  const problems: string[] = [];
  const attempt = <T>(i: number, pick: () => T): T | undefined => {
    try {
      return pick();
    } catch (e) {
      problems.push(`#${i + 1}: ${(e as Error).message}`);
    }
  };
  const picked = items.map((item, i) => {
    const key = noteKey(item.notes ?? '');
    const habit = ctx.habits.find((h) => h.notes === key && h.category.type === item.type);
    return {
      habit,
      category: attempt(i, () => {
        if (item.category) return pickCategory(item.category, item.type, ctx.categories);
        if (habit) return habit.category;
        const names = ctx.categories.filter((c) => c.type === item.type).map((c) => label(c.name, c.parent_name));
        throw new Error(`Kategori belum disebut dan belum ada kebiasaan untuk catatan ini. Pilihan: ${quoted(names)}.`);
      }),
      wallet: attempt(i, () => {
        if (item.wallet) return pickWallet(item.wallet, ctx.wallets);
        const usual = habit?.wallet ?? cashWallet(ctx.wallets);
        if (!usual) throw new Error('Belum ada dompet. Buat dulu di aplikasi Finoteku.');
        return usual;
      }),
    };
  });
  if (problems.length) throw new Error(`Tidak ada yang disimpan.\n${problems.join('\n')}`);

  const details = items.map((item, i) => ({
    user_id: userId,
    wallet_id: picked[i].wallet!.id,
    category_id: picked[i].category!.id,
    amount: item.amount,
    date: item.date ?? ctx.today,
    notes: item.notes ?? null,
  }));
  // the category is left out: a retry may file the same thing differently
  const typeOf = (categoryId: string) => ctx.categories.find((c) => c.id === categoryId)?.type;
  const duplicates = details.flatMap((row, i) => {
    const same = recent.find((r) =>
      Number(r.amount) === row.amount && r.date === row.date && r.wallet_id === row.wallet_id &&
      noteKey(r.notes ?? '') === noteKey(row.notes ?? '') && typeOf(r.category_id) === items[i].type
    );
    return same ? [`#${i + 1}: ${row.notes ?? 'tanpa catatan'}, ${row.amount}, ${picked[i].wallet!.name}, ${row.date} (ID ${same.id})`] : [];
  });
  const shown = details.map((row, i) => ({
    from_habit: [!items[i].category && 'category', !items[i].wallet && picked[i].habit?.wallet && 'wallet'].filter(Boolean),
    ...(picked[i].habit && picked[i].habit!.category.id !== row.category_id &&
      { usual_category: label(picked[i].habit!.category.name, picked[i].habit!.category.parent_name) }),
    type: items[i].type,
    amount: row.amount,
    category: picked[i].category!.name,
    wallet: picked[i].wallet!.name,
    date: row.date,
    notes: row.notes,
  }));
  const code = await confirmCode(userId, details);
  if (confirm_code !== code) return askFirst(shown, code, duplicates);
  if (duplicates.length) throw duplicateError(duplicates);

  const rows = details.map((row) => ({ id: crypto.randomUUID(), ...row }));
  const { error } = await supabase.from('transactions').insert(rows); // one statement: all or nothing
  if (error) throw new Error(`Tidak ada yang disimpan. ${error.message}`);

  return {
    saved: rows.map((row, i) => ({ id: row.id, ...shown[i] })),
    balances: await balancesOf(supabase, userId, picked.map((p) => p.wallet!.name)),
  };
}

export async function recordTransfer(supabase: SupabaseClient, userId: string, item: TransferItem) {
  const [ctx, recent] = await Promise.all([
    load(supabase, userId),
    item.allow_duplicate ? [] : justRecorded(supabase, userId, 'transfers'),
  ]);
  const from = pickWallet(item.from_wallet, ctx.wallets);
  const to = pickWallet(item.to_wallet, ctx.wallets);
  if (from.id === to.id) throw new Error('Dompet asal dan tujuan harus berbeda.');
  const date = item.date ?? ctx.today;
  const notes = item.notes ?? '';
  const same = recent.find((r) =>
    Number(r.amount) === item.amount && r.date === date && r.from_wallet_id === from.id && r.to_wallet_id === to.id
  );
  const duplicates = same ? [`Transfer ${item.amount}, ${from.name} ke ${to.name}, ${date} (ID ${same.id})`] : [];
  const shown = { type: 'transfer', amount: item.amount, from_wallet: from.name, to_wallet: to.name, date, notes };
  const code = await confirmCode(userId, [from.id, to.id, item.amount, date, notes]);
  if (item.confirm_code !== code) return askFirst(shown, code, duplicates);
  if (duplicates.length) throw duplicateError(duplicates);
  const { data, error } = await createTransfer(supabase, userId, {
    amount: item.amount, date, notes, from_wallet_id: from.id, to_wallet_id: to.id,
    expense_category_id: null, income_category_id: null,
  });
  if (error) throw new Error(`Transfer tidak disimpan. ${error.message}`);
  return {
    saved: { id: data, ...shown },
    balances: await balancesOf(supabase, userId, [from.name, to.name]),
  };
}

/** One entry the user may change here. Debts have their own rules in the app, so they stay there. */
async function findEntry(supabase: SupabaseClient, userId: string, id: string, wallets: WalletRecord[]): Promise<LedgerRow> {
  const { data, error } = await supabase.from('ledger_entries').select('*').eq('user_id', userId).eq('entry_id', id).limit(1);
  if (error) throw new Error(error.message);
  const row = data[0] as LedgerRow | undefined;
  if (!row) throw new Error('Transaksi tidak ditemukan. Cari ID-nya dengan list_transactions.');
  const involved = [row.wallet_id, row.counterpart_wallet_id].filter(Boolean);
  if (!involved.every((w) => wallets.some((own) => own.id === w))) {
    throw new Error('Ini catatan utang-piutang. Ubah atau hapus dari aplikasi Finoteku.');
  }
  return row;
}

export async function updateTransaction(supabase: SupabaseClient, userId: string, change: TransactionChange) {
  const ctx = await load(supabase, userId);
  const row = await findEntry(supabase, userId, change.id, ctx.wallets);
  if (row.kind !== 'transaction') throw new Error('Transfer tidak bisa diubah. Hapus, lalu catat ulang dengan record_transfer.');
  if (change.type && !change.category) throw new Error('Sertakan category kalau mengubah type.');

  const wallet = change.wallet ? pickWallet(change.wallet, ctx.wallets) : null;
  const category = change.category ? pickCategory(change.category, change.type ?? row.category_type!, ctx.categories) : null;
  const values = {
    ...(change.amount !== undefined && { amount: change.amount }),
    ...(change.date !== undefined && { date: change.date }),
    ...(change.notes !== undefined && { notes: change.notes }),
    ...(wallet && { wallet_id: wallet.id }),
    ...(category && { category_id: category.id }),
  };
  if (!Object.keys(values).length) throw new Error('Tidak ada yang diubah. Sebutkan minimal satu kolom.');

  const { error } = await supabase.from('transactions').update(values).eq('id', change.id).eq('user_id', userId);
  if (error) throw new Error(`Perubahan tidak disimpan. ${error.message}`);

  const before = describe(row, ctx.wallets);
  const walletNow = wallet?.name ?? row.wallet_name;
  return {
    before,
    after: {
      ...before,
      amount: change.amount ?? before.amount,
      date: change.date ?? before.date,
      notes: change.notes ?? before.notes,
      wallet: walletNow,
      ...(category && { type: category.type, category: label(category.name, category.parent_name) }),
    },
    balances: await balancesOf(supabase, userId, [row.wallet_name!, walletNow!]),
  };
}

export async function deleteTransaction(supabase: SupabaseClient, userId: string, id: string) {
  const ctx = await load(supabase, userId);
  const row = await findEntry(supabase, userId, id, ctx.wallets);
  const { error } = row.kind === 'transaction'
    ? await supabase.from('transactions').delete().eq('id', id).eq('user_id', userId)
    : await supabase.rpc('delete_wallet_transfer', { p_user_id: userId, p_transfer_id: id });
  if (error) throw new Error(`Tidak dihapus. ${error.message}`);
  const touched = ctx.wallets.filter((w) => [row.wallet_id, row.counterpart_wallet_id].includes(w.id)).map((w) => w.name);
  return { deleted: describe(row, ctx.wallets), balances: await balancesOf(supabase, userId, touched) };
}
