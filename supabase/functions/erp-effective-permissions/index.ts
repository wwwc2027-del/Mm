import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "npm:@supabase/supabase-js@2.49.1";

const cors = (req: Request) => ({
  "Access-Control-Allow-Origin": req.headers.get("Origin") || "*",
  "Access-Control-Allow-Headers": req.headers.get("Access-Control-Request-Headers") || "authorization, apikey, content-type, x-client-info",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Vary": "Origin",
});
const reply = (req: Request, body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { ...cors(req), "Content-Type": "application/json" } });

const legacyPermissionKeys = [
  "dashboard","stores","purchases","sales","hr","assets","projects","manufacturing",
  "backup","settings","accounting","reports","audit","users",
  "stock_issue_view","stock_issue_create","stock_issue_edit","stock_issue_delete",
  "stock_issue_print","stock_issue_post","stock_issue_unpost","stock_issue_manage_accounts",
];

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response(null, { status: 204, headers: cors(req) });
  if (req.method !== "POST") return reply(req, { error: "Method not allowed" }, 405);
  const url = Deno.env.get("SUPABASE_URL");
  const anon = Deno.env.get("SUPABASE_ANON_KEY");
  const service = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  const authHeader = req.headers.get("Authorization") || "";
  if (!url || !anon || !service || !authHeader.startsWith("Bearer ")) return reply(req, { error: "Authentication required" }, 401);

  const auth = createClient(url, anon, { global: { headers: { Authorization: authHeader } }, auth: { persistSession: false, autoRefreshToken: false } });
  const { data: userData, error: authError } = await auth.auth.getUser();
  const user = userData?.user;
  if (authError || !user) return reply(req, { error: "Invalid session" }, 401);

  const admin = createClient(url, service, { auth: { persistSession: false, autoRefreshToken: false } });
  const { data: access, error: accessError } = await admin.from("erp_user_access")
    .select("role,permissions,permissions_enforced,workspace_id,group_id,is_active")
    .eq("user_id", user.id).maybeSingle();
  if (accessError || !access) return reply(req, { error: "ERP access record not found" }, 403);
  if (access.is_active === false) return reply(req, { error: "ACCOUNT_INACTIVE" }, 403);

  const { data: control, error: controlError } = await admin.from("erp_platform_control")
    .select("owner_user_id").eq("singleton", true).maybeSingle();
  if (controlError || !control?.owner_user_id) return reply(req, { error: "PLATFORM_OWNER_NOT_CONFIGURED" }, 503);
  const isPlatformOwner = user.id === control.owner_user_id;
  const isAdmin = access.role === "admin";
  const { data: catalog, error: catalogError } = await admin.from("erp_screen_permission_catalog")
    .select("permission_key").eq("is_active", true);
  if (catalogError) return reply(req, { error: "PERMISSION_CATALOG_LOOKUP_FAILED" }, 500);
  const allPermissionKeys = [...new Set(["dashboard", "stock_issue_manage_accounts", ...legacyPermissionKeys,
    ...(catalog || []).map((row) => row.permission_key)])];
  const allowedPermissionKeys = new Set(allPermissionKeys);

  // Owner identity is derived only from the protected platform-control row.
  if (isPlatformOwner || (isAdmin && access.permissions_enforced !== true)) {
    const permissions = Object.fromEntries(allPermissionKeys.map((key) => [key, true]));
    return reply(req, { role: access.role, permissions, group_id: access.group_id || null, is_platform_owner: isPlatformOwner });
  }

  const effective: Record<string, boolean> = { dashboard: true };
  const legacyDirect = access.permissions && typeof access.permissions === "object" && !Array.isArray(access.permissions)
    ? access.permissions as Record<string, unknown> : {};

  // Apply group grants first. Individual user grants/denials must take precedence.
  if (access.group_id) {
    const { data: group, error: groupError } = await admin.from("erp_user_groups")
      .select("id").eq("id", access.group_id).eq("workspace_id", access.workspace_id).eq("is_active", true).maybeSingle();
    if (groupError) return reply(req, { error: "GROUP_PERMISSION_LOOKUP_FAILED" }, 500);
    if (group) {
      const { data: normalizedGroupPermissions, error: normalizedGroupError } = await admin.from("erp_group_screen_permissions")
        .select("permission_key,is_allowed").eq("workspace_id", access.workspace_id).eq("group_id", group.id);
      if (normalizedGroupError) return reply(req, { error: "GROUP_PERMISSION_LOOKUP_FAILED" }, 500);
      const { data: legacyGroupPermissions, error: legacyGroupError } = await admin.from("erp_group_permissions")
        .select("permission_key,is_allowed").eq("group_id", group.id);
      if (legacyGroupError) return reply(req, { error: "GROUP_PERMISSION_LOOKUP_FAILED" }, 500);
      for (const row of [...(legacyGroupPermissions || []), ...(normalizedGroupPermissions || [])]) {
        if (!allowedPermissionKeys.has(row.permission_key)) continue;
        if (row.is_allowed === false) delete effective[row.permission_key];
        else if (row.is_allowed === true) effective[row.permission_key] = true;
      }
    }
  }

  // Legacy direct grants and normalized direct rows override group permissions.
  for (const [key, value] of Object.entries(legacyDirect)) {
    if (!allowedPermissionKeys.has(key)) continue;
    if (value === false) delete effective[key];
    else if (value === true) effective[key] = true;
  }
  const { data: directRows, error: directError } = await admin.from("erp_user_screen_permissions")
    .select("permission_key,is_allowed").eq("workspace_id", access.workspace_id).eq("user_id", user.id);
  if (directError) return reply(req, { error: "USER_PERMISSION_LOOKUP_FAILED" }, 500);
  for (const row of directRows || []) {
    if (!allowedPermissionKeys.has(row.permission_key)) continue;
    if (row.is_allowed === false) delete effective[row.permission_key];
    else if (row.is_allowed === true) effective[row.permission_key] = true;
  }

  const { data: overrides, error: overrideError } = await admin.from("erp_user_permission_overrides")
    .select("permission_key,is_allowed").eq("workspace_id", access.workspace_id).eq("user_id", user.id);
  if (overrideError) return reply(req, { error: "USER_OVERRIDE_LOOKUP_FAILED" }, 500);
  for (const row of overrides || []) {
    if (!allowedPermissionKeys.has(row.permission_key)) continue;
    if (row.is_allowed === false) delete effective[row.permission_key];
    else if (row.is_allowed === true) effective[row.permission_key] = true;
  }
  effective.dashboard = true;
  return reply(req, { role: access.role, permissions: effective, group_id: access.group_id || null, is_platform_owner: false });
});