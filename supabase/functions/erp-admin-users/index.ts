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
  "dashboard", "stores", "purchases", "sales", "hr",
  "assets", "projects", "manufacturing", "backup", "settings", "accounting", "reports", "audit", "users",
  "stock_issue_view", "stock_issue_create", "stock_issue_edit", "stock_issue_delete",
  "stock_issue_print", "stock_issue_post", "stock_issue_unpost",
]);
function normalizePermissions(value: unknown): Record<string, boolean> {
  const source = value && typeof value === "object" && !Array.isArray(value)
    ? value as Record<string, unknown> : {};
  const clean: Record<string, boolean> = { dashboard: true };
  for (const [key, enabled] of Object.entries(source)) {
    if (allowedPermissionKeys.has(key) && enabled === true) clean[key] = true;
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

  // Prefer the caller's explicit administrator access row. The workspace-owner
  // lookup can be denied by workspace RLS even when the caller has a valid
  // administrator access row, so it must not block this normal path.
  const { data: access, error: accessError } = await admin
    .from("erp_user_access")
    .select("role, workspace_id")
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
  if (!isPlatformOwner && access?.role !== "admin") {
    return json(req, { error: "Administrator permission required" }, 403);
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
      .select("user_id, role, permissions, created_at, updated_at")
      .eq("user_id", userId)
      .eq("workspace_id", workspaceId)
      .maybeSingle();
    if (targetError) return json(req, { error: targetError.message }, 400);
    if (!target || target.user_id === platformOwnerId || target.role !== "user") return json(req, { error: "Target user not found or cannot be modified" }, 404);
    return json(req, { user_id: target.user_id, role: target.role, permissions: normalizePermissions(target.permissions), created_at: target.created_at, updated_at: target.updated_at });
  }

  if (body.action === "create_user" || body.action === "create_admin") {
    const password = String(body.password || "");
    const role = body.action === "create_admin" ? "admin" : "user";
    const permissions = role === "admin"
      ? Object.fromEntries([...allowedPermissionKeys].map((key) => [key, true]))
      : normalizePermissions(body.permissions);
    if (password.length < 12) return json(req, { error: "كلمة المرور يجب ألا تقل عن 12 حرفاً" }, 400);
    const { data: numberData, error: numberError } = await admin.rpc("erp_allocate_user_no");
    if (numberError || !numberData) {
      console.error("erp-admin-users number allocation failed", numberError?.message);
      return json(req, { error: "تعذر تخصيص رقم مستخدم جديد" }, 500);
    }
    const userNo = Number(numberData);
    if (!Number.isSafeInteger(userNo) || userNo < 1) return json(req, { error: "Invalid allocated user number" }, 500);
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
    const { error: insertError } = await admin.from("erp_user_access").insert({
      user_id: created.user.id, user_no: userNo, workspace_id: workspaceId, role, permissions,
    });
    if (insertError) {
      await admin.auth.admin.deleteUser(created.user.id);
      return json(req, { error: "تعذر حفظ صلاحيات المستخدم؛ تم التراجع عن إنشاء الحساب." }, 500);
    }
    const { error: auditError } = await admin.from("erp_audit_log").insert({
      actor_id: caller.id, target_user_id: created.user.id,
      action: role === "admin" ? "admin_user_created" : "user_created", details: { user_no: userNo, role, permissions },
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
    const permissions = normalizePermissions(body.permissions);
    if (!userId || !permissions || typeof permissions !== "object" || Array.isArray(permissions))
      return json(req, { error: "User and permissions are required" }, 400);
    const { data: target } = await admin.from("erp_user_access").select("role, permissions").eq("user_id", userId).eq("workspace_id", workspaceId).maybeSingle();
    if (!target || userId === platformOwnerId || target.role !== "user") return json(req, { error: "Target user not found or cannot be modified" }, 404);
    const { error: updateError } = await admin.from("erp_user_access")
      .update({ permissions, updated_at: new Date().toISOString() }).eq("user_id", userId).eq("workspace_id", workspaceId);
    if (updateError) return json(req, { error: updateError.message }, 400);
    const { error: auditError } = await admin.from("erp_audit_log").insert({
      actor_id: caller.id, target_user_id: userId,
      action: "permissions_updated", details: { permissions },
    });
    if (auditError) {
      const { error: rollbackError } = await admin.from("erp_user_access")
        .update({ permissions: target.permissions, updated_at: new Date().toISOString() })
        .eq("user_id", userId).eq("workspace_id", workspaceId);
      if (rollbackError)
        return json(req, { error: "Audit logging failed and permission rollback needs administrator review" }, 500);
      return json(req, { error: "Audit logging failed; permission changes were rolled back" }, 500);
    }
    return json(req, { user_id: userId, permissions });
  }

  if (body.action === "set_role") {
    const userId = String(body.user_id || "");
    const nextRole = String(body.role || "");
    if (!userId || !["user", "admin"].includes(nextRole)) {
      return json(req, { error: "Invalid user or role" }, 400);
    }
    if (userId === platformOwnerId) return json(req, { error: "OWNER_ACCOUNT_PROTECTED" }, 403);
    const { data: target, error: targetError } = await admin.from("erp_user_access")
      .select("role").eq("user_id", userId).eq("workspace_id", workspaceId).maybeSingle();
    if (targetError || !target) return json(req, { error: "Target user not found" }, 404);
    if (target.role === "admin" && !isPlatformOwner) {
      return json(req, { error: "ONLY_OWNER_CAN_MODIFY_ADMIN_USERS" }, 403);
    }
    const { error: updateError } = await admin.from("erp_user_access")
      .update({ role: nextRole, updated_at: new Date().toISOString() })
      .eq("user_id", userId).eq("workspace_id", workspaceId);
    if (updateError) return json(req, { error: updateError.message }, 400);
    const { error: auditError } = await admin.from("erp_audit_log").insert({
      actor_id: caller.id, target_user_id: userId,
      action: nextRole === "admin" ? "user_promoted_to_admin" : "admin_demoted_to_user",
      details: { previous_role: target.role, role: nextRole },
    });
    if (auditError) {
      await admin.from("erp_user_access").update({ role: target.role, updated_at: new Date().toISOString() })
        .eq("user_id", userId).eq("workspace_id", workspaceId);
      return json(req, { error: "Audit logging failed; role change was rolled back" }, 500);
    }
    return json(req, { success: true, role: nextRole });
  }

  if (body.action === "list_users") {
    const { data, error } = await admin.from("erp_user_access")
      .select("user_id, user_no, role, permissions, workspace_id, created_at, updated_at")
      .eq("workspace_id", workspaceId)
      .neq("user_id", platformOwnerId)
      .order("created_at");
    if (error) return json(req, { error: error.message }, 400);
    return json(req, { users: data || [] });
  }

  return json(req, { error: "Unsupported action" }, 400);
});