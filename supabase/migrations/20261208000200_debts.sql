-- Utang-piutang: tiap orang adalah dompet berjenis 'debt'. Saldo plus = dia berutang ke aku,
-- minus = aku berutang ke dia. Uang yang berpindah dicatat sebagai transfer, jadi tidak masuk
-- pemasukan/pengeluaran dan saldonya diurus trigger transfer yang sudah ada.
-- Dijalankan di Supabase SQL editor pada 8 Des 2026, setelah 20261208000000.

ALTER TABLE public.wallets DROP CONSTRAINT IF EXISTS wallets_type_check;
ALTER TABLE public.wallets
  ADD CONSTRAINT wallets_type_check CHECK (type IN ('cash', 'bank', 'ewallet', 'credit', 'debt')),
  ADD COLUMN IF NOT EXISTS due_date date; -- utang-piutang: jatuh tempo (opsional)

-- Uang antara dompetku dan seseorang. p_out = uang keluar dari dompetku (aku meminjamkan, atau
-- aku membayar utang); selain itu uang masuk (aku meminjam, atau dia membayar).
-- create_wallet_transfer tidak dipakai karena menolak sumber yang saldonya kurang, dan saldo
-- seseorang wajar 0 atau minus.
-- p_from_transaction: transaksi lama (kategori Utang/Piutang) yang diganti oleh transfer ini,
-- dihapus dalam transaksi yang sama sehingga saldo dompetku tidak berubah.
CREATE OR REPLACE FUNCTION public.record_debt(
  p_person uuid,
  p_wallet uuid,
  p_amount numeric,
  p_out boolean,
  p_date date DEFAULT CURRENT_DATE,
  p_notes text DEFAULT NULL,
  p_from_transaction uuid DEFAULT NULL
) RETURNS uuid LANGUAGE plpgsql SECURITY INVOKER SET search_path = public AS $$
DECLARE
  v_id uuid;
BEGIN
  IF p_amount IS NULL OR p_amount <= 0 THEN
    RAISE EXCEPTION 'Amount must be greater than 0';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM wallets WHERE id = p_person AND user_id = auth.uid() AND type = 'debt') THEN
    RAISE EXCEPTION 'Person not found';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM wallets WHERE id = p_wallet AND user_id = auth.uid() AND type <> 'debt') THEN
    RAISE EXCEPTION 'Wallet not found';
  END IF;
  IF p_from_transaction IS NOT NULL THEN
    DELETE FROM transactions WHERE id = p_from_transaction AND user_id = auth.uid();
    IF NOT FOUND THEN
      RAISE EXCEPTION 'Transaction not found';
    END IF;
  END IF;
  INSERT INTO transfers (user_id, from_wallet_id, to_wallet_id, amount, notes, date)
  VALUES (
    auth.uid(),
    CASE WHEN p_out THEN p_wallet ELSE p_person END,
    CASE WHEN p_out THEN p_person ELSE p_wallet END,
    p_amount, nullif(btrim(p_notes), ''), coalesce(p_date, CURRENT_DATE)
  ) RETURNING id INTO v_id;
  RETURN v_id;
END;
$$;
REVOKE ALL ON FUNCTION public.record_debt(uuid, uuid, numeric, boolean, date, text, uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.record_debt(uuid, uuid, numeric, boolean, date, text, uuid) TO authenticated;
