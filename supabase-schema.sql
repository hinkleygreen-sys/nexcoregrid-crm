-- ============================================================
-- NexCoreGrid CRM — Supabase 資料庫結構
-- 使用方式：Supabase Dashboard → SQL Editor → 貼上整份執行
-- 內容：profiles / customers / applications / activity_log
--       RLS（僅登入者可存取，admin/member 角色）
--       customers.email 部分唯一索引（可留空、填寫不可重複）
-- ============================================================

create extension if not exists pgcrypto;

-- ---------- 共用：updated_at 自動更新 ----------
create or replace function public.set_updated_at()
returns trigger language plpgsql as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

-- ---------- profiles：登入使用者與角色 ----------
create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  display_name text,
  role text not null default 'member' check (role in ('admin','member')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- 新使用者註冊時自動建立 profile（預設 member；admin 需手動升級，見檔尾）
create or replace function public.handle_new_user()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  insert into public.profiles (id, display_name)
  values (new.id, coalesce(new.raw_user_meta_data->>'display_name', split_part(new.email,'@',1)))
  on conflict (id) do nothing;
  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- 判斷目前使用者是否為 admin（供 RLS 使用，避免遞迴）
create or replace function public.is_admin()
returns boolean language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from public.profiles
    where id = auth.uid() and role = 'admin'
  );
$$;

-- ---------- customers：客戶 ----------
create table if not exists public.customers (
  id uuid primary key default gen_random_uuid(),
  code text unique,                       -- 例如 NCG-C-0001（可由前端或匯入時填入）
  company text not null,
  contact_name text,
  email text,                             -- 可留空；填寫時不可重複（見下方部分唯一索引）
  phone text,
  country text,
  customer_type text,                     -- 例如 投資機構/營運商/政府/合作夥伴/客戶
  industry text,
  status text not null default '潛在客戶'
    check (status in ('潛在客戶','聯絡中','洽談中','已成交','暫停','已結束')),
  priority smallint check (priority in (1,2)),
  next_action text,
  letter_status text not null default '未寫'
    check (letter_status in ('未寫','已寫好未寄出','已寄出','已回覆')),
  follow_up_date date,
  contact_entry text,                     -- 聯絡入口：網站表單/轉介/電話等說明
  notes text,
  created_by uuid references auth.users(id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- Email 可留空，但有填寫時不可重複（大小寫不敏感）
create unique index if not exists customers_email_unique_idx
  on public.customers (lower(email))
  where email is not null and email <> '';

create index if not exists customers_priority_idx on public.customers (priority);
create index if not exists customers_letter_status_idx on public.customers (letter_status);
create index if not exists customers_status_idx on public.customers (status);

drop trigger if exists customers_set_updated_at on public.customers;
create trigger customers_set_updated_at
  before update on public.customers
  for each row execute function public.set_updated_at();

-- ---------- applications：申請案件 ----------
create table if not exists public.applications (
  id uuid primary key default gen_random_uuid(),
  code text unique,                       -- 例如 NCG-A-0001
  customer_id uuid not null references public.customers(id) on delete cascade,
  title text not null,
  app_type text not null default '其他'
    check (app_type in ('液冷 CDU','BESS','GPU 雲端','其他')),
  spec text,                              -- 規格/需求說明
  schedule text,                          -- 時程說明
  priority smallint check (priority in (1,2)),
  status text not null default '待審核'
    check (status in ('待審核','審核中','已核准','已退回','已完成')),
  review_note text,                       -- 審核備註
  created_by uuid references auth.users(id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists applications_customer_idx on public.applications (customer_id);
create index if not exists applications_status_idx on public.applications (status);

drop trigger if exists applications_set_updated_at on public.applications;
create trigger applications_set_updated_at
  before update on public.applications
  for each row execute function public.set_updated_at();

-- ---------- activity_log：活動紀錄 ----------
create table if not exists public.activity_log (
  id uuid primary key default gen_random_uuid(),
  actor_id uuid references auth.users(id),
  actor_name text,
  action text not null,                   -- 例如 建立客戶/更新客戶/核准申請
  entity_type text,                       -- customer / application
  entity_id uuid,
  detail text,
  created_at timestamptz not null default now()
);

create index if not exists activity_log_created_idx on public.activity_log (created_at desc);

-- ============================================================
-- Row Level Security：僅登入者可存取
--   member：可讀寫 customers / applications，可新增 activity_log
--   admin ：另外可管理 profiles（角色）、刪除資料
-- ============================================================
alter table public.profiles     enable row level security;
alter table public.customers    enable row level security;
alter table public.applications enable row level security;
alter table public.activity_log enable row level security;

-- profiles
drop policy if exists profiles_select on public.profiles;
create policy profiles_select on public.profiles
  for select to authenticated using (true);

drop policy if exists profiles_update_self_or_admin on public.profiles;
create policy profiles_update_self_or_admin on public.profiles
  for update to authenticated
  using (id = auth.uid() or public.is_admin())
  with check (id = auth.uid() or public.is_admin());

drop policy if exists profiles_admin_all on public.profiles;
create policy profiles_admin_all on public.profiles
  for all to authenticated
  using (public.is_admin()) with check (public.is_admin());

-- customers
drop policy if exists customers_select on public.customers;
create policy customers_select on public.customers
  for select to authenticated using (true);

drop policy if exists customers_insert on public.customers;
create policy customers_insert on public.customers
  for insert to authenticated with check (true);

drop policy if exists customers_update on public.customers;
create policy customers_update on public.customers
  for update to authenticated using (true) with check (true);

drop policy if exists customers_delete_admin on public.customers;
create policy customers_delete_admin on public.customers
  for delete to authenticated using (public.is_admin());

-- applications
drop policy if exists applications_select on public.applications;
create policy applications_select on public.applications
  for select to authenticated using (true);

drop policy if exists applications_insert on public.applications;
create policy applications_insert on public.applications
  for insert to authenticated with check (true);

drop policy if exists applications_update on public.applications;
create policy applications_update on public.applications
  for update to authenticated using (true) with check (true);

drop policy if exists applications_delete_admin on public.applications;
create policy applications_delete_admin on public.applications
  for delete to authenticated using (public.is_admin());

-- activity_log（只新增與讀取，不可修改/刪除）
drop policy if exists activity_log_select on public.activity_log;
create policy activity_log_select on public.activity_log
  for select to authenticated using (true);

drop policy if exists activity_log_insert on public.activity_log;
create policy activity_log_insert on public.activity_log
  for insert to authenticated with check (true);

-- ============================================================
-- Seed / 初始設定說明（手動執行，勿整段盲目執行）
-- ============================================================
-- 1) 先在 Supabase Dashboard → Authentication → Users
--    以邀請或新增使用者方式建立管理員帳號（Rax、Tigar），
--    並建議在 Authentication → Providers → Email 關閉公開註冊
--    （Allow new users to sign up = OFF），改為邀請制。
--
-- 2) 帳號建立後（profile 會自動產生），將兩位管理員升級為 admin：
--    將下方 email 換成實際公司信箱後執行：
--
--    update public.profiles set role = 'admin'
--    where id in (
--      select id from auth.users
--      where email in ('rax@nexcoregrid.com', 'tigar@nexcoregrid.com')
--    );
--
-- 3) 匯入 40 家 AIDC 客戶（範例格式；email 可留空）：
--
--    insert into public.customers
--      (code, company, country, customer_type, status, priority,
--       next_action, letter_status, contact_entry, notes)
--    values
--      ('NCG-C-0001','範例公司','日本','營運商','潛在客戶',1,
--       '寄出聯絡信','已寫好未寄出','官網表單','匯入自 AIDC 追蹤表');
--
--    正式匯入建議：由追蹤表產生 CSV 後，
--    用 Dashboard → Table Editor → customers → Import data 匯入，
--    或請 Muse 產生對應的 insert 語句再貼到 SQL Editor 執行。
--    注意 email 欄位留空時請填 NULL（CSV 空欄），不要填空字串以外的佔位字。
--
-- 4) 驗證：
--    select count(*) from public.customers;
--    select email, role from auth.users u join public.profiles p on p.id = u.id;
