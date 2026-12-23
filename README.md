# NexCoreGrid 客戶管理系統（GitHub Pages + Supabase）

第一期：客戶登記／申請案件／綜合查詢／活動紀錄。
前端為靜態單頁應用（GitHub Pages），資料與登入由 Supabase（PostgreSQL + Auth + RLS）負責。

## 檔案

| 檔案 | 用途 |
|---|---|
| `index.html` | 前端單頁應用（繁體中文 UI，supabase-js CDN） |
| `config.js` | Supabase 連線設定（需填入專案 URL 與 anon key） |
| `supabase-schema.sql` | 資料表、RLS 權限、索引與 seed 說明 |
| `README.md` | 本文件 |

## 設定步驟

### 1. 建立 Supabase 專案（公司帳號）
1. 以公司帳號登入 [supabase.com](https://supabase.com)，建立組織 `NexCoreGrid`。
2. 建立專案，區域優先選東京（Northeast Asia / Tokyo）。
3. 記下專案密碼並妥善保存（不要寫進任何前端檔案或 repo）。

### 2. 建立資料庫結構
1. Supabase Dashboard → **SQL Editor**。
2. 貼上 `supabase-schema.sql` 全文並執行。
3. 確認 Table Editor 出現 `profiles`、`customers`、`applications`、`activity_log` 四張表。

### 3. 建立管理員帳號（Rax、Tigar）
1. Dashboard → **Authentication → Users**，以邀請（Invite）或新增使用者方式建立兩位管理員。
2. Dashboard → **Authentication → Providers → Email**：建議關閉公開註冊
   （Allow new users to sign up = OFF），改為邀請制，避免外人自行註冊。
3. 回到 SQL Editor，依 `supabase-schema.sql` 檔尾 seed 說明，
   將兩位管理員的 profile 角色升級為 `admin`（把範例 email 換成實際公司信箱）。

### 4. 填入前端設定
1. Dashboard → **Project Settings → API**，複製 **Project URL** 與 **anon / publishable key**。
2. 編輯 `config.js`，把 `SUPABASE_URL` 與 `SUPABASE_ANON_KEY` 換成實際值。
3. 注意：anon key 可以公開（資料靠 RLS 保護）；
   **service_role / secret key 絕對不要**放進前端或公開 repo。

### 5. 匯入 40 家 AIDC 客戶
- 方式 A：由 AIDC 聯絡追蹤表產生 CSV，Dashboard → Table Editor → `customers` → Import data。
- 方式 B：請 Muse 產生 insert 語句，貼到 SQL Editor 執行。
- Email 可留空（填 NULL），有填寫時不可重複（資料庫部分唯一索引會擋下重複）。

### 6. 上架 GitHub Pages
1. 建立公開 repo（建議名稱 `nexcoregrid-crm`），把本資料夾檔案推上去。
2. Repo → Settings → Pages → Source 選 `main` 分支根目錄。
3. 開啟 Pages 網址，用管理員帳號登入測試：
   新增客戶、篩選、建立申請、審核流程、綜合查詢、活動紀錄。

### 7. 綁定自訂網域（crm.nexcoregrid.com）
1. 先在 GitHub repo Settings → Pages → Custom domain 填 `crm.nexcoregrid.com` 並儲存
   （GitHub 會在 repo 產生 CNAME 檔）。
2. 再到網域註冊商 DNS 加一筆：`crm` → CNAME 指向 `hinkleygreen-sys.github.io`。
3. 等 DNS 生效後，在 GitHub Pages 勾選 Enforce HTTPS。
4. Supabase Dashboard → Authentication → URL Configuration：
   Site URL 與 Redirect URLs 加上 `https://crm.nexcoregrid.com`。
   （順序很重要：先設 GitHub 自訂網域、再加 DNS，避免轉址到未生效網域。）

## 權限模型

- 未登入：看不到任何資料（RLS 僅允許 authenticated）。
- member：可讀寫客戶與申請、可新增活動紀錄。
- admin：另外可刪除客戶／申請、管理 profiles 角色。
- 活動紀錄只可新增與讀取，不可修改或刪除。

## 功能清單（第一期）

- Email／密碼登入（Supabase Auth，邀請制）
- 總覽統計、待寄聯絡信（一鍵標記已寄出）、優先 1 下一步、待處理申請
- 客戶清單：優先級／聯絡信狀態／狀態篩選與關鍵字搜尋
- 客戶新增／編輯：公司、聯絡人、Email（可留空、不可重複）、電話、國家、類型、
  產業、狀態（含潛在客戶）、優先級 1/2、下一步、聯絡信狀態
  （未寫／已寫好未寄出／已寄出／已回覆）、下次追蹤日、聯絡入口、備註
- 申請案件：液冷 CDU／BESS／GPU 雲端／其他，審核流程
  待審核 → 審核中 → 已核准／已退回 → 已完成（退回可重新送審）
- 綜合查詢（同時查客戶與申請）、活動紀錄

## 之後擴充

- Token 點數帳本：新增 append-only 交易表（餘額由明細加總，不直接改餘額欄位）。
- 雲端交易：商業模式與台灣／日本法規確認後再設計撮合與結算。
- 備份：Supabase Free 無自動備份；正式使用建議升級 Pro（每日備份）或定期匯出 CSV。
