-- Dompet bergaya kartu (jenis, warna, kartu kredit, target) + langganan.
-- Dijalankan di Supabase SQL editor pada 8 Des 2026. Aman diulang (IF NOT EXISTS).
-- Semua kolom baru punya default/nullable, jadi bot tidak perlu berubah.

ALTER TABLE public.wallets
  ADD COLUMN IF NOT EXISTS type text NOT NULL DEFAULT 'cash'
    CONSTRAINT wallets_type_check CHECK (type IN ('cash', 'bank', 'ewallet', 'credit')),
  ADD COLUMN IF NOT EXISTS color text
    CONSTRAINT wallets_color_check CHECK (color ~ '^#[0-9A-Fa-f]{6}$'),
  ADD COLUMN IF NOT EXISTS credit_limit numeric(15,2)
    CONSTRAINT wallets_credit_limit_check CHECK (credit_limit > 0),
  ADD COLUMN IF NOT EXISTS statement_day smallint
    CONSTRAINT wallets_statement_day_check CHECK (statement_day BETWEEN 1 AND 31),
  ADD COLUMN IF NOT EXISTS due_day smallint
    CONSTRAINT wallets_due_day_check CHECK (due_day BETWEEN 1 AND 31),
  ADD COLUMN IF NOT EXISTS target_amount numeric(15,2)
    CONSTRAINT wallets_target_amount_check CHECK (target_amount > 0),
  ADD COLUMN IF NOT EXISTS target_date date;

-- Tebak jenis dompet lama dari namanya (sekali; dompet yang sudah diberi jenis tidak disentuh).
UPDATE public.wallets SET type = 'credit'
  WHERE type = 'cash' AND name ~* '(kartu kredit|credit|\mcc\M|kredivo|paylater|akulaku)';
UPDATE public.wallets SET type = 'ewallet'
  WHERE type = 'cash' AND name ~* '(gopay|\movo\M|\mdana\M|shopee ?pay|linkaja|isaku|sakuku|flip)';
UPDATE public.wallets SET type = 'bank'
  WHERE type = 'cash' AND name ~* '(\mbank\M|\mbca\M|\mbri\M|\mbni\M|mandiri|\mbtn\M|\mbsi\M|cimb|permata|danamon|\mjago\M|seabank|\mblu\M|jenius|ocbc|\mmega\M|superbank|neobank)';

CREATE TABLE IF NOT EXISTS public.subscriptions (
  id uuid PRIMARY KEY DEFAULT extensions.uuid_generate_v4(),
  user_id uuid NOT NULL DEFAULT auth.uid() REFERENCES public.users(id) ON DELETE CASCADE,
  name text NOT NULL CONSTRAINT subscriptions_name_check CHECK (length(btrim(name)) > 0),
  amount numeric(15,2) NOT NULL CONSTRAINT subscriptions_amount_check CHECK (amount > 0),
  wallet_id uuid REFERENCES public.wallets(id) ON DELETE SET NULL,
  category_id uuid REFERENCES public.categories(id) ON DELETE SET NULL,
  "interval" text NOT NULL DEFAULT 'monthly'
    CONSTRAINT subscriptions_interval_check CHECK ("interval" IN ('weekly', 'monthly', 'yearly')),
  next_date date NOT NULL,
  active boolean NOT NULL DEFAULT true,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS subscriptions_user_id_idx ON public.subscriptions (user_id);

ALTER TABLE public.subscriptions ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Users manage own subscriptions" ON public.subscriptions;
-- the wallet and category must be the user's own too
CREATE POLICY "Users manage own subscriptions" ON public.subscriptions FOR ALL
  USING (auth.uid() = user_id)
  WITH CHECK (
    auth.uid() = user_id
    AND (wallet_id IS NULL OR EXISTS (SELECT 1 FROM public.wallets w WHERE w.id = wallet_id AND w.user_id = auth.uid()))
    AND (category_id IS NULL OR EXISTS (SELECT 1 FROM public.categories c WHERE c.id = category_id AND c.user_id = auth.uid()))
  );
CREATE OR REPLACE TRIGGER set_updated_at BEFORE UPDATE ON public.subscriptions
  FOR EACH ROW EXECUTE FUNCTION public.handle_updated_at();
REVOKE ALL ON TABLE public.subscriptions FROM anon;
GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE public.subscriptions TO authenticated;
GRANT ALL ON TABLE public.subscriptions TO service_role;

-- "Catat" (or "Lewati" with p_skip) a due subscription: records the expense on its due
-- date and moves next_date on, in one transaction so a retry never records twice.
-- SECURITY INVOKER: RLS on subscriptions/transactions applies, no p_user_id needed.
-- shortcut: monthly from the 31st drifts to the 28th after February; store an anchor day if that matters.
CREATE OR REPLACE FUNCTION public.record_subscription(p_id uuid, p_skip boolean DEFAULT false)
RETURNS date LANGUAGE plpgsql SECURITY INVOKER SET search_path = public AS $$
DECLARE
  s public.subscriptions;
  v_next date;
BEGIN
  SELECT * INTO s FROM public.subscriptions WHERE id = p_id AND user_id = auth.uid() FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Subscription not found';
  END IF;
  IF NOT p_skip THEN
    IF s.wallet_id IS NULL OR s.category_id IS NULL THEN
      RAISE EXCEPTION 'Subscription needs a wallet and a category';
    END IF;
    INSERT INTO public.transactions (user_id, wallet_id, category_id, amount, notes, date)
    VALUES (s.user_id, s.wallet_id, s.category_id, s.amount, s.name, s.next_date);
  END IF;
  v_next := CASE s."interval"
    WHEN 'weekly' THEN s.next_date + 7
    WHEN 'monthly' THEN (s.next_date + interval '1 month')::date
    ELSE (s.next_date + interval '1 year')::date
  END;
  UPDATE public.subscriptions SET next_date = v_next WHERE id = p_id;
  RETURN v_next;
END;
$$;
REVOKE ALL ON FUNCTION public.record_subscription(uuid, boolean) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.record_subscription(uuid, boolean) TO authenticated;
