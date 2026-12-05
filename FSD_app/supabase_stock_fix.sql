-- ============================================================================
-- FIX STOK CHECKOUT — jalankan di Supabase SQL Editor
-- ----------------------------------------------------------------------------
-- Masalah: riwayat transaksi masuk, tetapi stok `products` tidak berkurang.
--
-- Solusi final:
--   * Stok dipotong DI DALAM RPC `process_sale`, bukan di trigger terpisah.
--   * Header transaksi, detail, pemotongan stok, dan unit laporan harian
--     dieksekusi dalam SATU transaksi database (atomik).
--   * RPC memakai SECURITY DEFINER agar tetap bisa UPDATE products meskipun
--     RLS untuk role kasir hanya mengizinkan SELECT.
--   * Trigger stok lama dihapus agar tidak terjadi pemotongan ganda.
--
-- CATATAN: perbaikan ini berlaku untuk transaksi BERIKUTNYA. Transaksi lama
-- yang stoknya sudah terlanjur tidak terpotong tidak di-backfill otomatis
-- (bisa menyebabkan double-count). Lakukan stok opname/koreksi manual jika
-- diperlukan.
-- ============================================================================

-- 1. Tabel laporan harian (idempotent).
CREATE TABLE IF NOT EXISTS public.daily_reports (
    id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
    date DATE NOT NULL UNIQUE,
    total_revenue NUMERIC(14, 2) NOT NULL DEFAULT 0,
    total_transactions INT NOT NULL DEFAULT 0,
    total_units INT NOT NULL DEFAULT 0,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- 2. Trigger omzet & jumlah transaksi harian.
CREATE OR REPLACE FUNCTION public.fn_daily_report_on_transaction()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
    INSERT INTO public.daily_reports (date, total_revenue, total_transactions, updated_at)
    VALUES ((NEW.created_at AT TIME ZONE 'UTC')::date, NEW.total_amount, 1, now())
    ON CONFLICT (date) DO UPDATE SET
        total_revenue = public.daily_reports.total_revenue + EXCLUDED.total_revenue,
        total_transactions = public.daily_reports.total_transactions + 1,
        updated_at = now();
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_daily_report_on_transaction ON public.transactions;
CREATE TRIGGER trg_daily_report_on_transaction
AFTER INSERT ON public.transactions
FOR EACH ROW
EXECUTE FUNCTION public.fn_daily_report_on_transaction();

-- 3. HAPUS trigger stok lama. Stok sekarang dipotong di process_sale.
DROP TRIGGER IF EXISTS trg_stock_and_units_on_detail ON public.transaction_details;
DROP FUNCTION IF EXISTS public.fn_stock_and_units_on_detail();

-- 4. RPC checkout atomik + pemotongan stok.
CREATE OR REPLACE FUNCTION public.process_sale(
    p_total_amount NUMERIC,
    p_payment_method TEXT,
    p_items JSONB
)
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    v_tx_id UUID;
    v_tx_date DATE;
    v_item JSONB;
    v_pid UUID;
    v_qty INT;
    v_stock INT;
    v_total_units INT := 0;
BEGIN
    IF p_total_amount IS NULL OR p_total_amount < 0 THEN
        RAISE EXCEPTION 'Total transaksi tidak valid';
    END IF;

    IF p_items IS NULL
       OR jsonb_typeof(p_items) <> 'array'
       OR jsonb_array_length(p_items) = 0 THEN
        RAISE EXCEPTION 'Keranjang tidak boleh kosong';
    END IF;

    INSERT INTO public.transactions (total_amount, payment_method)
    VALUES (p_total_amount, p_payment_method)
    RETURNING id, (created_at AT TIME ZONE 'UTC')::date
      INTO v_tx_id, v_tx_date;

    FOR v_item IN SELECT * FROM jsonb_array_elements(p_items)
    LOOP
        IF v_item->>'product_id' IS NULL OR v_item->>'product_id' = '' THEN
            RAISE EXCEPTION 'product_id wajib diisi';
        END IF;

        v_pid := (v_item->>'product_id')::UUID;
        v_qty := COALESCE((v_item->>'quantity')::INT, 0);

        IF v_qty <= 0 THEN
            RAISE EXCEPTION 'Jumlah item harus lebih dari 0';
        END IF;

        -- Potong stok secara atomik. Jika stok kurang / produk tidak ada,
        -- UPDATE tidak menghasilkan baris dan seluruh transaksi dibatalkan.
        UPDATE public.products
           SET stock = stock - v_qty
         WHERE id = v_pid
           AND stock >= v_qty
        RETURNING stock INTO v_stock;

        IF NOT FOUND THEN
            RAISE EXCEPTION 'Stok produk % tidak mencukupi atau produk tidak ditemukan', v_pid;
        END IF;

        INSERT INTO public.transaction_details (
            transaction_id,
            product_id,
            product_name,
            quantity,
            subtotal
        ) VALUES (
            v_tx_id,
            v_pid,
            v_item->>'product_name',
            v_qty,
            (v_item->>'subtotal')::NUMERIC
        );

        v_total_units := v_total_units + v_qty;
    END LOOP;

    INSERT INTO public.daily_reports (date, total_units, updated_at)
    VALUES (v_tx_date, v_total_units, now())
    ON CONFLICT (date) DO UPDATE SET
        total_units = public.daily_reports.total_units + EXCLUDED.total_units,
        updated_at = now();

    RETURN v_tx_id;
END;
$$;

-- 5. RPC koreksi stok manual (restock/opname).
CREATE OR REPLACE FUNCTION public.decrement_stock(row_id UUID, count INT)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
    UPDATE public.products
       SET stock = GREATEST(stock - count, 0)
     WHERE id = row_id;
END;
$$;

-- 6. Hak akses RPC hanya untuk user login.
GRANT EXECUTE ON FUNCTION public.process_sale(NUMERIC, TEXT, JSONB) TO authenticated;
GRANT EXECUTE ON FUNCTION public.decrement_stock(UUID, INT) TO authenticated;

-- 7. Pastikan realtime aktif (aman dijalankan berulang).
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_publication_tables
        WHERE pubname = 'supabase_realtime'
          AND schemaname = 'public'
          AND tablename = 'products'
    ) THEN
        EXECUTE 'ALTER PUBLICATION supabase_realtime ADD TABLE public.products';
    END IF;

    IF NOT EXISTS (
        SELECT 1 FROM pg_publication_tables
        WHERE pubname = 'supabase_realtime'
          AND schemaname = 'public'
          AND tablename = 'transactions'
    ) THEN
        EXECUTE 'ALTER PUBLICATION supabase_realtime ADD TABLE public.transactions';
    END IF;

    IF NOT EXISTS (
        SELECT 1 FROM pg_publication_tables
        WHERE pubname = 'supabase_realtime'
          AND schemaname = 'public'
          AND tablename = 'transaction_details'
    ) THEN
        EXECUTE 'ALTER PUBLICATION supabase_realtime ADD TABLE public.transaction_details';
    END IF;

    IF NOT EXISTS (
        SELECT 1 FROM pg_publication_tables
        WHERE pubname = 'supabase_realtime'
          AND schemaname = 'public'
          AND tablename = 'daily_reports'
    ) THEN
        EXECUTE 'ALTER PUBLICATION supabase_realtime ADD TABLE public.daily_reports';
    END IF;
END $$;

-- 8. VERIFIKASI setelah transaksi uji:
--    SELECT id, name, stock FROM public.products ORDER BY name;
--    SELECT * FROM public.daily_reports ORDER BY date DESC LIMIT 3;
--    SELECT t.id, t.total_amount, d.product_name, d.quantity
--      FROM public.transactions t
--      JOIN public.transaction_details d ON d.transaction_id = t.id
--     ORDER BY t.created_at DESC LIMIT 10;
