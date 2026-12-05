-- SQL Script Setup Database Supabase untuk Aplikasi Retail Cerdas

-- 1. Tabel Produk (Inventory)
CREATE TABLE IF NOT EXISTS products (
    id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
    name VARCHAR(255) NOT NULL,
    category VARCHAR(100) NOT NULL,
    price DECIMAL(12, 2) NOT NULL,
    stock INT NOT NULL DEFAULT 0,
    min_stock INT NOT NULL DEFAULT 5,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL
);

-- 2. Tabel Transaksi (Penjualan)
CREATE TABLE IF NOT EXISTS transactions (
    id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
    total_amount DECIMAL(12, 2) NOT NULL,
    payment_method VARCHAR(50) DEFAULT 'Cash',
    created_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL
);

-- 3. Tabel Detail Transaksi
CREATE TABLE IF NOT EXISTS transaction_details (
    id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
    transaction_id UUID REFERENCES transactions(id) ON DELETE CASCADE,
    product_id UUID REFERENCES products(id) ON DELETE SET NULL,
    product_name VARCHAR(255) NOT NULL,
    quantity INT NOT NULL,
    subtotal DECIMAL(12, 2) NOT NULL
);

-- Data Sampel Produk Awal
INSERT INTO products (name, category, price, stock, min_stock) VALUES
('Minyak Goreng 2L', 'Sembako', 34000, 25, 5),
('Beras Premium 5kg', 'Sembako', 72000, 15, 3),
('Gula Pasir 1kg', 'Sembako', 17000, 40, 10),
('Mie Instan Goreng', 'Makanan', 3100, 120, 20),
('Kopi Saset Isi 10', 'Minuman', 15500, 8, 10),
('Susu UHT 1L', 'Minuman', 19500, 12, 5);

-- 4. Tabel Profil User (Role-Based Access Control)
CREATE TABLE IF NOT EXISTS profiles (
    id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
    email TEXT,
    role TEXT NOT NULL DEFAULT 'kasir' CHECK (role IN ('owner', 'admin', 'kasir')),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL
);
