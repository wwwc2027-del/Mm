import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "npm:@supabase/supabase-js@2.49.1";

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};
const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { ...cors, "Content-Type": "application/json" } });

const allowedPermissionKeys = new Set([
  "dashboard", "stores", "purchases", "sales", "hr",
  "assets", "projects", "manufacturing", "backup", "settings",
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
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  if (req.method !== "POST") return json({ error: "Method not allowed" }, 405);

  const url = Deno.env.get("SUPABASE_URL");
  const anonKey = Deno.env.get("SUPABASE_ANON_KEY");
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!url || !anonKey || !serviceKey) return json({ error: "Server configuration unavailable" }, 500);

  const authHeader = req.headers.get("Authorization") || "";
  if (!authHeader.startsWith("Bearer ")) return json({ error: "Authentication required" }, 401);

  const authClient = createClient(url, anonKey, {
    global: { headers: { Authorization: authHeader } },
    auth: { persistSession: false, autoRefreshToken: false },
  });
  const { data: userData, error: userError } = await authClient.auth.getUser();
  const caller = userData?.user;
  if (userError || !caller) return json({ error: "Invalid session" }, 401);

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
    return json({ error: "Could not verify administrator access", detail: accessError.message }, 500);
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
      return json({ error: "Could not verify workspace ownership", detail: ownerLookupError.message }, 500);
    }
    workspaceId = ownedWorkspace?.id || null;
  }

  if (!workspaceId) {
    console.warn("erp-admin-users denied: no owner workspace or admin access row", { user_id: caller.id });
    return json({ error: "Administrator permission required" }, 403);
  }

  let body: Record<string, unknown>;
  try { body = await req.json(); } catch { return json({ error: "Invalid JSON" }, 400); }

  if (body.action === "get_permissions") {
    const userId = String(body.user_id || "");
    if (!userId) return json({ error: "User is required" }, 400);
    const { data: target, error: targetError } = await admin
      .from("erp_user_access")
      .select("user_id, role, permissions, created_at, updated_at")
      .eq("user_id", userId)
      .eq("workspace_id", workspaceId)
      .maybeSingle();
    if (targetError) return json({ error: targetError.message }, 400);
    if (!target || target.role !== "user") return json({ error: "Target user not found or cannot be modified" }, 404);
    return json({ user_id: target.user_id, role: target.role, permissions: normalizePermissions(target.permissions), created_at: target.created_at, updated_at: target.updated_at });
  }

  if (body.action === "create_user") {
    const email = String(body.email || "").trim().toLowerCase();
    const phone = String(body.phone || "").trim();
    const password = String(body.password || "");
    const permissions = normalizePermissions(body.permissions);
    const validEmail = /^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email);
    const validPhone = /^\+[1-9]\d{7,14}$/.test(phone);
    if ((email && phone) || (!email && !phone) || (email && !validEmail) || (phone && !validPhone))
      return json({ error: "Provide one valid email address or E.164 phone number" }, 400);
    if (password.length < 12) return json({ error: "Password must be at least 12 characters" }, 400);
    const createInput = email
      ? { email, password, email_confirm: true }
      : { phone, password, phone_confirm: true };
    const { data: created, error: createError } = await admin.auth.admin.createUser(createInput);
    if (createError || !created.user) {
      const message = createError?.message || "User creation failed";
      const duplicate = /already registered|already exists|email_exists|user already/i.test(message);
      if (duplicate) return json({ error: "هذا البريد الإلكتروني مسجل مسبقاً في النظام. استخدم بريداً إلكترونياً آخر." }, 409);
      console.error("erp-admin-users createUser failed", { code: createError?.code, message });
      return json({ error: "تعذر إنشاء الحساب في خدمة المصادقة: " + message }, 400);
    }
    const { error: insertError } = await admin.from("erp_user_access").insert({
      user_id: created.user.id, workspace_id: workspaceId, role: "user", permissions,
    });
    if (insertError) {
      await admin.auth.admin.deleteUser(created.user.id);
      return json({ error: "Could not assign initial access; account creation rolled back" }, 500);
    }
    const { error: auditError } = await admin.from("erp_audit_log").insert({
      actor_id: caller.id, target_user_id: created.user.id,
      action: "user_created", details: { email: email || null, phone: phone || null, permissions },
    });
    if (auditError) {
      const { error: accessRollbackError } = await admin.from("erp_user_access")
        .delete().eq("user_id", created.user.id).eq("workspace_id", workspaceId);
      const { error: userRollbackError } = await admin.auth.admin.deleteUser(created.user.id);
      if (accessRollbackError || userRollbackError)
        return json({ error: "Audit logging failed and account rollback needs administrator review" }, 500);
      return json({ error: "Audit logging failed; account creation was rolled back" }, 500);
    }
    return json({ user_id: created.user.id, email: email || null, phone: phone || null, role: "user", permissions });
  }

  if (body.action === "set_permissions") {
    const userId = String(body.user_id || "");
    const permissions = normalizePermissions(body.permissions);
    if (!userId || !permissions || typeof permissions !== "object" || Array.isArray(permissions))
      return json({ error: "User and permissions are required" }, 400);
    const { data: target } = await admin.from("erp_user_access").select("role, permissions").eq("user_id", userId).eq("workspace_id", workspaceId).maybeSingle();
    if (!target || target.role !== "user") return json({ error: "Target user not found or cannot be modified" }, 404);
    const { error: updateError } = await admin.from("erp_user_access")
      .update({ permissions, updated_at: new Date().toISOString() }).eq("user_id", userId).eq("workspace_id", workspaceId);
    if (updateError) return json({ error: updateError.message }, 400);
    const { error: auditError } = await admin.from("erp_audit_log").insert({
      actor_id: caller.id, target_user_id: userId,
      action: "permissions_updated", details: { permissions },
    });
    if (auditError) {
      const { error: rollbackError } = await admin.from("erp_user_access")
        .update({ permissions: target.permissions, updated_at: new Date().toISOString() })
        .eq("user_id", userId).eq("workspace_id", workspaceId);
      if (rollbackError)
        return json({ error: "Audit logging failed and permission rollback needs administrator review" }, 500);
      return json({ error: "Audit logging failed; permission changes were rolled back" }, 500);
    }
    return json({ user_id: userId, permissions });
  }

  if (body.action === "list_users") {
    const { data, error } = await admin.from("erp_user_access")
      .select("user_id, role, permissions, workspace_id, created_at, updated_at").eq("workspace_id", workspaceId).order("created_at");
    if (error) return json({ error: error.message }, 400);
    return json({ users: data || [] });
  }

  return json({ error: "Unsupported action" }, 400);
});