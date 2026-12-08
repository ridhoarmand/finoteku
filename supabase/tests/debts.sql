-- Utang-piutang (record_debt): balances, converting an old transaction, refusals.
-- Needs migrations/20261208000200_debts.sql applied.
-- Run against a dev/local DB as postgres: psql -v ON_ERROR_STOP=1 -f debts.sql
-- Everything is rolled back.
BEGIN;

INSERT INTO auth.users (id, email) VALUES
  ('dddddddd-0000-0000-0000-000000000000', 'debt-test@example.com'),
  ('ffffffff-0000-0000-0000-000000000001', 'debt-other@example.com') ON CONFLICT DO NOTHING;
INSERT INTO public.users (id, email) VALUES
  ('dddddddd-0000-0000-0000-000000000000', 'debt-test@example.com'),
  ('ffffffff-0000-0000-0000-000000000001', 'debt-other@example.com') ON CONFLICT DO NOTHING;

INSERT INTO public.wallets (id, user_id, name, balance, type) VALUES
  ('d1000000-0000-0000-0000-000000000000', 'dddddddd-0000-0000-0000-000000000000', 'BCA', 1000000, 'bank'),
  ('d2000000-0000-0000-0000-000000000000', 'dddddddd-0000-0000-0000-000000000000', 'Budi', 0, 'debt'),
  ('d3000000-0000-0000-0000-000000000000', 'dddddddd-0000-0000-0000-000000000000', 'Ani', 0, 'debt'),
  ('f1000000-0000-0000-0000-000000000001', 'ffffffff-0000-0000-0000-000000000001', 'Other', 0, 'debt');
INSERT INTO public.categories (id, user_id, name, type) VALUES
  ('dc000000-0000-0000-0000-000000000000', 'dddddddd-0000-0000-0000-000000000000', 'Utang/Piutang', 'expense');
-- an old loan recorded as an expense: BCA 1.000.000 -> 900.000
INSERT INTO public.transactions (id, user_id, wallet_id, category_id, amount, notes, date) VALUES
  ('d4000000-0000-0000-0000-000000000000', 'dddddddd-0000-0000-0000-000000000000',
   'd1000000-0000-0000-0000-000000000000', 'dc000000-0000-0000-0000-000000000000', 100000, 'Budi', '2026-12-01')
  ON CONFLICT DO NOTHING;

SET LOCAL ROLE authenticated;
SET LOCAL request.jwt.claims = '{"sub": "dddddddd-0000-0000-0000-000000000000", "role": "authenticated"}';

DO $$
DECLARE
  bca numeric;
  budi numeric;
  ani numeric;
BEGIN
  -- lend Budi 200rb, he pays 50rb back; borrow 1jt from Ani (her balance 0: still allowed)
  PERFORM public.record_debt('d2000000-0000-0000-0000-000000000000', 'd1000000-0000-0000-0000-000000000000', 200000, true);
  PERFORM public.record_debt('d2000000-0000-0000-0000-000000000000', 'd1000000-0000-0000-0000-000000000000', 50000, false);
  PERFORM public.record_debt('d3000000-0000-0000-0000-000000000000', 'd1000000-0000-0000-0000-000000000000', 1000000, false);
  SELECT balance INTO bca FROM public.wallets WHERE id = 'd1000000-0000-0000-0000-000000000000';
  SELECT balance INTO budi FROM public.wallets WHERE id = 'd2000000-0000-0000-0000-000000000000';
  SELECT balance INTO ani FROM public.wallets WHERE id = 'd3000000-0000-0000-0000-000000000000';
  IF budi <> 150000 OR ani <> -1000000 OR bca <> 900000 - 200000 + 50000 + 1000000 THEN
    RAISE EXCEPTION 'balances: bca % budi % ani %', bca, budi, ani;
  END IF;
  RAISE NOTICE 'ok: lend, repay, borrow';

  -- the old expense becomes a loan to Budi: BCA unchanged, Budi +100rb, transaction gone
  PERFORM public.record_debt('d2000000-0000-0000-0000-000000000000', 'd1000000-0000-0000-0000-000000000000',
    100000, true, '2026-12-01', 'Budi', 'd4000000-0000-0000-0000-000000000000');
  IF (SELECT balance FROM public.wallets WHERE id = 'd1000000-0000-0000-0000-000000000000') <> bca
     OR (SELECT balance FROM public.wallets WHERE id = 'd2000000-0000-0000-0000-000000000000') <> 250000
     OR EXISTS (SELECT 1 FROM public.transactions WHERE notes = 'Budi') THEN
    RAISE EXCEPTION 'converting the old transaction changed the wrong balances';
  END IF;
  RAISE NOTICE 'ok: old transaction converted';
END $$;

-- someone else's person, or a person as "my wallet", is refused
DO $$ BEGIN
  PERFORM public.record_debt('f1000000-0000-0000-0000-000000000001', 'd1000000-0000-0000-0000-000000000000', 1, true);
  RAISE EXCEPTION 'a foreign person was accepted';
EXCEPTION WHEN raise_exception THEN
  IF SQLERRM <> 'Person not found' THEN RAISE; END IF;
  RAISE NOTICE 'ok: foreign person refused';
END $$;
DO $$ BEGIN
  PERFORM public.record_debt('d2000000-0000-0000-0000-000000000000', 'd3000000-0000-0000-0000-000000000000', 1, true);
  RAISE EXCEPTION 'a person was used as my wallet';
EXCEPTION WHEN raise_exception THEN
  IF SQLERRM <> 'Wallet not found' THEN RAISE; END IF;
  RAISE NOTICE 'ok: person is not a wallet';
END $$;

ROLLBACK;
