import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2.49.1";

const APP_ORIGIN = "https://ofuq-erp.onrender.com";
const corsHeaders = (req: Request) => ({
  "Access-Control-Allow-Origin": req.headers.get("Origin") === APP_ORIGIN ? APP_ORIGIN : "null",
  "Access-Control-Allow-Headers": req.headers.get("Access-Control-Request-Headers") || "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Access-Control-Max-Age": "86400",
  "Vary": "Origin",
});
const reply = (req: Request, status: number, body: Record<string, unknown>) =>
  new Response(JSON.stringify(body), { status, headers: { ...corsHeaders(req), "Content-Type": "application/json", "Cache-Control": "no-store" } });

const sha256 = async (value: string) => {
  const digest = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(value));
  return Array.from(new Uint8Array(digest), (b) => b.toString(16).padStart(2, "0")).join("");
};
const randomToken = () => {
  const bytes = crypto.getRandomValues(new Uint8Array(32));
  return Array.from(bytes, (b) => b.toString(16).padStart(2, "0")).join("");
};

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response(null, { status: 204, headers: corsHeaders(req) });
  if (req.headers.get("Origin") !== APP_ORIGIN) return reply(req, 403, { error: "ORIGIN_NOT_ALLOWED" });
  if (req.method !== "POST") return reply(req, 405, { error: "METHOD_NOT_ALLOWED" });

  const url = Deno.env.get("SUPABASE_URL");
  const anonKey = Deno.env.get("SUPABASE_ANON_KEY");
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!url || !anonKey || !serviceKey) return reply(req, 503, { error: "SERVICE_UNAVAILABLE" });

  let body: Record<string, unknown>;
  try { body = await req.json(); } catch { return reply(req, 400, { error: "INVALID_REQUEST" }); }
  const admin = createClient(url, serviceKey, { auth: { persistSession: false, autoRefreshToken: false } });

  if (body.action === "redeem") {
    const token = typeof body.token === "string" ? body.token : "";
    if (!/^[0-9a-f]{64}$/.test(token)) return reply(req, 401, { error: "LINK_INVALID_OR_EXPIRED" });
    const now = new Date();
    const redeemedAt = now.toISOString();
    const expiresAt = new Date(now.getTime() + 30_000).toISOString();
    const { data, error } = await admin.from("erp_guest_links")
      .update({ redeemed_at: redeemedAt, session_expires_at: expiresAt })
      .eq("token_hash", await sha256(token))
      .is("redeemed_at", null)
      .gt("link_expires_at", redeemedAt)
      .select("session_expires_at")
      .maybeSingle();
    if (error || !data) return reply(req, 401, { error: "LINK_INVALID_OR_EXPIRED" });
    return reply(req, 200, { success: true, session_expires_at: data.session_expires_at });
  }

  if (body.action !== "create") return reply(req, 400, { error: "UNSUPPORTED_ACTION" });
  const authorization = req.headers.get("Authorization") || "";
  if (!authorization.startsWith("Bearer ")) return reply(req, 401, { error: "OWNER_AUTH_REQUIRED" });
  const auth = createClient(url, anonKey, {
    global: { headers: { Authorization: authorization } },
    auth: { persistSession: false, autoRefreshToken: false },
  });
  const { data: authData, error: authError } = await auth.auth.getUser();
  if (authError || !authData.user) return reply(req, 401, { error: "OWNER_AUTH_REQUIRED" });

  const { data: control, error: controlError } = await admin.from("erp_platform_control")
    .select("owner_user_id").eq("singleton", true).maybeSingle();
  if (controlError || !control?.owner_user_id) return reply(req, 503, { error: "OWNER_NOT_CONFIGURED" });
  if (authData.user.id !== control.owner_user_id) return reply(req, 403, { error: "OWNER_ONLY" });

  const token = randomToken();
  const linkExpiresAt = new Date(Date.now() + 10 * 60_000).toISOString();
  const { error: insertError } = await admin.from("erp_guest_links").insert({
    token_hash: await sha256(token),
    created_by: authData.user.id,
    link_expires_at: linkExpiresAt,
  });
  if (insertError) return reply(req, 500, { error: "LINK_CREATE_FAILED" });
  return reply(req, 200, { success: true, token, link_expires_at: linkExpiresAt, session_seconds: 30 });
});
