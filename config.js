// ============================================================
// NexCoreGrid CRM — Supabase 設定
// 請將下方兩個值換成你 Supabase 專案的實際值：
//   Supabase Dashboard → Project Settings → API
//   SUPABASE_URL      = Project URL
//   SUPABASE_ANON_KEY = anon / publishable key（可公開，靠 RLS 保護資料）
// 注意：絕對不要把 service_role / secret key 放在這裡或任何前端程式碼中。
// ============================================================
window.NCG_CONFIG = {
  SUPABASE_URL: "https://YOUR-PROJECT-REF.supabase.co",
  SUPABASE_ANON_KEY: "YOUR-ANON-PUBLISHABLE-KEY",
};
