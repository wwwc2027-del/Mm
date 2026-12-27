const integrations = [
  { name: "GitHub", status: "اتصال مؤكد", tone: "good", detail: "المستودع wwwc2027-del/Mm متاح بصلاحيات قراءة وكتابة وإدارة." },
  { name: "Render", status: "النشر حي", tone: "good", detail: "آخر نشر للنسخة التجريبية على ofuq-erp.onrender.com ناجح." },
  { name: "Supabase", status: "الخدمة نشطة", tone: "good", detail: "المشروع الحالي متصل، ووظيفة erp-send-email نشطة؛ لم يُختبر إرسال بريد فعلي." },
  { name: "Zoho CRM", status: "يحتاج إعادة تفويض", tone: "wait", detail: "اختبار قراءة الصفقات فشل بسبب OAUTH_SCOPE_MISMATCH؛ يلزم إعادة ربط Zoho بصلاحية قراءة Deals قبل اعتباره متصلاً وظيفياً." },
  { name: "Resend", status: "يحتاج إعداداً", tone: "wait", detail: "يلزم إضافة أسرار الخادم الجديدة والتحقق من عنوان المرسل ثم إرسال رسالة اختبار." },
  { name: "Nitrosend", status: "متصل — غير جاهز للإرسال", tone: "wait", detail: "الحساب متصل، لكن هوية المرسل والنطاق لم يتم التحقق منهما." },
  { name: "Excel / OneDrive", status: "لم يثبت الربط", tone: "muted", detail: "لا يوجد حتى الآن اختبار اتصال موثق." },
  { name: "Google Drive", status: "غير مربوط", tone: "muted", detail: "لا يوجد اتصال مؤكد في سجل العمل الحالي." },
  { name: "n8n", status: "غير مربوط", tone: "muted", detail: "لا يوجد اتصال مؤكد في سجل العمل الحالي." },
];

export default function IntegrationsPanel() {
  return (
    <section className="integrations-panel" aria-labelledby="integrations-title">
      <div className="integrations-heading">
        <div>
          <h2 id="integrations-title">مركز اتصالات أفق ERP</h2>
          <p>حالة الاتصالات والخدمات في مكان واحد</p>
        </div>
        <span className="snapshot-label">آخر مراجعة: 18 ديسمبر 2026</span>
      </div>
      <div className="integrations-list">
        {integrations.map((item) => (
          <article className="integration-row" key={item.name}>
            <div className="integration-main">
              <strong>{item.name}</strong>
              <span className={`integration-status ${item.tone}`}>{item.status}</span>
            </div>
            <p>{item.detail}</p>
          </article>
        ))}
      </div>
      <p className="integrations-note">
        تنبيه: هذه لقطة موثقة من آخر مراجعة وليست مراقبة تلقائية لحظية. لن نعتبر أي اتصال سليماً وظيفياً قبل اختبار حقيقي، ولن تُعرض مفاتيح أو أسرار داخل الواجهة.
      </p>
    </section>
  );
}
