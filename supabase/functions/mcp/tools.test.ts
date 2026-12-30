// The MCP tools against an in-memory Supabase fake. Run: bun test supabase/functions/mcp
import { beforeEach, expect, test } from 'bun:test';
import * as tools from './tools.ts';

type Row = Record<string, any>;
const ME = 'u1';
const PAGE = 1000; // PostgREST never returns more rows than this per request
const TODAY = new Intl.DateTimeFormat('en-CA', { timeZone: 'Asia/Jakarta' }).format(new Date());

let db: Record<string, Row[]>;
let rpcCalls: Array<{ fn: string; args: Row }>;
let failInsert = false;
let failBalances = false;
let failRecent = false;

function ledger(): Row[] {
  const wallet = (id: string) => db.wallets.find((w) => w.id === id)?.name;
  return [
    ...db.transactions.map((t) => {
      const c = db.categories.find((c) => c.id === t.category_id)!;
      return {
        ...t, entry_id: t.id, kind: 'transaction', wallet_name: wallet(t.wallet_id), category_name: c.name, category_type: c.type,
        category_parent: db.categories.find((p) => p.id === c.parent_id)?.name ?? null, counterpart_wallet_id: null,
      };
    }),
    ...db.transfers.flatMap((t) => [
      { ...t, entry_id: t.id, kind: 'transfer_out', wallet_id: t.from, wallet_name: wallet(t.from), counterpart_wallet_id: t.to },
      { ...t, entry_id: t.id, kind: 'transfer_in', wallet_id: t.to, wallet_name: wallet(t.to), counterpart_wallet_id: t.from },
    ]),
  ];
}

const like = (pattern: string) =>
  new RegExp(`^${pattern.replace(/\\([%_\\])|([%_])|[.*+?^${}()|[\]]/g, (m, esc, wild) => esc ? (esc === '\\' ? '\\\\' : esc) : wild === '%' ? '.*' : wild === '_' ? '.' : `\\${m}`)}$`, 'i');

function query(table: string) {
  const filters: Array<(r: Row) => boolean> = [];
  const orders: Array<[string, boolean]> = [];
  let op = 'select', payload: any = null, from = 0, count = PAGE, checksRecent = false;
  const run = () => {
    if (failRecent && checksRecent) return { data: null, error: { message: 'down' } };
    if (op === 'insert') {
      if (failInsert) return { data: null, error: { message: 'insert failed' } };
      db[table].push(...payload.map((r: Row) => ({ created_at: new Date().toISOString(), ...r })));
      for (const t of payload) {
        const sign = db.categories.find((c) => c.id === t.category_id)!.type === 'income' ? 1 : -1;
        db.wallets.find((w) => w.id === t.wallet_id)!.balance += sign * t.amount;
        if (failBalances) db.wallets = null as never;
      }
      return { data: null, error: null };
    }
    if (table === 'wallets' && !db.wallets) return { data: null, error: { message: 'down' } };
    const all = table === 'ledger_entries' ? ledger() : db[table] ?? [];
    const hit = all.filter((r) => filters.every((f) => f(r)));
    if (op === 'delete') db[table] = all.filter((r) => !hit.includes(r));
    if (op === 'update') hit.forEach((r) => Object.assign(r, payload));
    hit.sort((a, b) => {
      for (const [k, asc] of orders) if (a[k] !== b[k]) return (a[k] < b[k] ? -1 : 1) * (asc ? 1 : -1);
      return 0;
    });
    const data = hit.slice(from, from + Math.min(count, PAGE)).map((r) =>
      table === 'categories' ? { ...r, parent: db.categories.find((p) => p.id === r.parent_id) ?? null } : r
    );
    return { data, error: null };
  };
  const b: Row = {
    select: () => b,
    eq: (k: string, v: unknown) => (filters.push((r) => r[k] === v), b),
    neq: (k: string, v: unknown) => (filters.push((r) => r[k] !== v), b),
    gte: (k: string, v: string) => (checksRecent ||= k === 'created_at', filters.push((r) => r[k] >= v), b),
    lte: (k: string, v: string) => (filters.push((r) => r[k] <= v), b),
    not: (k: string, _op: string, v: unknown) => (filters.push((r) => r[k] !== v), b),
    in: (k: string, v: unknown[]) => (filters.push((r) => v.includes(r[k])), b),
    ilike: (k: string, v: string) => (filters.push((r) => like(v).test(r[k] ?? '')), b),
    order: (k: string, o?: { ascending: boolean }) => (orders.push([k, o?.ascending ?? true]), b),
    limit: (n: number) => ((count = n), b),
    range: (a: number, z: number) => ((from = a), (count = z - a + 1), b),
    insert: (p: Row[]) => ((op = 'insert'), (payload = p), b),
    update: (p: Row) => ((op = 'update'), (payload = p), b),
    delete: () => ((op = 'delete'), b),
    single: () => Promise.resolve({ data: run().data?.[0] ?? null, error: null }),
    then: (res: (v: unknown) => unknown) => Promise.resolve(run()).then(res),
  };
  return b;
}

const sb = {
  from: query,
  rpc: (fn: string, args: Row) => {
    rpcCalls.push({ fn, args });
    if (fn === 'create_wallet_transfer') {
      db.transfers.push({ id: 'tr-new', user_id: ME, from: args.p_from_wallet_id, to: args.p_to_wallet_id, amount: args.p_amount, date: args.p_date, notes: args.p_notes,
        from_wallet_id: args.p_from_wallet_id, to_wallet_id: args.p_to_wallet_id, created_at: new Date().toISOString() });
      return Promise.resolve({ data: 'tr-new', error: null });
    }
    if (fn === 'get_budget_progress') {
      return Promise.resolve({
        data: [
          { budget_id: 'b0', category_id: null, amount: '1000000.00', spent: '250000.00' },
          { budget_id: 'b1', category_id: 'makan', amount: '200000.00', spent: '250000.00' },
          { budget_id: null, category_id: 'lain-x', amount: null, spent: '5000.00' },
        ],
        error: null,
      });
    }
    return Promise.resolve({ data: null, error: null });
  },
} as never;

const tx = (id: string, o: Row = {}): Row => ({ id, user_id: ME, wallet_id: 'cash', category_id: 'kopi', amount: 10000, date: '2026-12-01', notes: 'kopi susu', ...o });
/** What a client does: show the preview, and once the user agrees send the same thing with its code. */
async function record(items: tools.RecordItem[], allow_duplicate = false): Promise<Row> {
  const { confirm_code } = await tools.recordTransactions(sb, ME, items) as Row;
  return tools.recordTransactions(sb, ME, items, { allow_duplicate, confirm_code });
}
async function move(item: tools.TransferItem): Promise<Row> {
  const { confirm_code } = await tools.recordTransfer(sb, ME, item) as Row;
  return tools.recordTransfer(sb, ME, { ...item, confirm_code });
}
const balance = (id: string) => db.wallets.find((w) => w.id === id)!.balance;

beforeEach(() => {
  failInsert = failBalances = failRecent = false;
  rpcCalls = [];
  const cat = (id: string, name: string, type: string, parent_id: string | null = null) => ({ id, name, type, parent_id, user_id: ME, is_hidden: false });
  db = {
    users: [{ id: ME, timezone: 'Asia/Jakarta' }],
    wallets: [
      { id: 'bca', name: 'BCA', balance: 500000, type: 'bank', user_id: ME },
      { id: 'cash', name: 'Tunai', balance: 100000, type: 'cash', user_id: ME },
      { id: 'gopay', name: 'GoPay', balance: 50000, type: 'ewallet', user_id: ME },
      { id: 'budi', name: 'Budi', balance: -20000, type: 'debt', user_id: ME },
    ],
    categories: [
      cat('makan', 'Makan', 'expense'), cat('kopi', 'Kopi', 'expense', 'makan'), cat('rumah', 'Rumah', 'expense'),
      cat('makan-lain', 'Lainnya', 'expense', 'makan'), cat('rumah-lain', 'Lainnya', 'expense', 'rumah'),
      cat('gaji', 'Gaji', 'income'), cat('lain-in', 'Lainnya', 'income'),
    ],
    transactions: [], transfers: [], agent_training: [],
  };
});

test('records every item in one go and reports ids and new balances', async () => {
  const r = await record([
    { type: 'expense', amount: 15000, category: 'kopi', wallet: 'go pay', notes: 'kopi susu' },
    { type: 'income', amount: 5000000, category: 'Gaji', wallet: 'BCA', date: '2026-12-25' },
  ]);
  expect(db.transactions).toMatchObject([
    { user_id: ME, amount: 15000, category_id: 'kopi', wallet_id: 'gopay', date: TODAY, notes: 'kopi susu' },
    { user_id: ME, amount: 5000000, category_id: 'gaji', wallet_id: 'bca', date: '2026-12-25', notes: null },
  ]);
  expect(r.saved.map((s: Row) => s.id)).toEqual(db.transactions.map((t) => t.id));
  expect(r.saved[0]).toMatchObject({ wallet: 'GoPay', category: 'Kopi', type: 'expense', amount: 15000 });
  expect(r.balances).toEqual({ GoPay: 35000, BCA: 5500000 });
});

test('no wallet named → the cash wallet', async () => {
  await record([{ type: 'expense', amount: 1000, category: 'Kopi' }]);
  expect(db.transactions[0].wallet_id).toBe('cash');
});

test('one bad item saves nothing, and every problem is reported with the valid names', async () => {
  const run = record([
    { type: 'expense', amount: 1000, category: 'Kopi' },
    { type: 'expense', amount: 2000, category: 'Bensin' },
    { type: 'expense', amount: 3000, category: 'Kopi', wallet: 'Mandiri' },
  ]);
  await expect(run).rejects.toThrow(/Tidak ada yang disimpan[^]*#2[^]*Bensin[^]*Makan > Kopi[^]*#3[^]*Mandiri[^]*GoPay/);
  expect(db.transactions).toEqual([]);
});

test('a name that only resembles a wallet, or a person in utang-piutang, is not guessed', async () => {
  for (const wallet of ['dana darurat bca', 'Budi']) {
    await expect(record([{ type: 'expense', amount: 1, category: 'Kopi', wallet }])).rejects.toThrow('tidak dikenal');
  }
});

test('an alias that fits two wallets asks which one; the exact name still works', async () => {
  db.wallets.push({ id: 'bca2', name: 'BCA Tabungan', balance: 0, type: 'bank', user_id: ME });
  await expect(record([{ type: 'expense', amount: 1, category: 'Kopi', wallet: 'mbca' }])).rejects.toThrow('lebih dari satu');
  await record([{ type: 'expense', amount: 1, category: 'Kopi', wallet: 'bca' }]);
  expect(db.transactions[0].wallet_id).toBe('bca');
});

test('a category name used under two parents needs the parent', async () => {
  await expect(record([{ type: 'expense', amount: 1, category: 'Lainnya' }])).rejects.toThrow('Rumah > Lainnya');
  await record([{ type: 'expense', amount: 1, category: 'rumah > lainnya' }, { type: 'income', amount: 1, category: 'Lainnya' }]);
  expect(db.transactions.map((t) => t.category_id)).toEqual(['rumah-lain', 'lain-in']);
});

test('a failed insert is an error, but a failed balance read after saving is not', async () => {
  failInsert = true;
  await expect(record([{ type: 'expense', amount: 1, category: 'Kopi' }])).rejects.toThrow('insert failed');
  failInsert = false;
  failBalances = true; // an error here would make the client record it twice
  const r = await record([{ type: 'expense', amount: 1, category: 'Kopi' }]);
  expect(r.saved).toHaveLength(1);
  expect(r.balances).toBeNull();
});

test('transfer goes through the RPC, between two different wallets', async () => {
  const r = await move({ from_wallet: 'bca', to_wallet: 'gopay', amount: 100000 });
  expect(rpcCalls).toMatchObject([{ fn: 'create_wallet_transfer', args: { p_user_id: ME, p_from_wallet_id: 'bca', p_to_wallet_id: 'gopay', p_amount: 100000, p_date: TODAY } }]);
  expect(r.saved).toMatchObject({ id: 'tr-new', from_wallet: 'BCA', to_wallet: 'GoPay' });
  await expect(move({ from_wallet: 'bca', to_wallet: 'BCA', amount: 1 })).rejects.toThrow('berbeda');
});

test('list: newest first, a transfer once, and says when there is more', async () => {
  db.transactions = [tx('a', { date: '2026-12-01' }), tx('b', { date: '2026-12-03', notes: '50% off' }), tx('x', { user_id: 'u2', date: '2026-12-09' })];
  db.transfers = [{ id: 't', user_id: ME, from: 'bca', to: 'gopay', amount: 5, date: '2026-12-02', notes: null }];
  const all = await tools.listTransactions(sb, ME, {});
  expect(all.entries.map((e) => e.id)).toEqual(['b', 't', 'a']);
  expect(all.entries[1]).toMatchObject({ type: 'transfer', from_wallet: 'BCA', to_wallet: 'GoPay' });
  expect(all.more).toBe(false);
  expect(await tools.listTransactions(sb, ME, { limit: 1 })).toMatchObject({ entries: [{ id: 'b' }], more: true });
  expect((await tools.listTransactions(sb, ME, { wallet: 'gopay' })).entries).toMatchObject([{ id: 't', from_wallet: 'BCA', to_wallet: 'GoPay' }]);
  expect((await tools.listTransactions(sb, ME, { category: 'Makan' })).entries.map((e) => e.id)).toEqual(['b', 'a']); // the parent includes its children
  expect((await tools.listTransactions(sb, ME, { search: '0% O' })).entries.map((e) => e.id)).toEqual(['b']);
  expect((await tools.listTransactions(sb, ME, { search: '%' })).entries.map((e) => e.id)).toEqual(['b']);
  expect((await tools.listTransactions(sb, ME, { start: '2026-12-02', end: '2026-12-02' })).entries.map((e) => e.id)).toEqual(['t']);
});

test('summary adds up more than one page and leaves transfers out', async () => {
  db.transactions = Array.from({ length: 2300 }, (_, i) => tx(`t${i}`, { amount: 0.1 }));
  db.transactions.push(tx('g', { category_id: 'gaji', amount: 1000 }), tx('old', { date: '2026-11-30', amount: 999 }));
  db.transfers = [{ id: 't', user_id: ME, from: 'bca', to: 'gopay', amount: 5, date: '2026-12-02', notes: null }];
  expect(await tools.getSummary(sb, ME, { start: '2026-12-01', end: '2026-12-31' })).toEqual({
    start: '2026-12-01', end: '2026-12-31', income: 1000, expense: 230, net: 770,
    by_category: [
      { type: 'income', category: 'Gaji', total: 1000, count: 1 },
      { type: 'expense', category: 'Makan > Kopi', total: 230, count: 2300 },
    ],
  });
  await expect(tools.getSummary(sb, ME, { start: '2026-12-31', end: '2026-12-01' })).rejects.toThrow('start');
});

test('budgets: named, with what is left, without unbudgeted categories', async () => {
  const r = await tools.getBudgets(sb, ME);
  expect(rpcCalls[0].args).toEqual({ p_month: `${TODAY.slice(0, 7)}-01` });
  expect(r.budgets).toEqual([
    { category: 'Semua pengeluaran', amount: 1000000, spent: 250000, remaining: 750000 },
    { category: 'Makan', amount: 200000, spent: 250000, remaining: -50000 },
  ]);
});

test('update changes only what was given', async () => {
  db.transactions = [tx('a')];
  const r = await tools.updateTransaction(sb, ME, { id: 'a', amount: 12000, wallet: 'gopay' });
  expect(db.transactions[0]).toMatchObject({ amount: 12000, wallet_id: 'gopay', category_id: 'kopi', date: '2026-12-01', notes: 'kopi susu' });
  expect(r.before).toMatchObject({ amount: 10000, wallet: 'Tunai' });
  expect(r.after).toMatchObject({ amount: 12000, wallet: 'GoPay' });
  expect(Object.keys(r.balances!)).toEqual(['Tunai', 'GoPay']);
});

test('update: category keeps the type unless told; type alone is refused', async () => {
  db.transactions = [tx('a')];
  await expect(tools.updateTransaction(sb, ME, { id: 'a', category: 'Gaji' })).rejects.toThrow('tidak dikenal');
  await tools.updateTransaction(sb, ME, { id: 'a', type: 'income', category: 'Gaji' });
  expect(db.transactions[0].category_id).toBe('gaji');
  await expect(tools.updateTransaction(sb, ME, { id: 'a', type: 'expense' })).rejects.toThrow('category');
  await expect(tools.updateTransaction(sb, ME, { id: 'a' })).rejects.toThrow('diubah');
});

test("someone else's entry, a transfer and a debt entry cannot be updated", async () => {
  db.transactions = [tx('x', { user_id: 'u2' }), tx('d', { wallet_id: 'budi' })];
  db.transfers = [{ id: 't', user_id: ME, from: 'bca', to: 'gopay', amount: 5, date: '2026-12-02', notes: null }];
  await expect(tools.updateTransaction(sb, ME, { id: 'x', amount: 1 })).rejects.toThrow('tidak ditemukan');
  await expect(tools.updateTransaction(sb, ME, { id: 't', amount: 1 })).rejects.toThrow('Transfer');
  await expect(tools.updateTransaction(sb, ME, { id: 'd', amount: 1 })).rejects.toThrow('utang-piutang');
  expect(db.transactions.map((t) => t.amount)).toEqual([10000, 10000]);
});

test('delete removes a transaction or a transfer, never a debt entry or someone else\'s', async () => {
  db.transactions = [tx('a'), tx('b'), tx('x', { user_id: 'u2' })];
  db.transfers = [
    { id: 't', user_id: ME, from: 'bca', to: 'gopay', amount: 5, date: '2026-12-02', notes: null },
    { id: 'd', user_id: ME, from: 'bca', to: 'budi', amount: 5, date: '2026-12-02', notes: null },
  ];
  expect((await tools.deleteTransaction(sb, ME, 'a')).deleted).toMatchObject({ id: 'a', amount: 10000 });
  expect(db.transactions.map((t) => t.id)).toEqual(['b', 'x']);
  await tools.deleteTransaction(sb, ME, 't');
  expect(rpcCalls).toEqual([{ fn: 'delete_wallet_transfer', args: { p_user_id: ME, p_transfer_id: 't' } }]);
  await expect(tools.deleteTransaction(sb, ME, 'd')).rejects.toThrow('utang-piutang');
  await expect(tools.deleteTransaction(sb, ME, 'x')).rejects.toThrow('tidak ditemukan');
  expect(balance('bca')).toBe(500000);
});

const past = (notes: string, category_id: string, wallet_id: string, n: number) =>
  tx(`${notes}-${category_id}-${wallet_id}-${n}`, { notes, category_id, wallet_id, created_at: `2026-12-01T00:00:${String(n).padStart(2, '0')}` });

test('context: habits come from repeated notes, the latest filing counts most, rules are passed on', async () => {
  db.transactions = [
    past('Kopi susu', 'makan', 'cash', 1), past('kopi susu 2', 'makan', 'cash', 2), // later corrected twice
    past('beli kopi susu', 'kopi', 'gopay', 3), past('kopi susu', 'kopi', 'gopay', 4),
    past('sekali saja', 'kopi', 'bca', 5),
  ];
  db.agent_training = [{ user_id: ME, training_type: 'system_instruction', instruction_text: 'Parkir selalu tunai', is_active: true }];
  const ctx = await tools.getContext(sb, ME);
  expect(ctx.habits).toEqual([{ notes: 'kopi susu', type: 'expense', category: 'Makan > Kopi', wallet: 'GoPay', times: 4 }]);
  expect(ctx.rules).toEqual(['Parkir selalu tunai']);
});

test('record: what is not named follows the habit, and the reply says so', async () => {
  db.transactions = [past('kopi susu', 'kopi', 'gopay', 1), past('kopi susu', 'kopi', 'gopay', 2)];
  const r = await record([{ type: 'expense', amount: 1000, notes: 'Kopi Susu' }]);
  expect(db.transactions[2]).toMatchObject({ category_id: 'kopi', wallet_id: 'gopay' });
  expect(r.saved[0].from_habit).toEqual(['category', 'wallet']);
});

test('record: a named category wins over the habit, but the difference is pointed out', async () => {
  db.transactions = [past('kopi susu', 'kopi', 'gopay', 1), past('kopi susu', 'kopi', 'gopay', 2)];
  const r = await record([{ type: 'expense', amount: 1000, notes: 'kopi susu', category: 'Rumah', wallet: 'BCA' }]);
  expect(db.transactions[2]).toMatchObject({ category_id: 'rumah', wallet_id: 'bca' });
  expect(r.saved[0]).toMatchObject({ from_habit: [], usual_category: 'Makan > Kopi' });
});

test('record: no category and no habit is asked, not guessed; one earlier note is no habit yet', async () => {
  db.transactions = [past('bensin', 'rumah', 'bca', 1)];
  await expect(record([{ type: 'expense', amount: 1000, notes: 'bensin' }])).rejects.toThrow('Kategori belum disebut');
  // the same words as income must not take an expense category
  db.transactions.push(past('bensin', 'rumah', 'bca', 2));
  await expect(record([{ type: 'income', amount: 1000, notes: 'bensin' }])).rejects.toThrow('Kategori belum disebut');
  expect(db.transactions).toHaveLength(2);
});

const minutesAgo = (n: number) => new Date(Date.now() - n * 60_000).toISOString();
const coffee = { type: 'expense' as const, amount: 15000, category: 'Kopi', wallet: 'GoPay', notes: 'kopi susu' };

test('duplicate: a repeated call saves nothing, names the entry, and is saved once confirmed', async () => {
  const { saved } = await record([coffee]);
  // a retry may word the note or file it a little differently
  const again = [{ ...coffee, notes: 'Beli kopi susu', category: 'Makan' }, { ...coffee, amount: 7000 }];
  await expect(record(again)).rejects.toThrow(new RegExp(`Belum ada yang disimpan[^]*#1[^]*${saved[0].id}[^]*allow_duplicate`));
  expect(db.transactions).toHaveLength(1);
  await record(again, true);
  expect(db.transactions).toHaveLength(3);
});

test('duplicate: any real difference, an older entry, or two in one message are saved', async () => {
  const row = { amount: 15000, date: TODAY, wallet_id: 'gopay' };
  db.transactions = [tx('old', { ...row, created_at: minutesAgo(11) }), tx('x', { ...row, user_id: 'u2', created_at: minutesAgo(1) })];
  await record([coffee, coffee]);
  for (const other of [{ amount: 15001 }, { wallet: 'BCA' }, { date: '2026-12-01' }, { notes: 'teh' }, { type: 'income' as const, category: 'Gaji' }]) {
    await record([{ ...coffee, ...other }]);
  }
  expect(db.transactions).toHaveLength(9);
});

test('duplicate: a transfer repeated the same way is held too, the way back is not', async () => {
  const topUp = { from_wallet: 'bca', to_wallet: 'gopay', amount: 100000 };
  await move(topUp);
  await expect(move(topUp)).rejects.toThrow(/Belum ada yang disimpan[^]*tr-new[^]*allow_duplicate/);
  await move({ from_wallet: 'gopay', to_wallet: 'bca', amount: 100000 });
  await move({ ...topUp, allow_duplicate: true });
  expect(db.transfers).toHaveLength(3);
});

test('duplicate: when the check itself fails nothing is saved', async () => {
  failRecent = true;
  await expect(record([coffee])).rejects.toThrow('Tidak ada yang disimpan');
  await expect(move({ from_wallet: 'bca', to_wallet: 'gopay', amount: 1 })).rejects.toThrow('Tidak ada yang disimpan');
  expect([...db.transactions, ...db.transfers]).toEqual([]);
});

test('confirm: the first call saves nothing and returns the details as understood', async () => {
  db.transactions = [past('parkir', 'rumah', 'bca', 1), past('parkir', 'rumah', 'bca', 2)];
  const r = await tools.recordTransactions(sb, ME, [coffee, { type: 'expense', amount: 2000, notes: 'parkir' }]) as Row;
  expect(db.transactions).toHaveLength(2);
  expect(r.saved).toBe(false);
  expect(r.preview).toMatchObject([
    { type: 'expense', amount: 15000, category: 'Kopi', wallet: 'GoPay', date: TODAY, notes: 'kopi susu' },
    { amount: 2000, category: 'Rumah', wallet: 'BCA', from_habit: ['category', 'wallet'] },
  ]);
  expect(r.preview[0].id).toBeUndefined();
});

test('confirm: anything revised after the preview is shown again, not saved', async () => {
  const { confirm_code } = await tools.recordTransactions(sb, ME, [coffee]) as Row;
  for (const change of [{ amount: 20000 }, { wallet: 'BCA' }, { category: 'Makan' }, { date: '2026-12-01' }, { notes: 'teh' }]) {
    const r = await tools.recordTransactions(sb, ME, [{ ...coffee, ...change }], { confirm_code }) as Row;
    expect(r.saved).toBe(false);
    expect(r.confirm_code).not.toBe(confirm_code);
  }
  expect(db.transactions).toEqual([]);
  await tools.recordTransactions(sb, ME, [coffee], { confirm_code });
  expect(db.transactions).toHaveLength(1);
});

test('confirm: a transfer is shown first too, and a made-up code saves nothing', async () => {
  const topUp = { from_wallet: 'bca', to_wallet: 'gopay', amount: 100000 };
  const r = await tools.recordTransfer(sb, ME, { ...topUp, confirm_code: 'ya' }) as Row;
  expect(r).toMatchObject({ saved: false, preview: { type: 'transfer', from_wallet: 'BCA', to_wallet: 'GoPay', amount: 100000, date: TODAY } });
  expect(db.transfers).toEqual([]);
});

test('confirm: the preview already warns about a likely duplicate, so the user is asked once', async () => {
  const { saved } = await record([coffee]);
  const r = await tools.recordTransactions(sb, ME, [coffee]) as Row;
  expect(r.possible_duplicates).toHaveLength(1);
  expect(r.possible_duplicates[0]).toContain(saved[0].id);
});
