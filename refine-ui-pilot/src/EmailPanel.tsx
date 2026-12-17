import { useState, type FormEvent } from "react";
import { supabase } from "./supabase";

export default function EmailPanel() {
  const [to, setTo] = useState("");
  const [subject, setSubject] = useState("رسالة اختبار من أفق ERP");
  const [message, setMessage] = useState("تم ربط خدمة البريد الإلكتروني Resend بنظام أفق ERP.");
  const [busy, setBusy] = useState(false);
  const [status, setStatus] = useState("");

  async function submit(event: FormEvent) {
    event.preventDefault();
    setBusy(true);
    setStatus("");
    const { data, error } = await supabase.functions.invoke("erp-send-email", {
      body: { to, subject, text: message },
    });
    setBusy(false);

    if (error) {
      setStatus(error.message || "تعذر الاتصال بخدمة البريد.");
      return;
    }
    if (!data?.success) {
      setStatus(data?.error || "لم يتم إرسال الرسالة.");
      return;
    }
    setStatus(`تم قبول الرسالة للإرسال بنجاح. رقم العملية: ${data.id ?? "—"}`);
  }

  return (
    <section className="email-panel">
      <div className="email-panel-heading">
        <div><h2>البريد الإلكتروني — Resend</h2><p>إرسال رسالة اختبار من حساب مدير النظام.</p></div>
        <span className="status-pill">خدمة خلفية آمنة</span>
      </div>
      <form onSubmit={submit} className="email-form">
        <label>البريد المستلم<input type="email" required maxLength={254} value={to} onChange={(e) => setTo(e.target.value)} placeholder="name@example.com" dir="ltr" /></label>
        <label>عنوان الرسالة<input required maxLength={150} value={subject} onChange={(e) => setSubject(e.target.value)} /></label>
        <label>محتوى الرسالة<textarea required maxLength={10000} rows={4} value={message} onChange={(e) => setMessage(e.target.value)} /></label>
        <button className="primary email-submit" disabled={busy}>{busy ? "جارٍ الإرسال…" : "إرسال رسالة اختبار"}</button>
      </form>
      {status && <p className={status.startsWith("تم قبول") ? "email-result success" : "email-result"} role="status">{status}</p>}
      <p className="hint">الإرسال متاح لمدير النظام فقط. لا يُعرض مفتاح Resend داخل المتصفح.</p>
    </section>
  );
}
