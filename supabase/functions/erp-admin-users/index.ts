import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "npm:@supabase/supabase-js@2.49.1";

const corsHeaders = (req: Request) => ({
  "Access-Control-Allow-Origin": "*",
  // Reflect the browser's requested headers so supabase-js version-specific
  // headers do not fail preflight when the SDK changes.
  "Access-Control-Allow-Headers": req.headers.get("Access-Control-Request-Headers")
    || "authorization, x-client-info, apikey, content-type, x-supabase-api-version",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Access-Control-Max-Age": "86400",
  "Vary": "Origin",
});
const json = (req: Request, body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { ...corsHeaders(req), "Content-Type": "application/json" } });

const allowedPermissionKeys = new Set([
  "dashboard", "dashboard_view", "menu_system_setup_view", "menu_system_admin_view", "menu_general_ledger_view", "menu_inventory_view", "menu_suppliers_view", "menu_customers_view", "menu_sales_view", "menu_purchases_view", "menu_hr_view", "menu_assets_view", "menu_projects_view", "menu_manufacturing_view", "menu_reports_view", "stores", "purchases", "sales", "hr",
  "assets", "projects", "manufacturing", "backup", "settings", "accounting", "reports", "audit", "users",
  "stock_issue_view", "stock_issue_create", "stock_issue_edit", "stock_issue_delete",
  "stock_issue_print", "stock_issue_post", "stock_issue_unpost", "stock_issue_manage_accounts",
]);
for (const module of ["stores","purchases","sales","accounting","reports","hr","assets","projects","manufacturing","backup","settings","users","branches","user_groups","accounts","customers","suppliers","inventory_issue","journal","audit"]) {
  for (const action of ["view","create","edit","delete","post","unpost","print","export"]) allowedPermissionKeys.add(`${module}_${action}`);
}
function normalizePermissions(value: unknown): Record<string, boolean> {
  const source = value && typeof value === "object" && !Array.isArray(value)
    ? value as Record<string, unknown> : {};
  const clean: Record<string, boolean> = { dashboard: true };
  for (const [key, enabled] of Object.entries(source)) {
    if (allowedPermissionKeys.has(key) && typeof enabled === "boolean") clean[key] = enabled;
  }
  return clean;
}

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response(null, { status: 204, headers: corsHeaders(req) });
  if (req.method !== "POST") return json(req, { error: "Method not allowed" }, 405);

  const url = Deno.env.get("SUPABASE_URL");
  const anonKey = Deno.env.get("SUPABASE_ANON_KEY");
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!url || !anonKey || !serviceKey) return json(req, { error: "Server configuration unavailable" }, 500);

  const authHeader = req.headers.get("Authorization") || "";
  if (!authHeader.startsWith("Bearer ")) return json(req, { error: "Authentication required" }, 401);

  const authClient = createClient(url, anonKey, {
    global: { headers: { Authorization: authHeader } },
    auth: { persistSession: false, autoRefreshToken: false },
  });
  const { data: userData, error: userError } = await authClient.auth.getUser();
  const caller = userData?.user;
  if (userError || !caller) return json(req, { error: "Invalid session" }, 401);

  const admin = createClient(url, serviceKey, { auth: { persistSession: false, autoRefreshToken: false } });

  // Keep the server allowlist synchronized with the authoritative active
  // permission catalog. Preserve legacy aliases while accepting every active
  // screen/action key shown by IASADM005.
  const { data: catalogRows, error: catalogError } = await admin
    .from("erp_screen_permission_catalog")
    .select("permission_key")
    .eq("is_active", true);
  if (catalogError || !catalogRows) {
    console.error("erp-admin-users permission catalog lookup failed", catalogError?.message);
    return json(req, { error: "PERMISSION_CATALOG_UNAVAILABLE" }, 503);
  }
  for (const row of catalogRows) {
    if (typeof row.permission_key === "string" && row.permission_key.length > 0) {
      allowedPermissionKeys.add(row.permission_key);
    }
  }

  // Prefer the caller's explicit administrator access row. The workspace-owner
  // lookup can be denied by workspace RLS even when the caller has a valid
  // administrator access row, so it must not block this normal path.
  const { data: access, error: accessError } = await admin
    .from("erp_user_access")
    .select("role, workspace_id, is_active, permissions_enforced")
    .eq("user_id", caller.id)
    .eq("role", "admin")
    .order("created_at", { ascending: true })
    .limit(1)
    .maybeSingle();
  if (accessError) {
    console.error("erp-admin-users access lookup failed", { code: accessError.code, message: accessError.message });
    return json(req, { error: "Could not verify administrator access", detail: accessError.message }, 500);
  }

  let workspaceId = access?.workspace_id || null;
  if (!workspaceId) {
    const { data: ownedWorkspace, error: ownerLookupError } = await admin
      .from("erp_workspaces")
      .select("id")
      .eq("owner_id", caller.id)
      .order("created_at", { ascending: true })
      .limit(1)
      .maybeSingle();
    if (ownerLookupError) {
      console.error("erp-admin-users owner lookup failed", { code: ownerLookupError.code, message: ownerLookupError.message });
      return json(req, { error: "Could not verify workspace ownership", detail: ownerLookupError.message }, 500);
    }
    workspaceId = ownedWorkspace?.id || null;
  }

  if (!workspaceId) {
    console.warn("erp-admin-users denied: no owner workspace or admin access row", { user_id: caller.id });
    return json(req, { error: "Administrator permission required" }, 403);
  }

  // Resolve the protected platform owner from the server-only control row.
  // Never include this identifier in any response to non-owner callers.
  const { data: platformControl, error: platformControlError } = await admin
    .from("erp_platform_control")
    .select("owner_user_id")
    .eq("singleton", true)
    .maybeSingle();
  if (platformControlError || !platformControl?.owner_user_id) {
    console.error("erp-admin-users platform owner verification failed", platformControlError?.message);
    return json(req, { error: "Platform owner protection is not configured" }, 503);
  }
  const platformOwnerId = String(platformControl.owner_user_id);
  const isPlatformOwner = caller.id === platformOwnerId;
  if (!isPlatformOwner && (access?.role !== "admin" || access?.is_active === false || access?.permissions_enforced === true)) {
    return json(req, { error: "Administrator permission required" }, 403);
  }
  if (!isPlatformOwner) {
    const { data: license, error: licenseError } = await admin.from("erp_company_licenses")
      .select("starts_at,expires_at,is_suspended").eq("workspace_id", workspaceId).maybeSingle();
    const now = Date.now();
    const active = !!license && !license.is_suspended &&
      now >= Date.parse(license.starts_at) && now < Date.parse(license.expires_at);
    if (licenseError || !active) return json(req, { error: "COMPANY_LICENSE_EXPIRED_OR_INACTIVE" }, 403);
  }

  let body: Record<string, unknown>;
  try { body = await req.json(); } catch { return json(req, { error: "Invalid JSON" }, 400); }

  // Only the protected platform owner may switch the tenant workspace context.
  const requestedWorkspaceId = String(body.workspace_id || "");
  if (requestedWorkspaceId) {
    if (!isPlatformOwner) return json(req, { error: "PLATFORM_OWNER_ONLY" }, 403);
    const { data: requestedWorkspace, error: requestedWorkspaceError } = await admin
      .from("erp_workspaces").select("id").eq("id", requestedWorkspaceId).maybeSingle();
    if (requestedWorkspaceError || !requestedWorkspace) return json(req, { error: "COMPANY_NOT_FOUND" }, 404);
    workspaceId = requestedWorkspaceId;
  }

  if (body.action === "get_permissions") {
    const userId = String(body.user_id || "");
    if (!userId) return json(req, { error: "User is required" }, 400);
    const { data: target, error: targetError } = await admin
      .from("erp_user_access")
      .select("user_id, role, permissions, group_id, is_active, created_at, updated_at")
      .eq("user_id", userId)
      .eq("workspace_id", workspaceId)
      .maybeSingle();
    if (targetError) return json(req, { error: targetError.message }, 400);
    if (!target || target.user_id === platformOwnerId || (target.role !== "user" && target.role !== "admin") || (target.role === "admin" && !isPlatformOwner && userId !== caller.id)) return json(req, { error: "Target user not found or cannot be modified" }, 404);
    const { data: overrides, error: overridesError } = await admin.from("erp_user_permission_overrides")
      .select("permission_key,is_allowed").eq("workspace_id", workspaceId).eq("user_id", userId);
    if (overridesError) return json(req, { error: "USER_OVERRIDE_READ_FAILED" }, 500);
    return json(req, { user_id: target.user_id, role: target.role, group_id: target.group_id,
      permissions: normalizePermissions(target.permissions),
      overrides: Object.fromEntries((overrides || []).map((x) => [x.permission_key, x.is_allowed])),
      is_active: target.is_active !== false, created_at: target.created_at, updated_at: target.updated_at });
  }

  if (body.action === "create_user" || body.action === "create_admin") {
    const password = String(body.password || "");
    const role = body.action === "create_admin" ? "admin" : "user";
    if (role === "admin" && !isPlatformOwner) {
      return json(req, { error: "ONLY_PLATFORM_OWNER_CAN_CREATE_ADMINS" }, 403);
    }
    const permissions = role === "admin"
      ? Object.fromEntries([...allowedPermissionKeys].map((key) => [key, true]))
      : normalizePermissions(body.permissions);
    if (!/^[0-9٠-٩۰-۹]{6,}$/.test(password)) return json(req, { error: "كلمة المرور يجب أن تتكون من 6 أرقام على الأقل" }, 400);
    const { data: numberData, error: numberError } = await admin.rpc("erp_allocate_user_no");
    if (numberError || !numberData) {
      console.error("erp-admin-users number allocation failed", numberError?.message);
      return json(req, { error: "تعذر تخصيص رقم مستخدم جديد" }, 500);
    }
    const userNo = Number(numberData);
    if (!Number.isSafeInteger(userNo) || userNo < 1) return json(req, { error: "Invalid allocated user number" }, 500);
    // Defense in depth: the platform owner's reserved numeric identity must
    // never be issued through the ordinary company-user creation flow.
    if (userNo === 900000001) {
      console.error("erp-admin-users allocator returned reserved platform owner number");
      return json(req, { error: "تعذر تخصيص رقم المستخدم؛ الرقم محجوز لإدارة المنصة." }, 503);
    }
    const email = `u${userNo}@users.ofuq-erp.com`;
    const { data: created, error: createError } = await admin.auth.admin.createUser({
      email, password, email_confirm: true,
      user_metadata: { user_no: userNo, login_type: "numeric_user" },
    });
    if (createError || !created.user) {
      const message = createError?.message || "User creation failed";
      const duplicate = /already registered|already exists|email_exists|user already/i.test(message);
      if (duplicate) return json(req, { error: "تعذر إنشاء الحساب بسبب تعارض في رقم المستخدم. أعد المحاولة." }, 409);
      console.error("erp-admin-users createUser failed", { code: createError?.code, message });
      return json(req, { error: "تعذر إنشاء الحساب في خدمة المصادقة: " + message }, 400);
    }
    const requestedBranchId = body.branch_id ? String(body.branch_id) : null;
    if (requestedBranchId) {
      const { data: branch } = await admin.from("erp_branches").select("id").eq("id", requestedBranchId).eq("workspace_id", workspaceId).eq("is_active", true).maybeSingle();
      if (!branch) { await admin.auth.admin.deleteUser(created.user.id); return json(req, { error: "ACTIVE_BRANCH_REQUIRED" }, 400); }
    }
    const { error: insertError } = await admin.from("erp_user_access").insert({
      user_id: created.user.id, user_no: userNo, workspace_id: workspaceId, role, permissions, branch_id: requestedBranchId,
    });
    if (insertError) {
      await admin.auth.admin.deleteUser(created.user.id);
      return json(req, { error: "تعذر حفظ صلاحيات المستخدم؛ تم التراجع عن إنشاء الحساب." }, 500);
    }
    const { error: auditError } = await admin.from("erp_audit_log").insert({
      workspace_id: workspaceId, actor_id: caller.id, target_user_id: created.user.id,
      action: role === "admin" ? "admin_user_created" : "user_created",
      screen_key: "users", operation_type: "create_user",
      after_data: { user_no: userNo, role, permissions, branch_id: requestedBranchId },
      details: { user_no: userNo, role, permissions },
    });
    if (auditError) {
      const { error: accessRollbackError } = await admin.from("erp_user_access")
        .delete().eq("user_id", created.user.id).eq("workspace_id", workspaceId);
      const { error: userRollbackError } = await admin.auth.admin.deleteUser(created.user.id);
      if (accessRollbackError || userRollbackError)
        return json(req, { error: "فشل سجل التدقيق وتعذر التراجع الكامل؛ يلزم فحص المدير." }, 500);
      return json(req, { error: "فشل سجل التدقيق وتم التراجع عن إنشاء المستخدم." }, 500);
    }
    return json(req, { user_id: created.user.id, user_no: userNo, role, permissions });
  }

  if (body.action === "set_permissions") {
    const userId = String(body.user_id || "");
    if (!userId || userId === platformOwnerId) return json(req, { error: "OWNER_ACCOUNT_PROTECTED" }, 403);
    const raw = body.permissions && typeof body.permissions === "object" && !Array.isArray(body.permissions)
      ? body.permissions as Record<string, unknown> : null;
    if (!raw || Object.entries(raw).some(([key, value]) => !allowedPermissionKeys.has(key) || typeof value !== "boolean"))
      return json(req, { error: "INVALID_PERMISSION_KEY_OR_VALUE" }, 400);
    const { data: target, error: targetError } = await admin.from("erp_user_access")
      .select("role").eq("user_id", userId).eq("workspace_id", workspaceId).maybeSingle();
    if (targetError || !target || (target.role === "admin" && !isPlatformOwner))
      return json(req, { error: "TARGET_USER_NOT_FOUND_OR_PROTECTED" }, 404);
    const permissions = normalizePermissions(raw);
    const { data: currentOverrides, error: overrideReadError } = await admin.from("erp_user_permission_overrides")
      .select("permission_key,is_allowed").eq("workspace_id", workspaceId).eq("user_id", userId);
    if (overrideReadError) return json(req, { error: "USER_OVERRIDE_READ_FAILED" }, 500);
    const overrides = Object.fromEntries((currentOverrides || []).map((row) => [row.permission_key, row.is_allowed]));
    const { error } = await admin.rpc("erp_save_user_permissions", {
      p_workspace_id: workspaceId, p_user_id: userId, p_actor_id: caller.id,
      p_permissions: permissions, p_overrides: overrides,
    });
    if (error) {
      console.error("erp-admin-users permission save failed", { code: error.code, message: error.message });
      return json(req, { error: "PERMISSION_SAVE_FAILED", detail: error.message }, 500);
    }
    return json(req, { user_id: userId, permissions, overrides });
  }

  if (body.action === "set_role") {
    const userId = String(body.user_id || "");
    const nextRole = String(body.role || "");
    if (!userId || !["user", "admin"].includes(nextRole)) {
      return json(req, { error: "Invalid user or role" }, 400);
    }
    if (userId === platformOwnerId) return json(req, { error: "OWNER_ACCOUNT_PROTECTED" }, 403);
    if (nextRole === "admin" && !isPlatformOwner) {
      return json(req, { error: "ONLY_PLATFORM_OWNER_CAN_CREATE_ADMINS" }, 403);
    }
    const { data: target, error: targetError } = await admin.from("erp_user_access")
      .select("role").eq("user_id", userId).eq("workspace_id", workspaceId).maybeSingle();
    if (targetError || !target) return json(req, { error: "Target user not found" }, 404);
    if (target.role === "admin" && !isPlatformOwner && nextRole === "admin") {
      return json(req, { error: "ONLY_OWNER_CAN_MODIFY_ADMIN_USERS" }, 403);
    }
    const { error: updateError } = await admin.from("erp_user_access")
      .update({ role: nextRole, updated_at: new Date().toISOString() })
      .eq("user_id", userId).eq("workspace_id", workspaceId);
    if (updateError) return json(req, { error: updateError.message }, 400);
    const { error: auditError } = await admin.from("erp_audit_log").insert({
      workspace_id: workspaceId, actor_id: caller.id, target_user_id: userId,
      action: nextRole === "admin" ? "user_promoted_to_admin" : "admin_demoted_to_user",
      screen_key: "users", operation_type: "role_change",
      before_data: { role: target.role }, after_data: { role: nextRole },
      details: { previous_role: target.role, role: nextRole },
    });
    if (auditError) {
      await admin.from("erp_user_access").update({ role: target.role, updated_at: new Date().toISOString() })
        .eq("user_id", userId).eq("workspace_id", workspaceId);
      return json(req, { error: "Audit logging failed; role change was rolled back" }, 500);
    }
    return json(req, { success: true, role: nextRole });
  }

  if (body.action === "list_groups") {
    const { data: groups, error: groupsError } = await admin.from("erp_user_groups")
      .select("id,workspace_id,group_name,description,is_active,created_at").eq("workspace_id", workspaceId).order("group_name");
    if (groupsError) return json(req, { error: "GROUP_LIST_FAILED" }, 500);
    const ids = (groups || []).map((g) => g.id);
    const { data: perms, error: permsError } = ids.length
      ? await admin.from("erp_group_permissions").select("group_id,permission_key,is_allowed").in("group_id", ids)
      : { data: [], error: null };
    if (permsError) return json(req, { error: "GROUP_PERMISSION_LIST_FAILED" }, 500);
    return json(req, { groups: (groups || []).map((g) => ({ ...g, permissions: (perms || []).filter((p) => p.group_id === g.id) })) });
  }

  if (body.action === "save_group") {
    const groupId = String(body.group_id || "");
    const groupName = String(body.group_name || "").trim();
    const description = String(body.description || "").trim();
    if (!groupName || groupName.length > 120) return json(req, { error: "GROUP_NAME_REQUIRED" }, 400);
    let previousGroup: Record<string, unknown> | null = null;
    if (groupId) {
      const { data: existing, error: existingError } = await admin.from("erp_user_groups")
        .select("id,group_name,description,is_active").eq("id", groupId).eq("workspace_id", workspaceId).maybeSingle();
      if (existingError || !existing) return json(req, { error: "GROUP_NOT_FOUND" }, 404);
      previousGroup = existing as Record<string, unknown>;
    }
    const payload = { workspace_id: workspaceId, group_name: groupName, description, is_active: body.is_active !== false, updated_at: new Date().toISOString() };
    const result = groupId
      ? await admin.from("erp_user_groups").update(payload).eq("id", groupId).eq("workspace_id", workspaceId).select("id").maybeSingle()
      : await admin.from("erp_user_groups").insert(payload).select("id").single();
    if (result.error || !result.data) return json(req, { error: result.error?.message || "GROUP_SAVE_FAILED" }, 409);
    const groupIdSaved = result.data.id;
    const after = { group_name: groupName, description, is_active: payload.is_active };
    const { error: auditError } = await admin.from("erp_audit_log").insert({
      workspace_id: workspaceId, actor_id: caller.id, action: groupId ? "user_group_updated" : "user_group_created",
      screen_key: "user_groups", operation_type: groupId ? "update" : "create",
      before_data: previousGroup, after_data: after, details: { group_id: groupIdSaved },
    });
    if (auditError) {
      const rollback = groupId
        ? await admin.from("erp_user_groups").update({
            group_name: String(previousGroup?.group_name || ""), description: String(previousGroup?.description || ""),
            is_active: previousGroup?.is_active !== false, updated_at: new Date().toISOString(),
          }).eq("id", groupIdSaved).eq("workspace_id", workspaceId)
        : await admin.from("erp_user_groups").delete().eq("id", groupIdSaved).eq("workspace_id", workspaceId);
      return json(req, { error: "GROUP_AUDIT_FAILED", detail: auditError.message, rollback_failed: !!rollback.error }, 500);
    }
    return json(req, { success: true, group_id: groupIdSaved });
  }

  if (body.action === "set_group_permissions") {
    const groupId = String(body.group_id || "");
    const source = body.permissions && typeof body.permissions === "object" && !Array.isArray(body.permissions)
      ? body.permissions as Record<string, unknown> : {};
    const { data: group, error: groupError } = await admin.from("erp_user_groups")
      .select("id,group_name").eq("id", groupId).eq("workspace_id", workspaceId).maybeSingle();
    if (groupError || !group) return json(req, { error: "GROUP_NOT_FOUND" }, 404);
    const clean: Record<string, boolean> = {};
    for (const [key, value] of Object.entries(source)) {
      if (allowedPermissionKeys.has(key) && typeof value === "boolean") clean[key] = value;
    }
    if (Object.keys(clean).length !== Object.keys(source).length)
      return json(req, { error: "INVALID_PERMISSION_KEY_OR_VALUE" }, 400);
    const { data: oldRows, error: oldError } = await admin.from("erp_group_permissions")
      .select("permission_key,is_allowed").eq("group_id", groupId);
    if (oldError) return json(req, { error: "GROUP_PERMISSION_READ_FAILED" }, 500);
    const previous = Object.fromEntries((oldRows || []).map((row) => [row.permission_key, row.is_allowed]));
    const { data: savedCount, error: saveError } = await admin.rpc("erp_save_group_permissions", {
      p_workspace_id: workspaceId, p_group_id: groupId, p_permissions: clean,
    });
    if (saveError) {
      console.error("erp-admin-users atomic group permission save failed", { code: saveError.code, message: saveError.message });
      return json(req, { error: "GROUP_PERMISSION_SAVE_FAILED", detail: saveError.message }, 500);
    }
    const { error: auditError } = await admin.from("erp_audit_log").insert({
      workspace_id: workspaceId, actor_id: caller.id, action: "group_permissions_updated",
      screen_key: "user_groups", operation_type: "permission_update",
      before_data: { permissions: previous }, after_data: { permissions: clean },
      details: { group_id: groupId, group_name: group.group_name, count: Number(savedCount || 0) },
    });
    if (auditError) {
      const rollback = await admin.rpc("erp_save_group_permissions", {
        p_workspace_id: workspaceId, p_group_id: groupId, p_permissions: previous,
      });
      return json(req, { error: "GROUP_PERMISSION_AUDIT_FAILED", detail: auditError.message, rollback_failed: !!rollback.error }, 500);
    }
    return json(req, { success: true, count: Number(savedCount || 0) });
  }

  if (body.action === "assign_group") {
    const userId = String(body.user_id || "");
    const groupId = body.group_id ? String(body.group_id) : null;
    if (!userId || userId === platformOwnerId) return json(req, { error: "OWNER_ACCOUNT_PROTECTED" }, 403);
    const { data: target } = await admin.from("erp_user_access").select("role,group_id").eq("user_id", userId).eq("workspace_id", workspaceId).maybeSingle();
    if (!target || (target.role === "admin" && !isPlatformOwner)) return json(req, { error: "TARGET_USER_NOT_FOUND_OR_PROTECTED" }, 404);
    if (groupId) {
      const { data: group } = await admin.from("erp_user_groups").select("id").eq("id", groupId).eq("workspace_id", workspaceId).eq("is_active", true).maybeSingle();
      if (!group) return json(req, { error: "ACTIVE_GROUP_REQUIRED" }, 400);
    }
    const { error } = await admin.from("erp_user_access").update({ group_id: groupId, updated_at: new Date().toISOString() })
      .eq("user_id", userId).eq("workspace_id", workspaceId);
    if (error) return json(req, { error: "GROUP_ASSIGNMENT_FAILED" }, 400);
    const { error: auditError } = await admin.from("erp_audit_log").insert({
      workspace_id: workspaceId, actor_id: caller.id, target_user_id: userId,
      action: "user_group_assigned", operation_type: "group_assignment",
      before_data: { group_id: target.group_id }, after_data: { group_id: groupId },
      details: { group_id: groupId },
    });
    if (auditError) {
      const { error: rollbackError } = await admin.from("erp_user_access").update({ group_id: target.group_id, updated_at: new Date().toISOString() })
        .eq("user_id", userId).eq("workspace_id", workspaceId);
      return json(req, { error: "GROUP_AUDIT_FAILED", detail: auditError.message, rollback_failed: !!rollbackError }, 500);
    }
    return json(req, { success: true });
  }

  if (body.action === "save_all_permissions") {
    const userId = String(body.user_id || "");
    if (!userId || userId === platformOwnerId) return json(req, { error: "OWNER_ACCOUNT_PROTECTED" }, 403);
    const { data: target, error: targetError } = await admin.from("erp_user_access")
      .select("role").eq("user_id", userId).eq("workspace_id", workspaceId).maybeSingle();
    if (targetError || !target || (target.role === "admin" && !isPlatformOwner))
      return json(req, { error: "TARGET_USER_NOT_FOUND_OR_PROTECTED" }, 404);
    const rawPermissions = body.permissions && typeof body.permissions === "object" && !Array.isArray(body.permissions)
      ? body.permissions as Record<string, unknown> : {};
    const permissions = normalizePermissions(rawPermissions);
    if (Object.keys(rawPermissions).some((key) => !allowedPermissionKeys.has(key) || typeof rawPermissions[key] !== "boolean"))
      return json(req, { error: "INVALID_PERMISSION_KEY_OR_VALUE" }, 400);
    const source = body.overrides && typeof body.overrides === "object" && !Array.isArray(body.overrides)
      ? body.overrides as Record<string, unknown> : {};
    const overrides: Record<string, boolean> = {};
    for (const [key, value] of Object.entries(source)) {
      if (!allowedPermissionKeys.has(key) || typeof value !== "boolean")
        return json(req, { error: "INVALID_OVERRIDE_KEY_OR_VALUE" }, 400);
      overrides[key] = value;
    }
    const { error } = await admin.rpc("erp_save_user_permissions", {
      p_workspace_id: workspaceId, p_user_id: userId, p_actor_id: caller.id,
      p_permissions: permissions, p_overrides: overrides,
    });
    if (error) {
      console.error("erp-admin-users atomic permission save failed", { code: error.code, message: error.message });
      return json(req, { error: "PERMISSION_SAVE_FAILED", detail: error.message }, 500);
    }
    return json(req, { success: true, user_id: userId, permissions, overrides });
  }

  if (body.action === "set_overrides") {
    const userId = String(body.user_id || "");
    if (!userId || userId === platformOwnerId) return json(req, { error: "OWNER_ACCOUNT_PROTECTED" }, 403);
    const { data: target, error: targetError } = await admin.from("erp_user_access")
      .select("role,permissions").eq("user_id", userId).eq("workspace_id", workspaceId).maybeSingle();
    if (targetError || !target || (target.role === "admin" && !isPlatformOwner))
      return json(req, { error: "TARGET_USER_NOT_FOUND_OR_PROTECTED" }, 404);
    const source = body.permissions && typeof body.permissions === "object" && !Array.isArray(body.permissions)
      ? body.permissions as Record<string, unknown> : {};
    const overrides: Record<string, boolean> = {};
    for (const [key, value] of Object.entries(source)) {
      if (!allowedPermissionKeys.has(key) || typeof value !== "boolean")
        return json(req, { error: "INVALID_OVERRIDE_KEY_OR_VALUE" }, 400);
      overrides[key] = value;
    }
    const basePermissions = target.permissions && typeof target.permissions === "object" && !Array.isArray(target.permissions)
      ? target.permissions as Record<string, unknown> : {};
    const permissions: Record<string, boolean> = {};
    for (const [key, value] of Object.entries(basePermissions)) {
      if (allowedPermissionKeys.has(key) && typeof value === "boolean") permissions[key] = value;
    }
    const { error } = await admin.rpc("erp_save_user_permissions", {
      p_workspace_id: workspaceId, p_user_id: userId, p_actor_id: caller.id,
      p_permissions: permissions, p_overrides: overrides,
    });
    if (error) {
      console.error("erp-admin-users atomic override save failed", { code: error.code, message: error.message });
      return json(req, { error: "USER_OVERRIDE_SAVE_FAILED", detail: error.message }, 500);
    }
    return json(req, { success: true, count: Object.keys(overrides).length });
  }

  if (body.action === "set_user_active") {
    const userId = String(body.user_id || "");
    const isActive = body.is_active === true;
    if (!userId || userId === platformOwnerId) return json(req, { error: "OWNER_ACCOUNT_PROTECTED" }, 403);
    const { data: target, error: targetError } = await admin.from("erp_user_access")
      .select("role,is_active").eq("user_id", userId).eq("workspace_id", workspaceId).maybeSingle();
    if (targetError || !target || (target.role === "admin" && !isPlatformOwner))
      return json(req, { error: "TARGET_USER_NOT_FOUND_OR_PROTECTED" }, 404);
    const { error: updateError } = await admin.from("erp_user_access")
      .update({ is_active: isActive, updated_at: new Date().toISOString() })
      .eq("user_id", userId).eq("workspace_id", workspaceId);
    if (updateError) return json(req, { error: "USER_STATUS_UPDATE_FAILED" }, 500);
    const { error: auditError } = await admin.from("erp_audit_log").insert({
      actor_id: caller.id, target_user_id: userId,
      action: isActive ? "user_activated" : "user_deactivated",
      details: { previous_is_active: target.is_active !== false, is_active: isActive },
    });
    if (auditError) {
      await admin.from("erp_user_access").update({ is_active: target.is_active !== false, updated_at: new Date().toISOString() })
        .eq("user_id", userId).eq("workspace_id", workspaceId);
      return json(req, { error: "Audit logging failed; user status was rolled back" }, 500);
    }
    return json(req, { success: true, is_active: isActive });
  }


  if (body.action === "set_active") {
    const userId = String(body.user_id || "");
    const isActive = body.is_active === true;
    if (!userId || userId === platformOwnerId) return json(req, { error: "OWNER_ACCOUNT_PROTECTED" }, 403);
    const { data: target, error: targetError } = await admin.from("erp_user_access")
      .select("role,is_active,branch_id,group_id").eq("user_id", userId).eq("workspace_id", workspaceId).maybeSingle();
    if (targetError || !target || (target.role === "admin" && !isPlatformOwner))
      return json(req, { error: "TARGET_USER_NOT_FOUND_OR_PROTECTED" }, 404);
    const { error: updateError } = await admin.from("erp_user_access")
      .update({ is_active: isActive, updated_at: new Date().toISOString() })
      .eq("user_id", userId).eq("workspace_id", workspaceId);
    if (updateError) return json(req, { error: "USER_STATUS_UPDATE_FAILED", detail: updateError.message }, 400);
    const { error: auditError } = await admin.from("erp_audit_log").insert({
      workspace_id: workspaceId, actor_id: caller.id, target_user_id: userId,
      action: isActive ? "user_activated" : "user_deactivated",
      operation_type: "status_change", before_data: { is_active: target.is_active !== false },
      after_data: { is_active: isActive }, details: { is_active: isActive },
    });
    if (auditError) {
      await admin.from("erp_user_access").update({ is_active: target.is_active !== false, updated_at: new Date().toISOString() })
        .eq("user_id", userId).eq("workspace_id", workspaceId);
      return json(req, { error: "AUDIT_FAILED_STATUS_ROLLED_BACK" }, 500);
    }
    return json(req, { success: true, is_active: isActive });
  }

  if (body.action === "assign_branch") {
    const userId = String(body.user_id || "");
    const branchId = body.branch_id ? String(body.branch_id) : null;
    if (!userId || userId === platformOwnerId) return json(req, { error: "OWNER_ACCOUNT_PROTECTED" }, 403);
    const { data: target } = await admin.from("erp_user_access").select("role,branch_id")
      .eq("user_id", userId).eq("workspace_id", workspaceId).maybeSingle();
    if (!target || (target.role === "admin" && !isPlatformOwner))
      return json(req, { error: "TARGET_USER_NOT_FOUND_OR_PROTECTED" }, 404);
    if (branchId) {
      const { data: branch } = await admin.from("erp_branches").select("id")
        .eq("id", branchId).eq("workspace_id", workspaceId).eq("is_active", true).maybeSingle();
      if (!branch) return json(req, { error: "ACTIVE_BRANCH_REQUIRED" }, 400);
    }
    const { error } = await admin.from("erp_user_access").update({ branch_id: branchId, updated_at: new Date().toISOString() })
      .eq("user_id", userId).eq("workspace_id", workspaceId);
    if (error) return json(req, { error: "BRANCH_ASSIGNMENT_FAILED", detail: error.message }, 400);
    const { error: auditError } = await admin.from("erp_audit_log").insert({
      workspace_id: workspaceId, actor_id: caller.id, target_user_id: userId,
      action: "user_branch_assigned", operation_type: "branch_assignment",
      before_data: { branch_id: target.branch_id }, after_data: { branch_id: branchId },
      details: { branch_id: branchId },
    });
    if (auditError) {
      const { error: rollbackError } = await admin.from("erp_user_access")
        .update({ branch_id: target.branch_id, updated_at: new Date().toISOString() })
        .eq("user_id", userId).eq("workspace_id", workspaceId);
      return json(req, { error: "BRANCH_AUDIT_FAILED", detail: auditError.message, rollback_failed: !!rollbackError }, 500);
    }
    return json(req, { success: true, branch_id: branchId });
  }

  if (body.action === "list_branches") {
    const { data, error } = await admin.from("erp_branches")
      .select("id,company_id,branch_code,branch_name,accounting_unit_code,is_active,address,phone,settings")
      .eq("workspace_id", workspaceId).order("branch_code");
    if (error) return json(req, { error: "BRANCH_LIST_FAILED", detail: error.message }, 500);
    return json(req, { branches: data || [] });
  }

  if (body.action === "create_company") {
    const companyCode = String(body.company_code || "").trim();
    const companyName = String(body.company_name || "").trim();
    if (!companyCode || !companyName || companyCode.length > 40 || companyName.length > 180)
      return json(req, { error: "COMPANY_CODE_AND_NAME_REQUIRED" }, 400);
    const { data, error } = await admin.from("erp_companies")
      .insert({ workspace_id: workspaceId, company_code: companyCode, company_name: companyName })
      .select("id,company_code,company_name").single();
    if (error) return json(req, { error: "COMPANY_CREATE_FAILED", detail: error.message }, 409);
    const { error: auditError } = await admin.from("erp_audit_log").insert({
      workspace_id: workspaceId, actor_id: caller.id, action: "company_created",
      operation_type: "create", after_data: data, details: data,
    });
    if (auditError) {
      const { error: rollbackError } = await admin.from("erp_companies")
        .delete().eq("id", data.id).eq("workspace_id", workspaceId);
      return json(req, { error: "COMPANY_AUDIT_FAILED", detail: auditError.message, rollback_failed: !!rollbackError }, 500);
    }
    return json(req, { success: true, company: data });
  }

  if (body.action === "create_branch") {
    const companyId = String(body.company_id || "");
    const branchCode = String(body.branch_code || "").trim();
    const branchName = String(body.branch_name || "").trim();
    const accountingUnitCode = String(body.accounting_unit_code || "").trim();
    if (!companyId || !branchCode || !branchName || !accountingUnitCode)
      return json(req, { error: "BRANCH_COMPANY_CODE_NAME_ACCOUNTING_UNIT_REQUIRED" }, 400);
    const { data: company } = await admin.from("erp_companies").select("id")
      .eq("id", companyId).eq("workspace_id", workspaceId).eq("is_active", true).maybeSingle();
    if (!company) return json(req, { error: "ACTIVE_COMPANY_REQUIRED" }, 400);
    const { data, error } = await admin.from("erp_branches").insert({
      workspace_id: workspaceId, company_id: companyId, branch_code: branchCode,
      branch_name: branchName, accounting_unit_code: accountingUnitCode,
      address: String(body.address || ""), phone: String(body.phone || ""),
      created_by: caller.id, updated_by: caller.id,
    }).select("id,company_id,branch_code,branch_name,accounting_unit_code").single();
    if (error) return json(req, { error: "BRANCH_CREATE_FAILED", detail: error.message }, 409);
    const { error: auditError } = await admin.from("erp_audit_log").insert({
      workspace_id: workspaceId, actor_id: caller.id, action: "branch_created",
      operation_type: "create", after_data: data, details: data,
    });
    if (auditError) {
      const { error: rollbackError } = await admin.from("erp_branches")
        .delete().eq("id", data.id).eq("workspace_id", workspaceId);
      return json(req, { error: "BRANCH_AUDIT_FAILED", detail: auditError.message, rollback_failed: !!rollbackError }, 500);
    }
    return json(req, { success: true, branch: data });
  }

  if (body.action === "update_branch") {
    const branchId = String(body.branch_id || "");
    const { data: before } = await admin.from("erp_branches")
      .select("company_id,branch_code,branch_name,accounting_unit_code,address,phone,is_active,settings")
      .eq("id", branchId).eq("workspace_id", workspaceId).maybeSingle();
    if (!before) return json(req, { error: "BRANCH_NOT_FOUND" }, 404);
    const patch: Record<string, unknown> = { updated_by: caller.id, updated_at: new Date().toISOString() };
    for (const key of ["branch_code","branch_name","accounting_unit_code","address","phone","is_active","settings","company_id"]) {
      if (body[key] !== undefined) patch[key] = body[key];
    }
    const { data: after, error } = await admin.from("erp_branches").update(patch)
      .eq("id", branchId).eq("workspace_id", workspaceId)
      .select("company_id,branch_code,branch_name,accounting_unit_code,address,phone,is_active,settings").single();
    if (error) return json(req, { error: "BRANCH_UPDATE_FAILED", detail: error.message }, 400);
    const { error: auditError } = await admin.from("erp_audit_log").insert({
      workspace_id: workspaceId, branch_id: branchId, actor_id: caller.id,
      action: "branch_updated", operation_type: "update", before_data: before, after_data: after,
      details: { before, after },
    });
    if (auditError) {
      const { error: rollbackError } = await admin.from("erp_branches").update({
        company_id: before.company_id, branch_code: before.branch_code, branch_name: before.branch_name,
        accounting_unit_code: before.accounting_unit_code, address: before.address, phone: before.phone,
        is_active: before.is_active, settings: before.settings, updated_at: new Date().toISOString(),
      }).eq("id", branchId).eq("workspace_id", workspaceId);
      return json(req, { error: "BRANCH_AUDIT_FAILED", detail: auditError.message, rollback_failed: !!rollbackError }, 500);
    }
    return json(req, { success: true, branch: after });
  }

  if (body.action === "list_audit") {
    const columns = "id,actor_id,target_user_id,branch_id,screen_key,action,operation_type,before_data,after_data,details,created_at,workspace_id";
    const { data, error } = await admin.from("erp_audit_log")
      .select(columns).eq("workspace_id", workspaceId)
      .order("created_at", { ascending: false }).limit(200);
    if (error) return json(req, { error: "AUDIT_LIST_FAILED", detail: error.message }, 500);
    const { data: members, error: membersError } = await admin.from("erp_user_access")
      .select("user_id").eq("workspace_id", workspaceId);
    if (membersError) return json(req, { error: "AUDIT_MEMBER_SCOPE_FAILED", detail: membersError.message }, 500);
    const memberIds = (members || []).map((member) => member.user_id);
    let legacy: Record<string, unknown>[] = [];
    if (memberIds.length) {
      const { data: legacyRows, error: legacyError } = await admin.from("erp_audit_log")
        .select(columns).is("workspace_id", null).in("actor_id", memberIds)
        .order("created_at", { ascending: false }).limit(200);
      if (legacyError) return json(req, { error: "LEGACY_AUDIT_LIST_FAILED", detail: legacyError.message }, 500);
      legacy = legacyRows || [];
    }
    const entries = [...(data || []), ...legacy]
      .sort((a, b) => Date.parse(String(b.created_at || "")) - Date.parse(String(a.created_at || "")))
      .slice(0, 200);
    return json(req, { entries });
  }

  if (body.action === "list_users") {
    const { data, error } = await admin.from("erp_user_access")
      .select("user_id, user_no, role, permissions, group_id, branch_id, is_active, workspace_id, created_at, updated_at")
      .eq("workspace_id", workspaceId)
      .neq("user_id", platformOwnerId)
      .order("created_at");
    if (error) return json(req, { error: error.message }, 400);
    return json(req, { users: data || [] });
  }

  return json(req, { error: "Unsupported action" }, 400);
});