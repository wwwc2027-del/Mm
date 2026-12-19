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

  const url = Deno.env.get("SUPABASE_URL");
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  const anonKey = Deno.env.get("SUPABASE_ANON_KEY");
  const authHeader = req.headers.get("Authorization") || "";
  if (!url || !serviceKey || !anonKey || !authHeader.startsWith("Bearer ")) {
    return reply(req, 401, { error: "AUTH_REQUIRED" });
  }

  const auth = createClient(url, anonKey, {
    global: { headers: { Authorization: authHeader } },
    auth: { persistSession: false, autoRefreshToken: false },
  });
  const admin = createClient(url, serviceKey, { auth: { persistSession: false, autoRefreshToken: false } });
  const { data: authData, error: authError } = await auth.auth.getUser();
  if (authError || !authData.user) return reply(req, 401, { error: "AUTH_REQUIRED" });

  const { data: control, error: controlError } = await admin
    .from("erp_platform_control").select("owner_user_id").eq("singleton", true).maybeSingle();
  if (controlError || !control?.owner_user_id) return reply(req, 503, { error: "PLATFORM_OWNER_NOT_CONFIGURED" });
  if (authData.user.id !== control.owner_user_id) return reply(req, 403, { error: "PLATFORM_OWNER_ONLY" });

  let body: Record<string, unknown>;
  try { body = await req.json(); } catch { return reply(req, 400, { error: "INVALID_JSON" }); }

  if (body.action === "create_company") {
    const companyName = String(body.company_name || "").trim();
    if (!companyName || companyName.length > 160) return reply(req, 400, { error: "COMPANY_NAME_REQUIRED" });
    const { data: company, error } = await admin.from("erp_workspaces")
      .insert({ owner_id: control.owner_user_id, name: companyName })
      .select("id,name,created_at").single();
    if (error || !company) return reply(req, 409, { error: error?.message || "COMPANY_CREATE_FAILED" });
    return reply(req, 200, { success: true, company });
  }

  if (body.action === "list_companies") {
    const { data: workspaces, error } = await admin.from("erp_workspaces")
      .select("id,name,created_at").order("created_at", { ascending: true });
    if (error) return reply(req, 500, { error: "COMPANY_LIST_FAILED" });
    const ids = (workspaces || []).map((w) => w.id);
    const [{ data: licenses, error: licenseError }, { data: points, error: pointError }] = await Promise.all([
      ids.length ? admin.from("erp_company_licenses").select("workspace_id,starts_at,expires_at,pos_limit,is_suspended,updated_at").in("workspace_id", ids) : Promise.resolve({ data: [], error: null }),
      ids.length ? admin.from("erp_pos_points").select("workspace_id,is_active").in("workspace_id", ids) : Promise.resolve({ data: [], error: null }),
    ]);
    if (licenseError || pointError) return reply(req, 500, { error: "COMPANY_LICENSE_DATA_FAILED" });
    const rows = (workspaces || []).map((w) => {
      const license = (licenses || []).find((x) => x.workspace_id === w.id) || null;
      const activePoints = (points || []).filter((x) => x.workspace_id === w.id && x.is_active).length;
      return { workspace_id: w.id, company_name: w.name, license, active_pos_points: activePoints };
    });
    return reply(req, 200, { companies: rows });
  }

  if (body.action === "save_license") {
    const workspaceId = String(body.workspace_id || "");
    const startsAt = String(body.starts_at || "");
    const expiresAt = String(body.expires_at || "");
    const posLimit = Number(body.pos_limit);
    const isSuspended = body.is_suspended === true;
    const startMs = Date.parse(startsAt), endMs = Date.parse(expiresAt);
    if (!workspaceId || !Number.isFinite(startMs) || !Number.isFinite(endMs) || endMs <= startMs ||
        !Number.isSafeInteger(posLimit) || posLimit < 0) {
      return reply(req, 400, { error: "INVALID_LICENSE_DATA" });
    }
    const { data: workspace, error: workspaceError } = await admin.from("erp_workspaces")
      .select("id").eq("id", workspaceId).maybeSingle();
    if (workspaceError || !workspace) return reply(req, 404, { error: "COMPANY_NOT_FOUND" });
    const { error } = await admin.from("erp_company_licenses").upsert({
      workspace_id: workspaceId, starts_at: new Date(startMs).toISOString(),
      expires_at: new Date(endMs).toISOString(), pos_limit: posLimit,
      is_suspended: isSuspended, updated_at: new Date().toISOString(),
    }, { onConflict: "workspace_id" });
    if (error) return reply(req, 409, { error: error.message });
    return reply(req, 200, { success: true });
  }

  if (body.action === "list_points") {
    const workspaceId = String(body.workspace_id || "");
    if (!workspaceId) return reply(req, 400, { error: "WORKSPACE_REQUIRED" });
    const { data, error } = await admin.from("erp_pos_points")
      .select("id,workspace_id,point_code,point_name,is_active,created_at")
      .eq("workspace_id", workspaceId).order("point_code");
    if (error) return reply(req, 500, { error: "POS_POINT_LIST_FAILED" });
    return reply(req, 200, { points: data || [] });
  }

  if (body.action === "save_point") {
    const workspaceId = String(body.workspace_id || "");
    const pointCode = String(body.point_code || "").trim();
    const pointName = String(body.point_name || "").trim();
    const pointId = String(body.point_id || "");
    const isActive = body.is_active !== false;
    if (!workspaceId || !pointCode || !pointName || pointCode.length > 40 || pointName.length > 120) {
      return reply(req, 400, { error: "INVALID_POS_POINT_DATA" });
    }
    const payload = { workspace_id: workspaceId, point_code: pointCode, point_name: pointName, is_active: isActive, updated_at: new Date().toISOString() };
    const query = admin.from("erp_pos_points");
    const { error } = pointId
      ? await query.update(payload).eq("id", pointId).eq("workspace_id", workspaceId)
      : await query.insert(payload);
    if (error) return reply(req, 409, { error: error.message });
    return reply(req, 200, { success: true });
  }

  if (body.action === "delete_point") {
    const workspaceId = String(body.workspace_id || "");
    const pointId = String(body.point_id || "");
    if (!workspaceId || !pointId) return reply(req, 400, { error: "POS_POINT_REQUIRED" });
    const { error } = await admin.from("erp_pos_points").delete().eq("id", pointId).eq("workspace_id", workspaceId);
    if (error) return reply(req, 409, { error: error.message });
    return reply(req, 200, { success: true });
  }

  return reply(req, 400, { error: "UNSUPPORTED_ACTION" });
});
