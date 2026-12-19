import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2.49.1";

const corsHeaders = (req: Request) => ({
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": req.headers.get("Access-Control-Request-Headers")
    || "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Access-Control-Max-Age": "86400",
  "Vary": "Origin",
});

function reply(req: Request, status: number, body: Record<string, unknown>) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders(req), "Content-Type": "application/json" },
  });
}

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response(null, { status: 204, headers: corsHeaders(req) });
  if (req.method !== "POST") return reply(req, 405, { error: "METHOD_NOT_ALLOWED" });

  const url = Deno.env.get("SUPABASE_URL");
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  const anonKey = Deno.env.get("SUPABASE_ANON_KEY");
  const authHeader = req.headers.get("Authorization");
  if (!url || !serviceKey || !anonKey || !authHeader) {
    return reply(req, 500, { error: "SERVER_CONFIGURATION_ERROR" });
  }

  const admin = createClient(url, serviceKey, { auth: { persistSession: false } });
  const callerClient = createClient(url, anonKey, {
    global: { headers: { Authorization: authHeader } },
    auth: { persistSession: false },
  });
  const { data: authData, error: authError } = await callerClient.auth.getUser();
  if (authError || !authData.user) return reply(req, 401, { error: "AUTH_REQUIRED" });

  const { data: caller, error: callerError } = await admin
    .from("sys_users")
    .select("user_no,role,is_active")
    .eq("auth_user_id", authData.user.id)
    .maybeSingle();
  if (callerError || !caller || !caller.is_active || !["owner", "admin"].includes(caller.role)) {
    return reply(req, 403, { error: "ADMIN_REQUIRED" });
  }

  let body: { display_name?: string; group_id?: string; role?: string; password?: string };
  try { body = await req.json(); } catch { return reply(req, 400, { error: "INVALID_JSON" }); }

  const displayName = String(body.display_name ?? "").trim();
  const groupId = String(body.group_id ?? "");
  const role = String(body.role ?? "user");
  const password = String(body.password ?? "");
  if (!displayName || displayName.length > 120 || !groupId) {
    return reply(req, 400, { error: "NAME_AND_GROUP_REQUIRED" });
  }
  if (password.length < 12 || password.length > 72) {
    return reply(req, 400, { error: "PASSWORD_MUST_BE_12_TO_72_CHARACTERS" });
  }
  if (!["user", "viewer", "manager", "admin"].includes(role)) {
    return reply(req, 400, { error: "INVALID_ROLE" });
  }
  if (role === "admin" && caller.role !== "owner") {
    return reply(req, 403, { error: "ONLY_OWNER_CAN_CREATE_ADMIN" });
  }

  const { data: group, error: groupError } = await admin
    .from("sys_user_groups")
    .select("id,is_active,group_code")
    .eq("id", groupId)
    .maybeSingle();
  if (groupError || !group || !group.is_active) {
    return reply(req, 400, { error: "ACTIVE_GROUP_REQUIRED" });
  }
  if (group.group_code === "SYS_OWNERS") {
    return reply(req, 403, { error: "OWNER_GROUP_RESERVED" });
  }

  const { data: allocatedNo, error: numberError } = await admin.rpc("sys_next_user_no");
  if (numberError || typeof allocatedNo !== "number") {
    return reply(req, 500, { error: "USER_NUMBER_ALLOCATION_FAILED" });
  }

  const userNo = allocatedNo;
  const internalEmail = `u${userNo}@users.ofuq-erp.com`;
  const { data: created, error: createError } = await admin.auth.admin.createUser({
    email: internalEmail,
    password,
    email_confirm: true,
    user_metadata: { user_no: userNo, login_type: "numeric_user", display_name: displayName },
  });
  if (createError || !created.user) {
    return reply(req, 409, { error: createError?.message ?? "AUTH_USER_CREATE_FAILED" });
  }

  const { error: insertError } = await admin.from("sys_users").insert({
    user_no: userNo,
    auth_user_id: created.user.id,
    group_id: groupId,
    display_name: displayName,
    role,
    is_active: true,
  });
  if (insertError) {
    await admin.auth.admin.deleteUser(created.user.id);
    return reply(req, 500, { error: "SYSTEM_USER_INSERT_FAILED", detail: insertError.message });
  }

  const { error: auditError } = await admin.from("sys_audit_monitors").insert({
    actor_auth_user_id: authData.user.id,
    actor_user_no: caller.user_no,
    event_code: "USER_CREATED",
    entity_type: "sys_users",
    entity_id: String(userNo),
    details: { user_no: userNo, role, group_id: groupId, login_type: "numeric_user" },
  });
  if (auditError) {
    await admin.from("sys_users").delete().eq("auth_user_id", created.user.id);
    await admin.auth.admin.deleteUser(created.user.id);
    return reply(req, 500, { error: "USER_AUDIT_FAILED" });
  }

  return reply(req, 200, { success: true, user_no: userNo, role, login_type: "numeric_user" });
});
