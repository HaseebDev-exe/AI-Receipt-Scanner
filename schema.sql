-- Schema definition for Module 5: Receipt Scanner

-- 1. Receipt Scans Table
create table if not exists public.receipt_scans (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade default auth.uid(),
  image_url text not null,
  status text not null default 'pending' check (status in ('pending', 'confirmed', 'failed')),
  created_at timestamptz not null default timezone('utc'::text, now())
);

-- Enable RLS on receipt scans
alter table public.receipt_scans enable row level security;

-- Drop existing policies if any
drop policy if exists "Users can manage their own receipt scans" on public.receipt_scans;

-- Create policy for user access
create policy "Users can manage their own receipt scans"
  on public.receipt_scans for all
  to authenticated
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

-- Create index on user_id and created_at
create index if not exists receipt_scans_user_id_created_at_idx on public.receipt_scans (user_id, created_at desc);


-- 2. Receipt Scan Items Table
create table if not exists public.receipt_scan_items (
  id uuid primary key default gen_random_uuid(),
  scan_id uuid not null references public.receipt_scans(id) on delete cascade,
  raw_text text not null,
  matched_catalog_item_id uuid references public.catalog_items(id) on delete set null,
  suggested_name text not null,
  category text not null default 'Other',
  quantity numeric not null default 1 check (quantity >= 0),
  unit text not null default 'pcs',
  confidence numeric not null default 0.8
);

-- Enable RLS on receipt scan items
alter table public.receipt_scan_items enable row level security;

-- Drop existing policies if any
drop policy if exists "Users can manage scan items of their own scans" on public.receipt_scan_items;

-- Create policy for users to manage scan items of their own scans
create policy "Users can manage scan items of their own scans"
  on public.receipt_scan_items for all
  to authenticated
  using (
    exists (
      select 1 from public.receipt_scans s
      where s.id = receipt_scan_items.scan_id
      and s.user_id = auth.uid()
    )
  )
  with check (
    exists (
      select 1 from public.receipt_scans s
      where s.id = receipt_scan_items.scan_id
      and s.user_id = auth.uid()
    )
  );

-- Create index on scan_id
create index if not exists receipt_scan_items_scan_id_idx on public.receipt_scan_items (scan_id);

-- 3. Grant table permissions
grant select, insert, update, delete on table public.receipt_scans to authenticated;
grant select, insert, update, delete on table public.receipt_scan_items to authenticated;

-- 4. Storage Bucket Setup (Guidelines)
-- Note: Create a storage bucket named 'receipts' in your Supabase dashboard.
-- Configure it to be private and set policies to restrict access based on user folder:
-- Policy: "Allow users to manage their own folder"
-- Allowed operations: SELECT, INSERT, UPDATE, DELETE
-- Target: 'receipts' bucket
-- Expression for SELECT/INSERT/UPDATE/DELETE: (role() = 'authenticated'::text) AND ((storage.foldername(name))[1] = (auth.uid())::text)
