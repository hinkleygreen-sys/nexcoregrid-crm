-- ============================================================
-- NexCoreGrid CRM — 線上詢問表單 inquiries 資料表
-- 使用方式：Supabase Dashboard → SQL Editor → 貼上整份執行
-- 前置：先執行 supabase-schema.sql（profiles / is_admin() / set_updated_at()）
-- 權限：anon（未登入訪客）只能 INSERT，不能讀取；
--       authenticated（登入員工）可 SELECT / UPDATE；
--       admin 另外可 DELETE。
-- ============================================================

create extension if not exists pgcrypto;

create table if not exists public.inquiries (
  id uuid primary key default gen_random_uuid(),

  -- A 基本資料
  company text not null,
  country text,
  city text,
  contact_name text not null,
  email text not null,
  phone text,
  preferred_language text check (preferred_language in ('zh','ja','en')),
  form_language text check (form_language in ('zh','ja','en')),  -- 填表時介面語言

  -- B 公司與產業
  industry text,        -- ai_cloud / data_center / semiconductor / telecom / finance / energy / manufacturing / government / other
  company_size text,    -- 1-50 / 51-200 / 201-1000 / 1001-5000 / 5000+

  -- C 使用需求
  need_types text[] not null default '{}',       -- cdu / bess / gpu_cloud / data_center / green_power / other
  usage_directions text[] not null default '{}', -- ai_training / ai_inference / hpc / backup_power / peak_shaving / other
  users text,           -- 使用人數（自由填寫，例如 50、100-200）
  scale text,           -- 預估規模（電力/GPU/機櫃/儲能容量，自由填寫）
  timeline text,        -- immediate / 3m / 6m / 12m / undecided

  -- D 綠電
  green_power_status text check (green_power_status in ('have','planning','none','unsure')),
  green_power_source text,   -- solar / wind / hydro / ppa / certificate / other（可複選，逗號分隔）
  green_power_ratio text,    -- 綠電比例（自由填寫，例如 30%、目標 RE100）

  -- E 補充
  notes text,
  consent boolean not null default false check (consent = true),

  -- 內部處理
  status text not null default '新詢問'
    check (status in ('新詢問','已聯絡','洽談中','已轉客戶','已結案','無效')),
  customer_id uuid references public.customers(id) on delete set null,  -- 轉客戶後回填
  internal_note text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists inquiries_status_idx on public.inquiries (status);
create index if not exists inquiries_created_idx on public.inquiries (created_at desc);
create index if not exists inquiries_email_idx on public.inquiries (lower(email));

drop trigger if exists inquiries_set_updated_at on public.inquiries;
create trigger inquiries_set_updated_at
  before update on public.inquiries
  for each row execute function public.set_updated_at();

-- ============================================================
-- Row Level Security
-- ============================================================
alter table public.inquiries enable row level security;

-- 訪客（anon）：只能新增詢問，不能讀取/修改/刪除任何資料
drop policy if exists inquiries_anon_insert on public.inquiries;
create policy inquiries_anon_insert on public.inquiries
  for insert to anon
  with check (consent = true);

-- 登入員工：可讀取與更新（處理詢問、改狀態）
drop policy if exists inquiries_auth_select on public.inquiries;
create policy inquiries_auth_select on public.inquiries
  for select to authenticated using (true);

drop policy if exists inquiries_auth_update on public.inquiries;
create policy inquiries_auth_update on public.inquiries
  for update to authenticated using (true) with check (true);

drop policy if exists inquiries_auth_insert on public.inquiries;
create policy inquiries_auth_insert on public.inquiries
  for insert to authenticated with check (true);

-- admin：可刪除
drop policy if exists inquiries_admin_delete on public.inquiries;
create policy inquiries_admin_delete on public.inquiries
  for delete to authenticated using (public.is_admin());

-- ============================================================
-- 驗證（執行後檢查）
--   select count(*) from public.inquiries;
--   select status, count(*) from public.inquiries group by status;
-- 注意：anon insert 後前端不可 select 回讀（無 select 權限），
--       前端 insert 請勿加 .select()，以 error 是否為 null 判斷成功。
-- ============================================================
