import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2.49.1";

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

function reply(status: number, body: Record<string, unknown>) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...cors, "Content-Type": "application/json" },
  });
}

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  if (req.method !== "POST") return reply(405, { error: "METHOD_NOT_ALLOWED" });

  const url = Deno.env.get("SUPABASE_URL");
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  const authHeader = req.headers.get("Authorization");
  if (!url || !serviceKey || !authHeader) return reply(500, { error: "SERVER_CONFIGURATION_ERROR" });

  const admin = createClient(url, serviceKey, { auth: { persistSession: false } });
  const callerClient = createClient(url, Deno.env.get("SUPABASE_ANON_KEY") ?? "", {
    global: { headers: { Authorization: authHeader } },
    auth: { persistSession: false },
  });

  const { data: authData, error: authError } = await callerClient.auth.getUser();
  if (authError || !authData.user) return reply(401, { error: "AUTH_REQUIRED" });

  const { data: caller, error: callerError } = await admin
    .from("sys_users")
    .select("user_no, role, is_active")
    .eq("auth_user_id", authData.user.id)
    .maybeSingle();

  if (callerError || !caller || !caller.is_active || !["owner", "admin"].includes(caller.role)) {
    return reply(403, { error: "ADMIN_REQUIRED" });
  }

  let body: { email?: string; display_name?: string; group_id?: string; role?: string };
  try { body = await req.json(); } catch { return reply(400, { error: "INVALID_JSON" }); }

  const email = String(body.email ?? "").trim().toLowerCase();
  const displayName = String(body.display_name ?? "").trim();
  const groupId = String(body.group_id ?? "");
  const role = String(body.role ?? "user");
  if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email) || !displayName || !groupId) {
    return reply(400, { error: "EMAIL_NAME_AND_GROUP_REQUIRED" });
  }
  if (!["user", "viewer", "manager", "admin"].includes(role)) return reply(400, { error: "INVALID_ROLE" });
  if (role === "admin" && caller.role !== "owner") return reply(403, { error: "ONLY_OWNER_CAN_CREATE_ADMIN" });

  const { data: group, error: groupError } = await admin
    .from("sys_user_groups").select("id,is_active,group_code").eq("id", groupId).maybeSingle();
  if (groupError || !group || !group.is_active) return reply(400, { error: "ACTIVE_GROUP_REQUIRED" });
  if (group.group_code === "SYS_OWNERS" && role !== "admin") return reply(403, { error: "OWNER_GROUP_RESERVED" });

  const { data: invite, error: inviteError } = await admin.auth.admin.inviteUserByEmail(email, {
    data: { display_name: displayName },
  });
  if (inviteError || !invite.user) return reply(400, { error: inviteError?.message ?? "INVITE_FAILED" });

  const { data: nextNo, error: numberError } = await admin.rpc("sys_next_user_no");
  if (numberError || typeof nextNo !== "number") {
    await admin.auth.admin.deleteUser(invite.user.id);
    return reply(500, { error: "USER_NUMBER_ALLOCATION_FAILED" });
  }

  const { error: insertError } = await admin.from("sys_users").insert({
    user_no: nextNo,
    auth_user_id: invite.user.id,
    group_id: groupId,
    display_name: displayName,
    role,
    is_active: true,
  });
  if (insertError) {
    await admin.auth.admin.deleteUser(invite.user.id);
    return reply(500, { error: insertError.message });
  }

  await admin.from("sys_audit_monitors").insert({
    actor_auth_user_id: authData.user.id,
    actor_user_no: caller.user_no,
    event_code: "USER_INVITED",
    entity_type: "sys_users",
    entity_id: String(nextNo),
    details: { email, role, group_id: groupId },
  });

  return reply(200, { success: true, user_no: nextNo, invited: true });
});