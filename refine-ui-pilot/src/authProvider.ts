import type { AuthProvider } from "@refinedev/core";
import { supabase } from "./supabase";

export type OfuqAccess = {
  role: string;
  permissions: Record<string, boolean> | null;
  workspace_id: string;
  user_no?: number | null;
};

export async function getCurrentAccess() {
  const { data: sessionData, error: sessionError } = await supabase.auth.getSession();
  if (sessionError) throw sessionError;
  const user = sessionData.session?.user;
  if (!user) return null;

  const { data, error } = await supabase
    .from("erp_user_access")
    .select("role,permissions,workspace_id,user_no")
    .eq("user_id", user.id)
    .single();

  if (error || !data?.workspace_id) {
    throw new Error("هذا الحساب غير مضاف إلى نظام أفق أو غير مرتبط بمؤسسة.");
  }
  return { user, access: data as OfuqAccess };
}

export const authProvider: AuthProvider = {
  login: async ({ email, user_no, password }) => {
    const loginId = String(user_no ?? email ?? "").trim();
    const secret = String(password ?? "");
    let data: { user: { id: string } | null } | null = null;
    let error: Error | null = null;

    if (loginId === "900000001") {
      const { data: ownerResult, error: ownerError } = await supabase.functions.invoke("erp-owner-numeric-login", {
        body: { user_no: loginId, password: secret },
      });
      if (ownerError || !ownerResult?.session?.access_token || !ownerResult?.session?.refresh_token) {
        error = new Error("رقم المستخدم أو كلمة المرور غير صحيحة، أو تعذر التحقق من الحساب.");
      } else {
        const { data: sessionResult, error: sessionError } = await supabase.auth.setSession({
          access_token: ownerResult.session.access_token,
          refresh_token: ownerResult.session.refresh_token,
        });
        data = { user: sessionResult.user };
        error = sessionError;
      }
    } else {
      const result = await supabase.auth.signInWithPassword({
        email: loginId,
        password: secret,
      });
      data = result.data;
      error = result.error;
    }
    if (error || !data?.user) return { success: false, error: error ?? new Error("تعذر تسجيل الدخول") };

    try {
      const current = await getCurrentAccess();
      if (!current) throw new Error("انتهت جلسة تسجيل الدخول.");
      return { success: true, redirectTo: "/" };
    } catch (accessError) {
      await supabase.auth.signOut();
      return { success: false, error: accessError as Error };
    }
  },
  logout: async () => {
    const { error } = await supabase.auth.signOut();
    return error ? { success: false, error } : { success: true, redirectTo: "/" };
  },
  check: async () => {
    try {
      const current = await getCurrentAccess();
      return current
        ? { authenticated: true }
        : { authenticated: false, logout: true, redirectTo: "/" };
    } catch {
      return { authenticated: false, logout: true, redirectTo: "/" };
    }
  },
  onError: async (error) => ({ error }),
  getIdentity: async () => {
    const current = await getCurrentAccess();
    if (!current) return null;
    return {
      id: current.user.id,
      name: current.access.user_no === 900000001 ? "مالك المنصة" : current.user.email ?? "مستخدم أفق",
      email: current.access.user_no === 900000001 ? undefined : current.user.email,
      role: current.access.role,
      workspace_id: current.access.workspace_id,
    };
  },
  getPermissions: async () => {
    const current = await getCurrentAccess();
    return current?.access.permissions ?? {};
  },
};
