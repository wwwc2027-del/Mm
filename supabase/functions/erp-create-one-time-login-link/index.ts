import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "npm:@supabase/supabase-js@2.49.1";

const APP_ORIGIN = "https://ofuq-erp.onrender.com";
const corsHeaders = (req: Request) => ({
  "Access-Control-Allow-Origin": req.headers.get("Origin") === APP_ORIGIN ? APP_ORIGIN : "null",
  "Access-Control-Allow-Headers": req.headers.get("Access-Control-Request-Headers") || "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Access-Control-Max-Age": "86400",
  "Vary": "Origin",
});
const json = (req: Request, body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { ...corsHeaders(req), "Content-Type": "application/json", "Cache-Control": "no-store, private" } });

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response(null, { status: 204, headers: corsHeaders(req) });
  if (req.headers.get("Origin") !== APP_ORIGIN) return json(req, { error: "REQUEST_NOT_ALLOWED" }, 403);
  if (req.method !== "POST") return json(req, { error: "METHOD_NOT_ALLOWED" }, 405);

  const url = Deno.env.get("SUPABASE_URL");
  const anonKey = Deno.env.get("SUPABASE_ANON_KEY");
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  const authorization = req.headers.get("Authorization") || "";
  if (!url || !anonKey || !serviceKey) return json(req, { error: "SERVER_CONFIGURATION_UNAVAILABLE" }, 500);
  if (!authorization.startsWith("Bearer ")) return json(req, { error: "AUTHENTICATION_REQUIRED" }, 401);

  const authClient = createClient(url, anonKey, {
    global: { headers: { Authorization: authorization } },
    auth: { persistSession: false, autoRefreshToken: false },
  });
  const { data: callerData, error: callerError } = await authClient.auth.getUser();
  const caller = callerData?.user;
  if (callerError || !caller) return json(req, { error: "INVALID_SESSION" }, 401);

  const admin = createClient(url, serviceKey, { auth: { persistSession: false, autoRefreshToken: false } });
  const { data: control, error: controlError } = await admin.from("erp_platform_control")
    .select("owner_user_id").eq("singleton", true).maybeSingle();
  if (controlError || !control?.owner_user_id) return json(req, { error: "OWNER_CHECK_UNAVAILABLE" }, 503);
  if (caller.id !== control.owner_user_id) return json(req, { error: "PLATFORM_OWNER_ONLY" }, 403);

  // The endpoint is intentionally scoped to the already-approved account 1004.
  const { data: targets, error: targetError } = await admin.from("erp_user_access")
    .select("user_id,user_no,role,workspace_id,is_active")
    .eq("user_no", 1004).limit(2);
  if (targetError || !targets || targets.length !== 1) return json(req, { error: "TARGET_USER_NOT_UNIQUE_OR_NOT_FOUND" }, 404);
  const target = targets[0];
  if (target.user_id === control.owner_user_id || target.is_active !== true || !target.workspace_id)
    return json(req, { error: "TARGET_USER_INACTIVE_OR_PROTECTED" }, 403);

  const { data: targetAuth, error: targetAuthError } = await admin.auth.admin.getUserById(target.user_id);
  const targetEmail = targetAuth?.user?.email;
  if (targetAuthError || !targetEmail || !targetAuth?.user?.email_confirmed_at)
    return json(req, { error: "TARGET_ACCOUNT_NOT_READY_FOR_MAGIC_LINK" }, 409);

  // Avoid accidental repeated issuance while a fresh one-time link is being shared.
  const since = new Date(Date.now() - 60_000).toISOString();
  const { data: recent, error: recentError } = await admin.from("erp_audit_log")
    .select("id").eq("actor_id", caller.id).eq("target_user_id", target.user_id)
    .eq("action", "one_time_login_link_created").gte("created_at", since).limit(1);
  if (recentError) return json(req, { error: "LINK_RATE_CHECK_FAILED" }, 500);
  if (recent?.length) return json(req, { error: "PLEASE_WAIT_BEFORE_CREATING_ANOTHER_LINK" }, 429);

  const { data: generated, error: generateError } = await admin.auth.admin.generateLink({
    type: "magiclink",
    email: targetEmail,
    options: { redirectTo: APP_ORIGIN + "/" },
  });
  const actionLink = generated?.properties?.action_link;
  if (generateError || !actionLink) {
    console.error("one-time login link generation failed", { code: generateError?.code || "NO_ACTION_LINK" });
    return json(req, { error: "ONE_TIME_LINK_GENERATION_FAILED" }, 503);
  }

  const { error: auditError } = await admin.from("erp_audit_log").insert({
    workspace_id: target.workspace_id,
    actor_id: caller.id,
    target_user_id: target.user_id,
    action: "one_time_login_link_created",
    operation_type: "authentication_link",
    details: { user_no: 1004, single_use: true, expiry_default_seconds: 3600 },
  });
  if (auditError) {
    console.error("one-time login link audit failed", { code: auditError.code });
    return json(req, { error: "LINK_AUDIT_FAILED" }, 500);
  }

  return json(req, {
    success: true,
    user_no: 1004,
    action_link: actionLink,
    single_use: true,
    expiry_default_seconds: 3600,
  });
});
