import { createClient } from "@supabase/supabase-js";

// These are the same project URL and publishable (browser-safe) key already used
// by the existing Ofuq ERP web client. Environment variables may override them.
const url = import.meta.env.VITE_SUPABASE_URL || "https://yxmgswnywqimaekfsbhe.supabase.co";
const publishableKey = import.meta.env.VITE_SUPABASE_PUBLISHABLE_KEY || "sb_publishable_Ri3ogHxD3VaA8ZQzMc-htg_aiMfGPyj";

export const supabase = createClient(url, publishableKey, {
  auth: {
    persistSession: true,
    autoRefreshToken: true,
    detectSessionInUrl: false,
  },
});
