import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "npm:@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Content-Type": "application/json",
};

function json(status: number, body: Record<string, unknown>) {
  return new Response(JSON.stringify(body), { status, headers: corsHeaders });
}

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (req.method !== "POST") return json(405, { error: "Method not allowed" });

  try {
    const authorization = req.headers.get("Authorization") ?? "";
    const token = authorization.startsWith("Bearer ") ? authorization.slice(7) : "";
    if (!token) return json(401, { error: "يجب تسجيل الدخول أولاً." });

    const supabaseUrl = Deno.env.get("SUPABASE_URL");
    const supabaseAnonKey = Deno.env.get("SUPABASE_ANON_KEY");
    const resendApiKey = Deno.env.get("RESEND_API_KEY");
    const from = Deno.env.get("RESEND_FROM_EMAIL");

    if (!supabaseUrl || !supabaseAnonKey) {
      return json(500, { error: "إعدادات المصادقة غير مكتملة على الخادم." });
    }
    if (!resendApiKey || !from) {
      return json(503, { error: "لم تكتمل إعدادات Resend على الخادم." });
    }

    const supabase = createClient(supabaseUrl, supabaseAnonKey, {
      global: { headers: { Authorization: `Bearer ${token}` } },
      auth: { persistSession: false, autoRefreshToken: false },
    });

    const { data: userData, error: userError } = await supabase.auth.getUser(token);
    if (userError || !userData.user) return json(401, { error: "جلسة الدخول غير صالحة." });

    const { data: access, error: accessError } = await supabase
      .from("erp_user_access")
      .select("role, workspace_id")
      .eq("user_id", userData.user.id)
      .maybeSingle();

    if (accessError || !access?.workspace_id) {
      return json(403, { error: "الحساب غير مرتبط بمؤسسة في أفق ERP." });
    }
    if (access.role !== "admin") {
      return json(403, { error: "إرسال البريد متاح لمدير النظام فقط." });
    }

    let payload: Record<string, unknown>;
    try {
      payload = await req.json();
    } catch {
      return json(400, { error: "بيانات الطلب ليست JSON صالحاً." });
    }

    const to = typeof payload.to === "string" ? payload.to.trim() : "";
    const subject = typeof payload.subject === "string" ? payload.subject.trim() : "";
    const html = typeof payload.html === "string" ? payload.html : "";
    const textBody = typeof payload.text === "string" ? payload.text : "";

    const emailPattern = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;
    if (!emailPattern.test(to) || to.length > 254) {
      return json(400, { error: "عنوان البريد المستلم غير صالح." });
    }
    if (!subject || subject.length > 150) {
      return json(400, { error: "عنوان الرسالة مطلوب وبحد أقصى 150 حرفاً." });
    }
    if ((!html && !textBody) || html.length > 10000 || textBody.length > 10000) {
      return json(400, { error: "محتوى الرسالة مطلوب وبحد أقصى 10000 حرف." });
    }

    const emailPayload: Record<string, unknown> = { from, to: [to], subject };
    if (html) emailPayload.html = html;
    if (textBody) emailPayload.text = textBody;

    const resendResponse = await fetch("https://api.resend.com/emails", {
      method: "POST",
      headers: {
        Authorization: `Bearer ${resendApiKey}`,
        "Content-Type": "application/json",
      },
      body: JSON.stringify(emailPayload),
    });

    const result = await resendResponse.json().catch(() => ({}));
    if (!resendResponse.ok) {
      return json(502, {
        error: "تعذر إرسال الرسالة عبر Resend.",
        providerStatus: resendResponse.status,
        details: typeof result.message === "string" ? result.message : undefined,
      });
    }

    return json(200, { success: true, id: result.id ?? null });
  } catch {
    return json(500, { error: "حدث خطأ داخلي أثناء معالجة طلب البريد." });
  }
});
