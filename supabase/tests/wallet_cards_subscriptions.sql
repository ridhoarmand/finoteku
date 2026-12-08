-- Wallet type/colour columns and subscriptions (record_subscription, RLS).
-- Needs migrations/20261208000100_subscription_day_of_month.sql applied (day_of_month).
-- Run against a dev/local DB as postgres: psql -v ON_ERROR_STOP=1 -f wallet_cards_subscriptions.sql
-- Everything is rolled back.
BEGIN;

INSERT INTO auth.users (id, email) VALUES
  ('eeeeeeee-0000-0000-0000-000000000000', 'sub-test@example.com'),
  ('ffffffff-0000-0000-0000-000000000000', 'sub-other@example.com') ON CONFLICT DO NOTHING;
INSERT INTO public.users (id, email) VALUES
  ('eeeeeeee-0000-0000-0000-000000000000', 'sub-test@example.com'),
  ('ffffffff-0000-0000-0000-000000000000', 'sub-other@example.com') ON CONFLICT DO NOTHING;

-- the bot inserts wallets without the new columns: still works, type defaults to cash
INSERT INTO public.wallets (id, user_id, name, balance) VALUES
  ('e1000000-0000-0000-0000-000000000000', 'eeeeeeee-0000-0000-0000-000000000000', 'BCA', 1000),
  ('f1000000-0000-0000-0000-000000000000', 'ffffffff-0000-0000-0000-000000000000', 'Other', 0);
INSERT INTO public.categories (id, user_id, name, type) VALUES
  ('ec000000-0000-0000-0000-000000000000', 'eeeeeeee-0000-0000-0000-000000000000', 'Hiburan', 'expense');
DO $$ BEGIN
  IF (SELECT type FROM public.wallets WHERE id = 'e1000000-0000-0000-0000-000000000000') <> 'cash' THEN
    RAISE EXCEPTION 'type should default to cash';
  END IF;
END $$;

DO $$ BEGIN
  UPDATE public.wallets SET color = 'blue' WHERE id = 'e1000000-0000-0000-0000-000000000000';
  RAISE EXCEPTION 'a colour that is not #RRGGBB was accepted';
EXCEPTION WHEN check_violation THEN RAISE NOTICE 'ok: colour checked';
END $$;

INSERT INTO public.subscriptions (id, user_id, name, amount, wallet_id, category_id, next_date, day_of_month) VALUES
  ('e5000000-0000-0000-0000-000000000000', 'eeeeeeee-0000-0000-0000-000000000000', 'Netflix', 54000,
   'e1000000-0000-0000-0000-000000000000', 'ec000000-0000-0000-0000-000000000000', '2027-01-31', 31),
  ('e6000000-0000-0000-0000-000000000000', 'eeeeeeee-0000-0000-0000-000000000000', 'Admin', 2500,
   'e1000000-0000-0000-0000-000000000000', 'ec000000-0000-0000-0000-000000000000', '2027-01-30', 30);

-- act as the user
SET LOCAL ROLE authenticated;
SET LOCAL request.jwt.claims = '{"sub": "eeeeeeee-0000-0000-0000-000000000000", "role": "authenticated"}';

DO $$
DECLARE v_next date;
BEGIN
  v_next := public.record_subscription('e5000000-0000-0000-0000-000000000000');
  IF v_next <> '2027-02-28' THEN RAISE EXCEPTION 'next date %', v_next; END IF;
  IF (SELECT balance FROM public.wallets WHERE id = 'e1000000-0000-0000-0000-000000000000') <> 1000 - 54000 THEN
    RAISE EXCEPTION 'the recorded expense did not reach the balance';
  END IF;
  v_next := public.record_subscription('e5000000-0000-0000-0000-000000000000', true);
  IF (SELECT count(*) FROM public.transactions WHERE notes = 'Netflix') <> 1 THEN
    RAISE EXCEPTION 'skip must not record';
  END IF;
  -- end of month stays at the end: Jan 31 -> Feb 28 -> Mar 31 (not Mar 28)
  IF (SELECT next_date FROM public.subscriptions WHERE id = 'e5000000-0000-0000-0000-000000000000') <> '2027-03-31' THEN
    RAISE EXCEPTION 'end of month drifted';
  END IF;
  -- the 30th: Jan 30 -> Feb 28 -> Mar 30
  PERFORM public.record_subscription('e6000000-0000-0000-0000-000000000000', true);
  v_next := public.record_subscription('e6000000-0000-0000-0000-000000000000', true);
  IF v_next <> '2027-03-30' THEN RAISE EXCEPTION 'the 30th became %', v_next; END IF;
  RAISE NOTICE 'ok: record, skip, day of month';
END $$;

-- someone else's wallet cannot be attached to a subscription
DO $$ BEGIN
  INSERT INTO public.subscriptions (user_id, name, amount, wallet_id, next_date)
  VALUES ('eeeeeeee-0000-0000-0000-000000000000', 'Sneaky', 1, 'f1000000-0000-0000-0000-000000000000', '2027-01-01');
  RAISE EXCEPTION 'a foreign wallet was accepted';
EXCEPTION WHEN insufficient_privilege THEN RAISE NOTICE 'ok: foreign wallet refused';
END $$;

ROLLBACK;
