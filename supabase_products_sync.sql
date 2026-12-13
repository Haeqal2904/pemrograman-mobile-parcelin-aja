-- ============================================================================
-- PARSELIN SUPABASE DATABASE SYNC: SEMUA 50 PRODUK LENGKAP + FIX PERMISSION
-- Jalankan seluruh script ini di Supabase Dashboard -> SQL Editor -> Run
-- ============================================================================

-- 1. Pastikan Tabel Produk (products) Ada
CREATE TABLE IF NOT EXISTS public.products (
    id TEXT PRIMARY KEY,
    code TEXT,
    name TEXT NOT NULL,
    price NUMERIC NOT NULL DEFAULT 0,
    cost_price NUMERIC NOT NULL DEFAULT 0,
    category TEXT DEFAULT 'Barang bundling',
    catalog_category TEXT DEFAULT 'Seserahan',
    description TEXT DEFAULT '',
    stock INTEGER NOT NULL DEFAULT 0,
    sold_count INTEGER NOT NULL DEFAULT 0,
    image_url TEXT,
    is_hidden BOOLEAN DEFAULT FALSE,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- Pastikan semua kolom tersedia jika tabel products sudah dibuat sebelumnya
ALTER TABLE public.products ADD COLUMN IF NOT EXISTS code TEXT;
ALTER TABLE public.products ADD COLUMN IF NOT EXISTS cost_price NUMERIC NOT NULL DEFAULT 0;
ALTER TABLE public.products ADD COLUMN IF NOT EXISTS category TEXT DEFAULT 'Barang bundling';
ALTER TABLE public.products ADD COLUMN IF NOT EXISTS catalog_category TEXT DEFAULT 'Seserahan';
ALTER TABLE public.products ADD COLUMN IF NOT EXISTS description TEXT DEFAULT '';
ALTER TABLE public.products ADD COLUMN IF NOT EXISTS stock INTEGER NOT NULL DEFAULT 0;
ALTER TABLE public.products ADD COLUMN IF NOT EXISTS sold_count INTEGER NOT NULL DEFAULT 0;
ALTER TABLE public.products ADD COLUMN IF NOT EXISTS image_url TEXT;
ALTER TABLE public.products ADD COLUMN IF NOT EXISTS is_hidden BOOLEAN DEFAULT FALSE;
ALTER TABLE public.products ADD COLUMN IF NOT EXISTS created_at TIMESTAMPTZ DEFAULT NOW();
ALTER TABLE public.products ADD COLUMN IF NOT EXISTS updated_at TIMESTAMPTZ DEFAULT NOW();

-- 2. Pastikan Tabel Riwayat Mutasi Stok (stock_logs) Ada
CREATE TABLE IF NOT EXISTS public.stock_logs (
    id TEXT PRIMARY KEY,
    product_id TEXT,
    product_name TEXT NOT NULL,
    type TEXT NOT NULL, -- 'MASUK' atau 'KELUAR'
    quantity INTEGER NOT NULL,
    previous_stock INTEGER NOT NULL,
    new_stock INTEGER NOT NULL,
    note TEXT,
    created_at TIMESTAMPTZ DEFAULT NOW()
);

-- 3. Perbaiki Hak Akses (Mengatasi Error 42501 permission denied for table products)
GRANT USAGE ON SCHEMA public TO anon, authenticated, service_role;
GRANT ALL ON TABLE public.products TO anon, authenticated, service_role;
GRANT ALL ON TABLE public.stock_logs TO anon, authenticated, service_role;
GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA public TO anon, authenticated, service_role;

DO $$
BEGIN
    IF to_regclass('public.orders') IS NOT NULL THEN
        EXECUTE 'GRANT ALL ON TABLE public.orders TO anon, authenticated, service_role';
    END IF;
    IF to_regclass('public.order_items') IS NOT NULL THEN
        EXECUTE 'GRANT ALL ON TABLE public.order_items TO anon, authenticated, service_role';
    END IF;
    IF to_regclass('public.profiles') IS NOT NULL THEN
        EXECUTE 'GRANT ALL ON TABLE public.profiles TO anon, authenticated, service_role';
    END IF;
END $$;

-- 4. Aktifkan Row Level Security (RLS) dengan Policy Akses Penuh
ALTER TABLE public.products ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.stock_logs ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Allow all on products" ON public.products;
CREATE POLICY "Allow all on products" ON public.products
    FOR ALL USING (true) WITH CHECK (true);

DROP POLICY IF EXISTS "Allow all on stock_logs" ON public.stock_logs;
CREATE POLICY "Allow all on stock_logs" ON public.stock_logs
    FOR ALL USING (true) WITH CHECK (true);

-- 5. Masukkan / Update SEMUA 50 Produk (11 Produk Lama + 39 Produk Baru Per Kategori)
--    Otomatis kompatibel baik kolom `id` bertipe TEXT, UUID, maupun BIGINT/SERIAL.
DO $$
DECLARE
    id_type TEXT;
    seq_name TEXT;
    has_default BOOLEAN;
    next_id BIGINT;
    rec RECORD;
BEGIN
    SELECT
        data_type,
        (column_default IS NOT NULL OR is_identity = 'YES')
    INTO id_type, has_default
    FROM information_schema.columns
    WHERE table_schema = 'public'
      AND table_name = 'products'
      AND column_name = 'id';

    CREATE TEMP TABLE IF NOT EXISTS _seed_products (
        id TEXT,
        code TEXT,
        name TEXT,
        price NUMERIC,
        cost_price NUMERIC,
        category TEXT,
        catalog_category TEXT,
        description TEXT,
        stock INTEGER,
        sold_count INTEGER,
        image_url TEXT
    ) ON COMMIT DROP;

    TRUNCATE _seed_products;

    INSERT INTO _seed_products (id, code, name, price, cost_price, category, catalog_category, description, stock, sold_count, image_url)
    VALUES
        -- 1. BARANG BUNDLING AWAL (TETAP DIPERTAHANKAN)
        ('bnd_1', 'BND-001', 'Seserahan Pernikahan Aesthetic', 150000, 110000, 'Barang bundling', 'Seserahan', 'Rangkaian seserahan pernikahan tema aesthetic modern', 25, 88, 'assets/promo/promoseserahan.png'),
        ('bnd_2', 'BND-002', 'Hampers Pernikahan Premium', 350000, 260000, 'Barang bundling', 'Hampers', 'Hampers pernikahan elegan untuk keluarga & kerabat', 18, 45, 'assets/ikon/ikonhampers.png'),
        ('bnd_3', 'BND-003', 'Seserahan Alat Sholat', 230000, 172000, 'Barang bundling', 'Seserahan', 'Set seserahan alat sholat elegan siap hantaran', 39, 70, 'assets/barang/alatsholat.png'),
        ('bnd_4', 'BND-004', 'Kotak Cincin Mewah & Mahar', 500000, 380000, 'Barang bundling', 'Mahar', 'Bundling kotak cincin mewah dan wadah mahar serasi', 7, 30, 'assets/ikon/ikonkotakcincin.png'),
        ('bnd_5', 'BND-005', 'Souvenir Pernikahan Eksklusif', 180000, 130000, 'Barang bundling', 'Souvenir', 'Souvenir eksklusif kemasan cantik untuk tamu VIP', 50, 110, 'assets/ikon/ikonsouvenir.png'),

        -- 2. SESERAHAN (LENGKAP)
        ('ses_1', 'SES-001', 'Seserahan Sepatu dan Tas', 370000, 260000, 'Barang bundling', 'Seserahan', 'Hantaran eksklusif sepatu dan tas pesta', 16, 34, 'assets/ikon/ikonseserahan.png'),
        ('ses_2', 'SES-002', 'Paket Perlengkapan Sholat', 320000, 225000, 'Barang bundling', 'Seserahan', 'Mukena, sajadah, Al-Qur''an, dan tasbih', 24, 52, 'assets/barang/seserahan_sholat.png'),
        ('ses_3', 'SES-003', 'Paket Skincare dan Makeup', 450000, 315000, 'Barang bundling', 'Seserahan', 'Rangkaian skincare wajah & perlengkapan makeup pilihan', 20, 64, 'assets/barang/seserahan_skincare.png'),
        ('ses_4', 'SES-004', 'Paket Tas, Sepatu & Sandal', 580000, 410000, 'Barang bundling', 'Seserahan', 'Paket lengkap tas, sepatu pesta, dan sandal cantik', 14, 38, 'assets/barang/seserahan_tas_sepatu.png'),
        ('ses_5', 'SES-005', 'Paket Pakaian dan Lingerie', 490000, 345000, 'Barang bundling', 'Seserahan', 'Set pakaian formal, busana harian, dan lingerie elegan', 15, 29, 'assets/barang/seserahan_pakaian.png'),
        ('ses_6', 'SES-006', 'Paket Perlengkapan Mandi & Tubuh', 285000, 200000, 'Barang bundling', 'Seserahan', 'Sabun, body lotion, lulur, dan perlengkapan mandi premium', 28, 47, 'assets/barang/seserahan_mandi.png'),
        ('ses_7', 'SES-007', 'Paket Kue, Buah & Makanan Tradisional', 340000, 240000, 'Barang bundling', 'Seserahan', 'Aneka kue hantaran, buah segar, dan makanan tradisional', 18, 41, 'assets/barang/seserahan_kue_buah.png'),
        ('ses_8', 'SES-008', 'Seserahan Paket Basic (5 Item)', 750000, 540000, 'Barang bundling', 'Seserahan', 'Pilihan ukuran paket Basic berisi 5 item seserahan', 12, 33, 'assets/barang/seserahan_paket_lengkap.png'),
        ('ses_9', 'SES-009', 'Seserahan Paket Premium (7 Item)', 1150000, 820000, 'Barang bundling', 'Seserahan', 'Pilihan ukuran paket Premium berisi 7 item seserahan', 10, 26, 'assets/barang/seserahan_paket_lengkap.png'),
        ('ses_10', 'SES-010', 'Seserahan Paket Exclusive (9 Item)', 1650000, 1180000, 'Barang bundling', 'Seserahan', 'Pilihan ukuran paket Exclusive berisi 9 item seserahan mewah', 8, 19, 'assets/barang/seserahan_paket_lengkap.png'),

        -- 3. HAMPERS (LENGKAP)
        ('hmp_1', 'HMP-001', 'Hampers Bunga Segar', 230000, 160000, 'Barang bundling', 'Hampers', 'Rangkaian hampers dengan buket bunga segar pilihan', 22, 44, 'assets/barang/bungasegar.png'),
        ('hmp_2', 'HMP-002', 'Hampers Perawatan Diri', 140000, 98000, 'Barang bundling', 'Hampers', 'Set hampers bodycare harian yang lembut & harum', 30, 58, 'assets/barang/bodylotion.png'),
        ('hmp_3', 'HMP-003', 'Hampers Makanan', 245000, 170000, 'Barang bundling', 'Hampers', 'Kue kering, cokelat premium, teh, dan kopi pilihan', 35, 72, 'assets/barang/hampers_makanan.png'),
        ('hmp_4', 'HMP-004', 'Hampers Perawatan & Aromaterapi', 275000, 192000, 'Barang bundling', 'Hampers', 'Lilin aromaterapi, sabun artisan, dan parfum eksklusif', 26, 49, 'assets/barang/hampers_aromaterapi.png'),
        ('hmp_5', 'HMP-005', 'Hampers Orang Tua / Mertua', 420000, 295000, 'Barang bundling', 'Hampers', 'Bingkisan istimewa & elegan khusus orang tua / mertua', 16, 31, 'assets/barang/hampers_ortu.png'),
        ('hmp_6', 'HMP-006', 'Hampers Bridesmaid & Groomsmen', 195000, 135000, 'Barang bundling', 'Hampers', 'Hadiah spesial untuk bridesmaid dan groomsmen', 40, 85, 'assets/barang/hampers_bridesmaid.png'),
        ('hmp_7', 'HMP-007', 'Hampers Anniversary & Pasca Nikah', 360000, 252000, 'Barang bundling', 'Hampers', 'Kado romantis untuk anniversary atau hadiah pasca pernikahan', 18, 27, 'assets/barang/hampers_anniversary.png'),

        -- 4. MAHAR (LENGKAP)
        ('mhr_1', 'MHR-001', 'Mahar Akrilik Premium', 450000, 315000, 'Barang bundling', 'Mahar', 'Wadah mahar akrilik transparan dengan dekorasi bunga', 15, 42, 'assets/ikon/ikonmahar.png'),
        ('mhr_2', 'MHR-002', 'Mahar Seperangkat Alat Sholat', 320000, 224000, 'Barang bundling', 'Mahar', 'Mahar seperangkat alat sholat berhias elegan', 20, 55, 'assets/barang/alatsholat.png'),
        ('mhr_3', 'MHR-003', 'Mahar Uang Dekorasi', 380000, 265000, 'Barang bundling', 'Mahar', 'Frame uang, dekorasi uang tunai bentuk bunga / kipas', 18, 61, 'assets/barang/mahar_uang.png'),
        ('mhr_4', 'MHR-004', 'Mahar Logam Mulia / Emas', 490000, 345000, 'Barang bundling', 'Mahar', 'Kotak mahar eksklusif untuk logam mulia & perhiasan', 12, 36, 'assets/barang/mahar_emas.png'),
        ('mhr_5', 'MHR-005', 'Mahar Alat Sholat Eksklusif', 350000, 245000, 'Barang bundling', 'Mahar', 'Dekorasi mahar alat sholat lengkap dalam baki hias', 16, 39, 'assets/barang/seserahan_sholat.png'),
        ('mhr_6', 'MHR-006', 'Mahar Al-Qur''an dengan Hiasan', 310000, 215000, 'Barang bundling', 'Mahar', 'Al-Qur''an cantik dengan hiasan bunga & kotak pelindung', 22, 48, 'assets/barang/mahar_alquran.png'),
        ('mhr_7', 'MHR-007', 'Custom Mahar Sesuai Request', 420000, 290000, 'Barang bundling', 'Mahar', 'Custom tulisan nama pasangan, tanggal akad & warna tema', 14, 53, 'assets/barang/mahar_custom.png'),

        -- 5. KOTAK CINCIN (LENGKAP)
        ('kcn_1', 'KCN-001', 'Kotak Cincin Kayu Rustic', 125000, 85000, 'Barang satuan', 'Kotak Cincin', 'Kotak cincin kayu alami gaya rustic estetik', 32, 68, 'assets/ikon/ikonkotakcincin.png'),
        ('kcn_2', 'KCN-002', 'Set Cincin & Kotak Beludru', 3000000, 2250000, 'Barang bundling', 'Kotak Cincin', 'Paket cincin pernikahan lengkap dengan kotak beludru', 8, 18, 'assets/barang/cincin.png'),
        ('kcn_3', 'KCN-003', 'Kotak Cincin Akad Nikah', 145000, 98000, 'Barang satuan', 'Kotak Cincin', 'Wadah cincin akad nikah untuk satu atau sepasang cincin', 36, 74, 'assets/barang/kotak_cincin_akad.png'),
        ('kcn_4', 'KCN-004', 'Kotak Cincin Tunangan / Lamaran', 135000, 92000, 'Barang satuan', 'Kotak Cincin', 'Desain manis khusus momen tunangan dan lamaran', 30, 62, 'assets/barang/kotak_cincin_lamaran.png'),
        ('kcn_5', 'KCN-005', 'Kotak Cincin Beludru, Kayu & Akrilik', 165000, 112000, 'Barang satuan', 'Kotak Cincin', 'Pilihan bahan premium beludru, kayu, atau akrilik bening', 25, 51, 'assets/barang/kotak_cincin_akad.png'),
        ('kcn_6', 'KCN-006', 'Kotak Cincin Engraving Nama & Inisial', 190000, 128000, 'Barang satuan', 'Kotak Cincin', 'Kotak cincin custom ukiran nama & inisial (engraving)', 20, 59, 'assets/barang/kotak_cincin_engraving.png'),
        ('kcn_7', 'KCN-007', 'Bantal Cincin (Ring Pillow)', 115000, 78000, 'Barang satuan', 'Kotak Cincin', 'Bantal cincin pita satin elegan untuk pembawa cincin', 28, 43, 'assets/barang/bantal_cincin.png'),

        -- 6. SOUVENIR (LENGKAP)
        ('svn_1', 'SVN-001', 'Souvenir Mini Skincare Set', 110000, 76000, 'Barang satuan', 'Souvenir', 'Paket souvenir mini skincare praktis & bermanfaat', 45, 80, 'assets/barang/facialwash.png'),
        ('svn_2', 'SVN-002', 'Souvenir Praktis (Tote Bag / Mug / Ganci)', 18000, 12000, 'Barang satuan', 'Souvenir', 'Pilihan tote bag, mug estetik, atau gantungan kunci', 250, 420, 'assets/barang/souvenir_praktis.png'),
        ('svn_3', 'SVN-003', 'Souvenir Makanan (Kue / Madu / Cokelat)', 22000, 15000, 'Barang satuan', 'Souvenir', 'Toples kue mini, madu murni, atau cokelat kemasan manis', 200, 350, 'assets/barang/souvenir_makanan.png'),
        ('svn_4', 'SVN-004', 'Souvenir Tanaman (Kaktus Mini / Sukulen)', 25000, 17000, 'Barang satuan', 'Souvenir', 'Tanaman kaktus mini atau sukulen segar dengan pot mini', 150, 290, 'assets/barang/souvenir_tanaman.png'),
        ('svn_5', 'SVN-005', 'Souvenir Custom Nama & Tanggal', 20000, 13500, 'Barang satuan', 'Souvenir', 'Stiker, pouch, atau sabun custom nama pengantin & tanggal', 300, 510, 'assets/barang/souvenir_custom.png'),
        ('svn_6', 'SVN-006', 'Paket Bundling Souvenir (50 pcs)', 750000, 525000, 'Barang bundling', 'Souvenir', 'Paket bundling hemat souvenir pernikahan isi 50 pcs', 20, 46, 'assets/barang/souvenir_bundling.png'),
        ('svn_7', 'SVN-007', 'Paket Bundling Souvenir (100 pcs)', 1400000, 980000, 'Barang bundling', 'Souvenir', 'Paket bundling hemat souvenir pernikahan isi 100 pcs', 15, 38, 'assets/barang/souvenir_bundling.png'),
        ('svn_8', 'SVN-008', 'Paket Bundling Souvenir (200 pcs)', 2600000, 1820000, 'Barang bundling', 'Souvenir', 'Paket bundling hemat souvenir pernikahan isi 200 pcs', 10, 24, 'assets/barang/souvenir_bundling.png'),

        -- 7. BARANG SATUAN AWAL (TETAP DIPERTAHANKAN)
        ('stn_1', 'STN-001', 'Facial wash', 110000, 80000, 'Barang satuan', 'Barang', 'Pembersih wajah lembut untuk isi seserahan / hampers', 45, 95, 'assets/barang/facialwash.png'),
        ('stn_2', 'STN-002', 'Body lotion', 140000, 100000, 'Barang satuan', 'Barang', 'Body lotion wangi lembut untuk perawatan tubuh', 30, 60, 'assets/barang/bodylotion.png'),
        ('stn_3', 'STN-003', 'Alat sholat', 230000, 172000, 'Barang satuan', 'Barang', 'Perlengkapan sholat satuan kualitas premium', 39, 70, 'assets/barang/alatsholat.png'),
        ('stn_4', 'STN-004', 'Cincin', 3000000, 2400000, 'Barang satuan', 'Barang', 'Sepasang cincin pernikahan elegan berkualitas tinggi', 12, 25, 'assets/barang/cincin.png'),
        ('stn_5', 'STN-005', 'Bunga segar', 230000, 160000, 'Barang satuan', 'Barang', 'Buket bunga segar untuk pelengkap hantaran', 20, 54, 'assets/barang/bungasegar.png'),
        ('stn_6', 'STN-006', 'Kotak Cincin Mewah', 85000, 50000, 'Barang satuan', 'Kotak Cincin', 'Kotak cincin beludru elegan untuk acara spesial', 4, 120, 'assets/ikon/ikonkotakcincin.png');

    IF id_type IN ('text', 'character varying') THEN
        INSERT INTO public.products (id, code, name, price, cost_price, category, catalog_category, description, stock, sold_count, image_url)
        SELECT id, code, name, price, cost_price, category, catalog_category, description, stock, sold_count, image_url
        FROM _seed_products
        ON CONFLICT (id) DO UPDATE SET
            code = EXCLUDED.code,
            name = EXCLUDED.name,
            price = EXCLUDED.price,
            cost_price = EXCLUDED.cost_price,
            category = EXCLUDED.category,
            catalog_category = EXCLUDED.catalog_category,
            description = EXCLUDED.description,
            image_url = EXCLUDED.image_url,
            updated_at = NOW();
    ELSE
        -- Tabel menggunakan id int8 (bigint) / integer / uuid
        -- Sinkronkan sequence auto-increment agar tidak bentrok dengan ID 1, 2, 3 yang sudah ada
        IF id_type IN ('bigint', 'integer', 'smallint') THEN
            seq_name := pg_get_serial_sequence('public.products', 'id');
            IF seq_name IS NOT NULL THEN
                EXECUTE format(
                    'SELECT setval(%L, COALESCE((SELECT MAX(id) FROM public.products), 0) + 1, false)',
                    seq_name
                );
            END IF;
        END IF;

        FOR rec IN SELECT * FROM _seed_products LOOP
            UPDATE public.products
            SET
                code = rec.code,
                name = rec.name,
                price = rec.price,
                cost_price = rec.cost_price,
                category = rec.category,
                catalog_category = rec.catalog_category,
                description = rec.description,
                image_url = rec.image_url,
                updated_at = NOW()
            WHERE code = rec.code OR LOWER(TRIM(name)) = LOWER(TRIM(rec.name));

            IF NOT FOUND THEN
                IF has_default THEN
                    INSERT INTO public.products (code, name, price, cost_price, category, catalog_category, description, stock, sold_count, image_url)
                    VALUES (rec.code, rec.name, rec.price, rec.cost_price, rec.category, rec.catalog_category, rec.description, rec.stock, rec.sold_count, rec.image_url);
                ELSE
                    EXECUTE 'SELECT COALESCE(MAX(id), 0) + 1 FROM public.products' INTO next_id;
                    EXECUTE 'INSERT INTO public.products (id, code, name, price, cost_price, category, catalog_category, description, stock, sold_count, image_url) VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11)'
                    USING next_id, rec.code, rec.name, rec.price, rec.cost_price, rec.category, rec.catalog_category, rec.description, rec.stock, rec.sold_count, rec.image_url;
                END IF;
            END IF;
        END LOOP;
    END IF;
END $$;

-- 6. Muat ulang schema cache PostgREST Supabase agar perubahan langsung aktif
NOTIFY pgrst, 'reload schema';

-- 7. Cek hasil akhir: tampilkan jumlah produk per kategori
SELECT catalog_category, COUNT(*) AS total_produk
FROM public.products
GROUP BY catalog_category
ORDER BY catalog_category;
