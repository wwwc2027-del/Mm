import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2.49.1";
const ORIGIN = "https://ofuq-erp.onrender.com";
const cors = () => ({ "Access-Control-Allow-Origin": ORIGIN, "Access-Control-Allow-Headers": "authorization, apikey, content-type, x-client-info", "Access-Control-Allow-Methods": "POST, OPTIONS", "Vary": "Origin" });
const reply = (status: number, body: Record<string, unknown>) => new Response(JSON.stringify(body), { status, headers: { ...cors(), "Content-Type": "application/json", "Cache-Control": "no-store" } });
const randomToken = () => { const b = new Uint8Array(32); crypto.getRandomValues(b); return Array.from(b, x => x.toString(16).padStart(2, "0")).join(""); };
const hash = async (v: string) => Array.from(new Uint8Array(await crypto.subtle.digest("SHA-256", new TextEncoder().encode(v))), x => x.toString(16).padStart(2, "0")).join("");
Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response(null, { status: 204, headers: cors() });
  if (req.method !== "POST") return reply(405, { error: "METHOD_NOT_ALLOWED" });
  const url = Deno.env.get("SUPABASE_URL"), service = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY"), anon = Deno.env.get("SUPABASE_ANON_KEY");
  if (!url || !service || !anon) return reply(503, { error: "SERVER_NOT_CONFIGURED" });
  const admin = createClient(url, service, { auth: { persistSession: false, autoRefreshToken: false } });
  let body: Record<string, unknown>;
  try { body = await req.json(); } catch { return reply(400, { error: "INVALID_JSON" }); }
  if (body.action === "issue") {
    const authHeader = req.headers.get("Authorization") || "";
    if (!authHeader.startsWith("Bearer ")) return reply(401, { error: "AUTH_REQUIRED" });
    const auth = createClient(url, anon, { global: { headers: { Authorization: authHeader } }, auth: { persistSession: false, autoRefreshToken: false } });
    const { data: ud, error: ue } = await auth.auth.getUser();
    if (ue || !ud.user) return reply(401, { error: "AUTH_REQUIRED" });
    const { data: owner, error: oe } = await admin.from("erp_platform_control").select("owner_user_id").eq("singleton", true).maybeSingle();
    if (oe || !owner?.owner_user_id) return reply(503, { error: "OWNER_NOT_CONFIGURED" });
    if (ud.user.id !== owner.owner_user_id) return reply(403, { error: "OWNER_ONLY" });
    const { data: access, error: ae } = await admin.from("erp_user_access").select("user_id,is_active").eq("user_no", 1).maybeSingle();
    if (ae || !access?.user_id || !access.is_active) return reply(404, { error: "TARGET_USER_UNAVAILABLE" });
    const { data: target, error: te } = await admin.auth.admin.getUserById(access.user_id);
    if (te || target?.user?.email !== "u1@users.ofuq-erp.com") return reply(409, { error: "TARGET_LOGIN_NOT_CONFIGURED" });
    const token = randomToken(), tokenHash = await hash(token), expires = new Date(Date.now() + 60 * 60 * 1000).toISOString();
    const { error: ie } = await admin.from("erp_user_launch_links").insert({ token_hash: tokenHash, user_no: 1, login_email: "u1@users.ofuq-erp.com", created_by: ud.user.id, expires_at: expires });
    if (ie) return reply(500, { error: "LINK_CREATE_FAILED" });
    return reply(200, { success: true, url: ORIGIN + "/user-launch.html#t=" + token, expires_at: expires, user_no: 1 });
  }
  if (body.action === "claim") {
    const token = String(body.token || "");
    if (!/^[a-f0-9]{64}$/i.test(token)) return reply(400, { error: "INVALID_LINK" });
    const now = new Date().toISOString();
    const { data, error } = await admin.from("erp_user_launch_links").update({ claimed_at: now })
      .eq("token_hash", await hash(token)).eq("user_no", 1).is("claimed_at", null).is("revoked_at", null).gt("expires_at", now)
      .select("user_no,expires_at").maybeSingle();
    if (error || !data) return reply(410, { error: "LINK_USED_OR_EXPIRED" });
    return reply(200, { success: true, user_no: data.user_no, expires_at: data.expires_at });
  }
  return reply(400, { error: "UNSUPPORTED_ACTION" });
});