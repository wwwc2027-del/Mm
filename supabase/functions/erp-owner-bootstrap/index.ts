import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2.49.1";

const cors = (req: Request) => ({
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": req.headers.get("Access-Control-Request-Headers") || "authorization, x-client-info, apikey, content-type, x-ofuq-owner-bootstrap",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Access-Control-Max-Age": "86400",
  "Vary": "Origin",
});
const reply = (req: Request, status: number, body: Record<string, unknown>) =>
  new Response(JSON.stringify(body), { status, headers: { ...cors(req), "Content-Type": "application/json" } });

// Compare tokens without an early-exit string comparison.
function safeEqual(a: string, b: string): boolean {
  const encoder = new TextEncoder();
  const aa = encoder.encode(a), bb = encoder.encode(b);
  let diff = aa.length ^ bb.length;
  const length = Math.max(aa.length, bb.length);
  for (let i = 0; i < length; i++) diff |= (aa[i] || 0) ^ (bb[i] || 0);
  return diff === 0;
}

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response(null, { status: 204, headers: cors(req) });
  if (req.method !== "POST") return reply(req, 405, { error: "METHOD_NOT_ALLOWED" });

  const url = Deno.env.get("SUPABASE_URL");
  const anonKey = Deno.env.get("SUPABASE_ANON_KEY");
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  const bootstrapToken = Deno.env.get("ERP_OWNER_BOOTSTRAP_TOKEN");
  // Independently pin the one permitted owner account; admin role + bootstrap token alone are not identity proof.
  const permittedOwnerUserId = Deno.env.get("ERP_PLATFORM_OWNER_AUTH_USER_ID") || "";
  const authHeader = req.headers.get("Authorization") || "";
  if (!url || !anonKey || !serviceKey || !bootstrapToken || bootstrapToken.length < 32 || !/^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i.test(permittedOwnerUserId)) {
    return reply(req, 503, { error: "OWNER_BOOTSTRAP_NOT_CONFIGURED" });
  }
  if (!authHeader.startsWith("Bearer ")) return reply(req, 401, { error: "AUTH_REQUIRED" });

  const suppliedToken = req.headers.get("x-ofuq-owner-bootstrap") || "";
  if (!safeEqual(suppliedToken, bootstrapToken)) return reply(req, 403, { error: "BOOTSTRAP_TOKEN_INVALID" });

  const auth = createClient(url, anonKey, {
    global: { headers: { Authorization: authHeader } },
    auth: { persistSession: false, autoRefreshToken: false },
  });
  const { data: authData, error: authError } = await auth.auth.getUser();
  if (authError || !authData.user) return reply(req, 401, { error: "AUTH_REQUIRED" });

  // Fail closed: only the pre-verified Auth user may claim platform ownership.
  if (authData.user.id.toLowerCase() !== permittedOwnerUserId.toLowerCase()) {
    return reply(req, 403, { error: "OWNER_IDENTITY_MISMATCH" });
  }

  const admin = createClient(url, serviceKey, { auth: { persistSession: false, autoRefreshToken: false } });
  const { data, error } = await admin.rpc("erp_bootstrap_platform_owner", { p_user_id: authData.user.id });
  if (error) {
    const known = ["PLATFORM_OWNER_ALREADY_INITIALIZED", "OWNER_ERP_ACCESS_REQUIRED", "OWNER_ADMIN_ACCESS_REQUIRED"];
    const code = known.find((item) => error.message.includes(item));
    if (code) return reply(req, code === "PLATFORM_OWNER_ALREADY_INITIALIZED" ? 409 : 403, { error: code });
    console.error("erp-owner-bootstrap failed", { code: error.code, message: error.message });
    return reply(req, 500, { error: "OWNER_BOOTSTRAP_FAILED" });
  }
  return reply(req, 200, data && typeof data === "object" ? data as Record<string, unknown> : { success: true });
});
