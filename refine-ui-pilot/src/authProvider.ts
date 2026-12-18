import type { AuthProvider } from "@refinedev/core";
import { supabase } from "./supabase";

export type OfuqAccess = {
  role: string;
  permissions: Record<string, boolean> | null;
  workspace_id: string;
};

export async function getCurrentAccess() {
  const { data: sessionData, error: sessionError } = await supabase.auth.getSession();
  if (sessionError) throw sessionError;
  const user = sessionData.session?.user;
  if (!user) return null;

  const { data, error } = await supabase
    .from("erp_user_access")
    .select("role,permissions,workspace_id")
    .eq("user_id", user.id)
    .single();

  if (error || !data?.workspace_id) {
    throw new Error("هذا الحساب غير مضاف إلى نظام أفق أو غير مرتبط بمؤسسة.");
  }
  return { user, access: data as OfuqAccess };
}

export const authProvider: AuthProvider = {
  login: async ({ email, password }) => {
    const { data, error } = await supabase.auth.signInWithPassword({
      email: String(email ?? "").trim(),
      password: String(password ?? ""),
    });
    if (error || !data.user) return { success: false, error: error ?? new Error("تعذر تسجيل الدخول") };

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
      name: current.user.email ?? "مستخدم أفق",
      email: current.user.email,
      role: current.access.role,
      workspace_id: current.access.workspace_id,
    };
  },
  getPermissions: async () => {
    const current = await getCurrentAccess();
    return current?.access.permissions ?? {};
  },
};
