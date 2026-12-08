-- Biaya rutin di tanggal tetap, termasuk "akhir bulan" (tanggal 31 = hari terakhir bulan itu).
-- Sebelumnya next_date + 1 bulan bergeser: 31 Jan -> 28 Feb -> 28 Mar. Sekarang tanggal yang
-- dipilih disimpan di day_of_month, dan tiap bulan dipotong ke jumlah hari bulan itu:
-- 31 Jan -> 28 Feb -> 31 Mar; 30 Jan -> 28 Feb -> 30 Mar.
-- Dijalankan di Supabase SQL editor pada 8 Des 2026.

ALTER TABLE public.subscriptions
  ADD COLUMN IF NOT EXISTS day_of_month smallint
    CONSTRAINT subscriptions_day_of_month_check CHECK (day_of_month BETWEEN 1 AND 31);

-- langganan lama: tanggal dari next_date-nya
UPDATE public.subscriptions SET day_of_month = extract(day FROM next_date)
  WHERE day_of_month IS NULL AND "interval" <> 'weekly';

CREATE OR REPLACE FUNCTION public.record_subscription(p_id uuid, p_skip boolean DEFAULT false)
RETURNS date LANGUAGE plpgsql SECURITY INVOKER SET search_path = public AS $$
DECLARE
  s public.subscriptions;
  v_month date; -- first day of the month it moves to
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
  IF s."interval" = 'weekly' THEN
    v_next := s.next_date + 7;
  ELSE
    v_month := (date_trunc('month', s.next_date)
      + CASE s."interval" WHEN 'monthly' THEN interval '1 month' ELSE interval '1 year' END)::date;
    v_next := v_month + least(
      coalesce(s.day_of_month, extract(day FROM s.next_date)::int),
      extract(day FROM (v_month + interval '1 month' - interval '1 day'))::int
    ) - 1;
  END IF;
  UPDATE public.subscriptions SET next_date = v_next WHERE id = p_id;
  RETURN v_next;
END;
$$;
REVOKE ALL ON FUNCTION public.record_subscription(uuid, boolean) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.record_subscription(uuid, boolean) TO authenticated;
