import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "npm:@supabase/supabase-js@2.49.1";

const APP_ORIGIN = "https://ofuq-erp.onrender.com";
const corsHeaders = (req: Request) => {
  const origin = req.headers.get("Origin") ?? "";
  return {
    "Access-Control-Allow-Origin": origin === APP_ORIGIN ? APP_ORIGIN : "null",
    "Access-Control-Allow-Headers": req.headers.get("Access-Control-Request-Headers")
      || "authorization, x-client-info, apikey, content-type",
    "Access-Control-Allow-Methods": "POST, OPTIONS",
    "Access-Control-Max-Age": "86400",
    "Vary": "Origin",
  };
};
const json = (req: Request, body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { ...corsHeaders(req), "Content-Type": "application/json" } });

Deno.serve(async (req: Request) => {
  const origin = req.headers.get("Origin") ?? "";
  if (origin !== APP_ORIGIN) return json(req, { error: "Origin not allowed" }, 403);
  if (req.method === "OPTIONS") return new Response(null, { status: 204, headers: corsHeaders(req) });
  if (req.method !== "POST") return json(req, { error: "Method not allowed" }, 405);

  const url = Deno.env.get("SUPABASE_URL");
  const anonKey = Deno.env.get("SUPABASE_ANON_KEY");
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!url || !anonKey || !serviceKey) return json(req, { error: "Server configuration unavailable" }, 500);

  let body: Record<string, unknown>;
  try { body = await req.json(); } catch { return json(req, { error: "Invalid request" }, 400); }
  const userNo = String(body.user_no ?? "").trim();
  const password = typeof body.password === "string" ? body.password : "";
  if (userNo !== "900000001" || password.length < 1 || password.length > 1024) {
    return json(req, { error: "بيانات الدخول غير صحيحة." }, 401);
  }

  const admin = createClient(url, serviceKey, { auth: { persistSession: false, autoRefreshToken: false } });
  const { data: control, error: controlError } = await admin
    .from("erp_platform_control").select("owner_user_id").eq("singleton", true).maybeSingle();
  if (controlError || !control?.owner_user_id) {
    console.error("owner numeric login: platform control unavailable", controlError?.message);
    return json(req, { error: "تعذر التحقق من حساب المالك." }, 503);
  }

  const { data: access, error: accessError } = await admin
    .from("erp_user_access").select("user_id,user_no,role")
    .eq("user_id", control.owner_user_id).eq("user_no", 900000001).eq("role", "admin").maybeSingle();
  if (accessError || !access) {
    console.error("owner numeric login: owner access mismatch", accessError?.message);
    return json(req, { error: "تعذر التحقق من حساب المالك." }, 503);
  }

  const { data: authUser, error: authUserError } = await admin.auth.admin.getUserById(control.owner_user_id);
  const ownerEmail = authUser?.user?.email;
  if (authUserError || !ownerEmail || authUser?.user?.id !== access.user_id) {
    console.error("owner numeric login: auth identity mismatch", authUserError?.message);
    return json(req, { error: "تعذر التحقق من حساب المالك." }, 503);
  }

  // Supabase Auth verifies the password and enforces its configured auth rate limits.
  // The owner's actual email is used only server-side and is never returned.
  const publicAuth = createClient(url, anonKey, { auth: { persistSession: false, autoRefreshToken: false } });
  const { data: signedIn, error: signInError } = await publicAuth.auth.signInWithPassword({
    email: ownerEmail,
    password,
  });
  if (signInError || !signedIn.session || signedIn.user?.id !== control.owner_user_id) {
    return json(req, { error: "رقم المستخدم أو كلمة المرور غير صحيحة." }, 401);
  }

  return json(req, {
    session: {
      access_token: signedIn.session.access_token,
      refresh_token: signedIn.session.refresh_token,
    },
  });
});
