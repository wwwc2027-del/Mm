import React from "react";
import ReactDOM from "react-dom/client";
import { Refine, type DataProvider } from "@refinedev/core";
import { dataProvider } from "@refinedev/supabase";
import { authProvider } from "./authProvider";
import { supabase } from "./supabase";
import App from "./App";
import "./styles.css";

const supabaseProvider = dataProvider(supabase);
const blockedWrite = async (): Promise<never> => {
  throw new Error("هذه النسخة التجريبية للقراءة فقط؛ عمليات الإضافة والتعديل والحذف معطلة.");
};
const readOnlyProvider: DataProvider = {
  ...supabaseProvider,
  create: blockedWrite,
  createMany: blockedWrite,
  update: blockedWrite,
  updateMany: blockedWrite,
  deleteOne: blockedWrite,
  deleteMany: blockedWrite,
  custom: blockedWrite,
};

ReactDOM.createRoot(document.getElementById("root")!).render(
  <React.StrictMode>
    <Refine
      dataProvider={readOnlyProvider}
      authProvider={authProvider}
      resources={[{ name: "erp_module_data", list: "/" }]}
      options={{ disableTelemetry: true }}
    >
      <App />
    </Refine>
  </React.StrictMode>,
);
