import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
const cors = { "Access-Control-Allow-Origin": "*", "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type", "Access-Control-Allow-Methods": "POST, OPTIONS" };
Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  if (req.method !== "POST") return new Response(JSON.stringify({ error: "Method not allowed" }), { status: 405, headers: { ...cors, "Content-Type": "application/json" } });
  try {
    const authHeader = req.headers.get("Authorization") ?? "";
    if (!authHeader.startsWith("Bearer ")) return new Response(JSON.stringify({ error: "Authentication required" }), { status: 401, headers: { ...cors, "Content-Type": "application/json" } });
    const supabaseUrl = Deno.env.get("SUPABASE_URL"), anonKey = Deno.env.get("SUPABASE_ANON_KEY"), serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY"), openaiKey = Deno.env.get("OPENAI_API_KEY");
    if (!supabaseUrl || !anonKey || !serviceKey) throw new Error("Supabase environment is not configured");
    if (!openaiKey) return new Response(JSON.stringify({ error: "OPENAI_API_KEY is not configured in Supabase secrets" }), { status: 503, headers: { ...cors, "Content-Type": "application/json" } });
    const supabase = createClient(supabaseUrl, anonKey, { global: { headers: { Authorization: authHeader } } });
    const { data: { user }, error } = await supabase.auth.getUser();
    if (error || !user) return new Response(JSON.stringify({ error: "Invalid or expired session" }), { status: 401, headers: { ...cors, "Content-Type": "application/json" } });
    const admin = createClient(supabaseUrl, serviceKey, { auth: { persistSession: false } });
    const { data: control, error: controlError } = await admin.from("erp_platform_control").select("owner_user_id").eq("singleton", true).maybeSingle();
    if (controlError || !control?.owner_user_id) return new Response(JSON.stringify({ error: "Platform license protection is not configured" }), { status: 503, headers: { ...cors, "Content-Type": "application/json" } });
    if (user.id !== control.owner_user_id) {
      const { data: access, error: accessError } = await admin.from("erp_user_access").select("workspace_id").eq("user_id", user.id).maybeSingle();
      if (accessError || !access?.workspace_id) return new Response(JSON.stringify({ error: "Company access not found" }), { status: 403, headers: { ...cors, "Content-Type": "application/json" } });
      const { data: license, error: licenseError } = await admin.from("erp_company_licenses").select("starts_at,expires_at,is_suspended").eq("workspace_id", access.workspace_id).maybeSingle();
      const now = Date.now();
      const active = !!license && !license.is_suspended && now >= Date.parse(license.starts_at) && now < Date.parse(license.expires_at);
      if (licenseError || !active) return new Response(JSON.stringify({ error: "COMPANY_LICENSE_EXPIRED_OR_INACTIVE" }), { status: 403, headers: { ...cors, "Content-Type": "application/json" } });
    }
    const body = await req.json(), messages = Array.isArray(body.messages) ? body.messages : [];
    if (!messages.length || messages.length > 30) return new Response(JSON.stringify({ error: "messages must contain between 1 and 30 entries" }), { status: 400, headers: { ...cors, "Content-Type": "application/json" } });
    const input = messages.map((m: any) => ({ role: m?.role === "assistant" ? "assistant" : "user", content: String(m?.content ?? "").slice(0, 8000) }));
    const response = await fetch("https://api.openai.com/v1/responses", { method: "POST", headers: { Authorization: `Bearer ${openaiKey}`, "Content-Type": "application/json" }, body: JSON.stringify({ model: "gpt-4.1-mini", instructions: "أنت المساعد الذكي داخل نظام أفق ERP. قدم التحليل والإرشاد فقط، ولا تدّع تنفيذ معاملة مالية أو تغيير بيانات.", input, max_output_tokens: 1200 }) });
    const result = await response.json();
    if (!response.ok) return new Response(JSON.stringify({ error: "OpenAI request failed", details: result?.error?.message ?? "Unknown provider error" }), { status: 502, headers: { ...cors, "Content-Type": "application/json" } });
    const reply = (result.output ?? []).flatMap((item: any) => item.content ?? []).filter((part: any) => part.type === "output_text").map((part: any) => part.text).join("\n");
    return new Response(JSON.stringify({ reply, model: result.model }), { headers: { ...cors, "Content-Type": "application/json" } });
  } catch (e) { return new Response(JSON.stringify({ error: e instanceof Error ? e.message : "Unexpected error" }), { status: 500, headers: { ...cors, "Content-Type": "application/json" } }); }
});