import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2.49.1";

const cors = (req: Request) => ({
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": req.headers.get("Access-Control-Request-Headers") || "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Access-Control-Max-Age": "86400",
  "Vary": "Origin",
});
const reply = (req: Request, status: number, body: Record<string, unknown>) =>
  new Response(JSON.stringify(body), { status, headers: { ...cors(req), "Content-Type": "application/json" } });

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response(null, { status: 204, headers: cors(req) });
  if (req.method !== "POST") return reply(req, 405, { error: "METHOD_NOT_ALLOWED" });
  const url = Deno.env.get("SUPABASE_URL"), serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  const anonKey = Deno.env.get("SUPABASE_ANON_KEY"), authHeader = req.headers.get("Authorization") || "";
  if (!url || !serviceKey || !anonKey || !authHeader.startsWith("Bearer ")) return reply(req, 401, { error: "AUTH_REQUIRED" });

  const auth = createClient(url, anonKey, { global: { headers: { Authorization: authHeader } }, auth: { persistSession: false } });
  const admin = createClient(url, serviceKey, { auth: { persistSession: false } });
  const { data: authData, error: authError } = await auth.auth.getUser();
  if (authError || !authData.user) return reply(req, 401, { error: "AUTH_REQUIRED" });

  const { data: control, error: controlError } = await admin.from("erp_platform_control")
    .select("owner_user_id").eq("singleton", true).maybeSingle();
  if (controlError || !control?.owner_user_id) return reply(req, 503, { error: "PLATFORM_OWNER_NOT_CONFIGURED" });
  if (authData.user.id === control.owner_user_id) return reply(req, 200, { is_owner: true, active: true });

  const { data: access, error: accessError } = await admin.from("erp_user_access")
    .select("workspace_id,role,permissions,group_id").eq("user_id", authData.user.id).maybeSingle();
  if (accessError || !access?.workspace_id) return reply(req, 403, { error: "WORKSPACE_ACCESS_NOT_FOUND" });

  const effectivePermissions: Record<string, boolean> = {};
  const direct = access.permissions && typeof access.permissions === "object" ? access.permissions as Record<string, unknown> : {};
  for (const [key, allowed] of Object.entries(direct)) if (allowed === true) effectivePermissions[key] = true;
  if (access.group_id) {
    const { data: group, error: groupError } = await admin.from("erp_user_groups")
      .select("id").eq("id", access.group_id).eq("workspace_id", access.workspace_id)
      .eq("is_active", true).maybeSingle();
    if (groupError) return reply(req, 503, { error: "PERMISSION_DATA_UNAVAILABLE" });
    if (group) {
      const { data: groupPermissions, error: permissionsError } = await admin.from("erp_group_permissions")
        .select("permission_key,is_allowed").eq("group_id", access.group_id);
      if (permissionsError) return reply(req, 503, { error: "PERMISSION_DATA_UNAVAILABLE" });
      for (const item of groupPermissions || []) if (item.is_allowed) effectivePermissions[item.permission_key] = true;
    }
  }
  const { data: overrides, error: overrideError } = await admin.from("erp_user_permission_overrides")
    .select("permission_key,is_allowed").eq("workspace_id", access.workspace_id).eq("user_id", authData.user.id);
  if (overrideError) return reply(req, 503, { error: "PERMISSION_DATA_UNAVAILABLE" });
  for (const item of overrides || []) {
    if (item.is_allowed) effectivePermissions[item.permission_key] = true;
    else delete effectivePermissions[item.permission_key];
  }

  const { data: license, error: licenseError } = await admin.from("erp_company_licenses")
    .select("starts_at,expires_at,pos_limit,is_suspended")
    .eq("workspace_id", access.workspace_id).maybeSingle();
  if (licenseError) return reply(req, 503, { error: "LICENSE_STATUS_UNAVAILABLE" });
  const now = Date.now();
  const active = !!license && !license.is_suspended &&
    now >= Date.parse(license.starts_at) && now < Date.parse(license.expires_at);
  const { count: activePoints, error: pointsError } = await admin.from("erp_pos_points")
    .select("id", { count: "exact", head: true })
    .eq("workspace_id", access.workspace_id).eq("is_active", true);
  if (pointsError) return reply(req, 503, { error: "LICENSE_STATUS_UNAVAILABLE" });
  return reply(req, 200, {
    is_owner: false,
    active,
    starts_at: license?.starts_at ?? null,
    expires_at: license?.expires_at ?? null,
    pos_limit: license?.pos_limit ?? 0,
    active_pos_points: activePoints ?? 0,
    suspended: license?.is_suspended ?? false,
    effective_permissions: effectivePermissions,
  });
});
