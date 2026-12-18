(() => {
  "use strict";
  if (document.getElementById("ofuqAiLauncher")) return;

  const style = document.createElement("style");
  style.textContent = `
    #ofuqAiLauncher{position:fixed;left:18px;bottom:22px;z-index:10001;border:0;border-radius:28px;padding:12px 18px;background:#087f9b;color:#fff;box-shadow:0 4px 18px #0003;font:600 13px Tahoma,Arial;cursor:pointer}
    #ofuqAiPanel{position:fixed;left:16px;bottom:78px;z-index:10002;width:min(390px,calc(100vw - 24px));height:min(570px,calc(100vh - 110px));display:none;flex-direction:column;background:#fff;border:1px solid #9aabb8;box-shadow:0 8px 32px #0004;border-radius:9px;overflow:hidden;font:13px Tahoma,Arial;color:#17212b}
    #ofuqAiPanel.open{display:flex}#ofuqAiHead{background:#202d3d;color:#fff;padding:12px;display:flex;justify-content:space-between;align-items:center}
    #ofuqAiHead button{background:transparent;color:#fff;border:1px solid #8293a3;padding:4px 9px}
    #ofuqAiNotice{padding:8px 11px;background:#fff8df;border-bottom:1px solid #ead28a;color:#6c5410;font-size:11px;line-height:1.6}
    #ofuqAiMessages{flex:1;overflow:auto;padding:12px;background:#f4f7f9;display:flex;flex-direction:column;gap:9px}
    .ofuq-ai-msg{max-width:92%;padding:9px 11px;border-radius:8px;white-space:pre-wrap;overflow-wrap:anywhere;line-height:1.7}
    .ofuq-ai-user{align-self:flex-start;background:#d9efff}.ofuq-ai-assistant{align-self:flex-end;background:#e7f4ed}
    #ofuqAiForm{display:flex;gap:7px;padding:9px;border-top:1px solid #d4dce2;background:#fff}
    #ofuqAiInput{flex:1;min-width:0;resize:none;min-height:42px;max-height:100px;border:1px solid #aeb9c3;border-radius:5px;padding:9px;font:13px Tahoma,Arial}
    #ofuqAiSend{background:#087f9b;color:#fff;border:0;border-radius:5px;padding:8px 13px}#ofuqAiSend:disabled{opacity:.55;cursor:wait}
    #ofuqAiStatus{padding:0 11px 8px;color:#6d7882;font-size:11px}
    @media(max-width:520px){#ofuqAiLauncher{left:12px;bottom:14px}#ofuqAiPanel{left:8px;bottom:68px;width:calc(100vw - 16px);height:min(70vh,600px)}}
    @media print{#ofuqAiLauncher,#ofuqAiPanel{display:none!important}}
  `;
  document.head.appendChild(style);

  const launcher = document.createElement("button");
  launcher.id = "ofuqAiLauncher";
  launcher.type = "button";
  launcher.textContent = "✦ المساعد الذكي";
  launcher.setAttribute("aria-label", "فتح المساعد الذكي");
  const panel = document.createElement("section");
  panel.id = "ofuqAiPanel";
  panel.setAttribute("aria-label", "المساعد الذكي في أفق ERP");
  panel.innerHTML = `
    <div id="ofuqAiHead"><strong>المساعد الذكي — أفق ERP</strong><button type="button" id="ofuqAiClose">إغلاق</button></div>
    <div id="ofuqAiNotice">المساعد للتحليل والإرشاد فقط. لا ينفذ قيوداً أو مدفوعات أو تعديلات على بيانات النظام. لا ترسل كلمات مرور أو مفاتيح سرية.</div>
    <div id="ofuqAiMessages" aria-live="polite"></div>
    <div id="ofuqAiStatus">جاهز — اكتب سؤالك.</div>
    <form id="ofuqAiForm"><textarea id="ofuqAiInput" maxlength="8000" placeholder="اكتب سؤالك هنا..." required></textarea><button id="ofuqAiSend" type="submit">إرسال</button></form>
  `;
  document.body.append(launcher, panel);

  const messagesEl = panel.querySelector("#ofuqAiMessages");
  const input = panel.querySelector("#ofuqAiInput");
  const send = panel.querySelector("#ofuqAiSend");
  const status = panel.querySelector("#ofuqAiStatus");
  const history = [];

  function addMessage(role, text) {
    const node = document.createElement("div");
    node.className = "ofuq-ai-msg " + (role === "user" ? "ofuq-ai-user" : "ofuq-ai-assistant");
    node.textContent = text;
    messagesEl.appendChild(node);
    messagesEl.scrollTop = messagesEl.scrollHeight;
  }
  function loggedIn() {
    return document.body.classList.contains("authenticated") &&
      typeof currentUser !== "undefined" && !!currentUser &&
      typeof currentAccess !== "undefined" && !!currentAccess;
  }
  function syncVisibility() {
    const visible = loggedIn();
    launcher.style.display = visible ? "block" : "none";
    if (!visible) panel.classList.remove("open");
  }
  launcher.addEventListener("click", () => {
    if (!loggedIn()) return;
    panel.classList.toggle("open");
    if (panel.classList.contains("open")) input.focus();
  });
  panel.querySelector("#ofuqAiClose").addEventListener("click", () => panel.classList.remove("open"));

  panel.querySelector("#ofuqAiForm").addEventListener("submit", async (event) => {
    event.preventDefault();
    const prompt = input.value.trim();
    if (!prompt || send.disabled) return;
    if (!loggedIn()) {
      status.textContent = "انتهت جلسة الدخول. سجّل الدخول مجدداً.";
      return;
    }
    if (history.length >= 28) history.splice(0, history.length - 26);
    history.push({ role: "user", content: prompt });
    addMessage("user", prompt);
    input.value = "";
    send.disabled = true;
    status.textContent = "جارٍ الحصول على الإجابة…";
    try {
      const { data, error } = await sb.functions.invoke("erp-ai-assistant", {
        body: { messages: history }
      });
      if (error) {
        let detail = error.message || "تعذر الاتصال بخدمة المساعد.";
        const response = error.context;
        if (response && typeof response.clone === "function") {
          try {
            const body = await response.clone().json();
            const providerDetail = body?.details || body?.error;
            if (providerDetail) detail = String(providerDetail);
            if (response.status) detail += " (HTTP " + response.status + ")";
          } catch (_) {
            if (response.status) detail += " (HTTP " + response.status + ")";
          }
        }
        throw new Error(detail);
      }
      if (!data || typeof data.reply !== "string" || !data.reply.trim()) {
        throw new Error(data?.error || "لم تصل إجابة صالحة من خدمة الذكاء الاصطناعي.");
      }
      history.push({ role: "assistant", content: data.reply });
      addMessage("assistant", data.reply);
      status.textContent = "تم استلام الإجابة.";
    } catch (err) {
      history.pop();
      status.textContent = "تعذر الإرسال.";
      addMessage("assistant", "تعذر الحصول على إجابة: " + (err?.message || "خطأ غير معروف") + ". إذا كان الخطأ من OpenAI فستظهر تفاصيله ورقم HTTP هنا؛ لا ترسل أي مفتاح أو رمز سري.");
    } finally {
      send.disabled = false;
      input.focus();
    }
  });

  const observer = new MutationObserver(syncVisibility);
  observer.observe(document.body, { attributes: true, attributeFilter: ["class"] });
  syncVisibility();
})();
