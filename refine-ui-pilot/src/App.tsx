import { useEffect, useMemo, useState, type FormEvent } from "react";
import { useList } from "@refinedev/core";
import { authProvider, getCurrentAccess, type OfuqAccess } from "./authProvider";
import EmailPanel from "./EmailPanel";
import IntegrationsPanel from "./IntegrationsPanel";
import { supabase } from "./supabase";

type ModuleRow = { module_key: string; updated_at: string; payload: unknown };
type AccessState = { email: string; access: OfuqAccess };

const moduleNames: Record<string, string> = {
  accounting: "النظام المالي والأستاذ العام",
  stores: "المخازن والمخزون",
  purchases: "المشتريات",
  sales: "المبيعات",
  hr: "الموارد البشرية",
  assets: "الأصول",
  projects: "المشاريع والتكاليف",
  reports: "التقارير",
  manufacturing: "المعامل والورش",
  settings: "إعدادات المنشأة",
  generalLedgerSetup: "تهيئة الأستاذ العام",
};

function Login({ onLogin }: { onLogin: (value: AccessState) => void }) {
  const [loginId, setLoginId] = useState("");
  const [password, setPassword] = useState("");
  const [error, setError] = useState("");
  const [busy, setBusy] = useState(false);

  async function submit(event: FormEvent) {
    event.preventDefault();
    setBusy(true);
    setError("");
    const result = await authProvider.login({ user_no: loginId, email: loginId, password });
    if (!result.success) {
      setError(result.error?.message ?? "تعذر تسجيل الدخول أو لا توجد صلاحية للمؤسسة.");
      setBusy(false);
      return;
    }
    try {
      const current = await getCurrentAccess();
      if (!current) throw new Error("تعذر قراءة صلاحيات الحساب.");
      onLogin({ email: current.access.user_no === 900000001 ? "مالك المنصة" : current.user.email ?? loginId, access: current.access });
    } catch (e) {
      setError(e instanceof Error ? e.message : "تعذر التحقق من صلاحيات الحساب.");
    } finally {
      setBusy(false);
    }
  }

  return (
    <main className="login-wrap">
      <form className="login-panel" onSubmit={submit}>
        <div className="panel-title"><strong>أفق ERP</strong><span>واجهة إدارية كلاسيكية — Refine</span></div>
        <h2>تسجيل الدخول</h2>
        <label>رقم المستخدم أو البريد الإلكتروني<input type="text" inputMode="text" autoComplete="username" required value={loginId} onChange={(e) => setLoginId(e.target.value)} placeholder="أدخل رقم المستخدم أو البريد الإلكتروني" /></label>
        <label>كلمة المرور<input type="password" autoComplete="current-password" required value={password} onChange={(e) => setPassword(e.target.value)} /></label>
        {error && <p className="error">{error}</p>}
        <button className="primary" disabled={busy}>{busy ? "جارٍ التحقق…" : "دخول آمن"}</button>
        <p className="hint">يستخدم حساب أفق الحالي وصلاحياته؛ لا تنشئ حساباً جديداً.</p>
      </form>
    </main>
  );
}

function Dashboard({ state, onLogout }: { state: AccessState; onLogout: () => void }) {
  const { result, query } = useList<ModuleRow>({
    resource: "erp_module_data",
    pagination: { mode: "off" },
    sorters: [{ field: "module_key", order: "asc" }],
    filters: [{ field: "workspace_id", operator: "eq", value: state.access.workspace_id }],
  });
  const rows = result?.data ?? [];
  const modules = useMemo(() => rows.map((row) => ({
    ...row,
    label: moduleNames[row.module_key] ?? row.module_key,
  })), [rows]);

  return (
    <div className="app-shell">
      <header className="topbar">
        <div><b>أفق ERP</b><small>منصة الإدارة المالية والإدارية</small></div>
        <div className="user-area"><span>{state.email}</span><button onClick={onLogout}>خروج</button></div>
      </header>
      <div className="workspace">
        <aside className="sidebar">
          <div className="tree-heading">قائمة البرامج الرئيسية</div>
          <div className="tree-item selected">لوحة التحكم</div>
          <div className="tree-item">بيانات المؤسسة</div>
          <div className="tree-item">الوحدات والأنظمة</div>
          <div className="tree-item">حالة الاتصال</div>
          <p className="side-note">هذه نسخة تجريبية للواجهة والقراءة فقط.</p>
        </aside>
        <section className="content">
          <div className="toolbar"><strong>لوحة التحكم الرئيسية</strong><span>واجهة Refine مرتبطة بقاعدة أفق الحالية</span></div>
          <div className="notice"><b>اتصال آمن بقاعدة Supabase</b><span>تم تسجيل الدخول عبر حساب أفق، وتُفلتر البيانات بمعرّف المؤسسة وصلاحيات RLS.</span></div>
          <div className="summary-grid">
            <article className="summary-card"><small>المؤسسة المرتبطة</small><strong>{state.access.workspace_id.slice(0, 8)}…</strong></article>
            <article className="summary-card"><small>دور المستخدم</small><strong>{state.access.role === "admin" ? "مدير النظام" : "مستخدم"}</strong></article>
            <article className="summary-card"><small>الوحدات المحمّلة</small><strong>{query.isLoading ? "…" : rows.length}</strong></article>
          </div>
          <div className="section-heading"><h2>الوحدات المسجلة في قاعدة البيانات</h2><button onClick={() => query.refetch()} disabled={query.isFetching}>{query.isFetching ? "تحديث…" : "تحديث البيانات"}</button></div>
          {query.isError ? <p className="error">تعذر تحميل بيانات الوحدات: {query.error.message}</p> : query.isLoading ? <p className="loading">جارٍ تحميل بيانات المؤسسة…</p> : (
            <div className="table-wrap"><table><thead><tr><th>الوحدة</th><th>مفتاح الوحدة</th><th>آخر تحديث</th><th>الحالة</th></tr></thead>
              <tbody>{modules.map((row) => <tr key={row.module_key}><td>{row.label}</td><td dir="ltr">{row.module_key}</td><td>{new Date(row.updated_at).toLocaleString("ar-YE")}</td><td><span className="status-pill">متاحة للقراءة</span></td></tr>)}
                {!modules.length && <tr><td colSpan={4}>لا توجد وحدات متاحة لهذا الحساب.</td></tr>}
              </tbody></table></div>
          )}
          {state.access.role === "admin" && <IntegrationsPanel />}
          {state.access.role === "admin" && <EmailPanel />}
          <p className="footnote">النسخة الحالية لا تنشئ أو تعدّل أو تحذف أي سجل. لم يتم تغيير جداول قاعدة البيانات أو صلاحياتها.</p>
        </section>
      </div>
      <footer className="statusbar">أفق ERP — Refine UI Pilot <span>متصل بحساب المؤسسة</span></footer>
    </div>
  );
}

export default function App() {
  const [state, setState] = useState<AccessState | null>(null);
  const [checking, setChecking] = useState(true);

  useEffect(() => {
    let active = true;
    getCurrentAccess().then((current) => {
      if (active && current) setState({ email: current.access.user_no === 900000001 ? "مالك المنصة" : current.user.email ?? "مستخدم أفق", access: current.access });
    }).catch(() => {
      if (active) setState(null);
    }).finally(() => {
      if (active) setChecking(false);
    });
    const { data } = supabase.auth.onAuthStateChange((_event, session) => {
      if (!session) setState(null);
    });
    return () => {
      active = false;
      data.subscription.unsubscribe();
    };
  }, []);

  async function logout() {
    await authProvider.logout({});
    setState(null);
  }

  if (checking) return <div className="loading-screen">جارٍ التحقق من جلسة أفق…</div>;
  return state ? <Dashboard state={state} onLogout={logout} /> : <Login onLogin={setState} />;
}
