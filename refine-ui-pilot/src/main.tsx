import React from "react";
import ReactDOM from "react-dom/client";
import { Refine } from "@refinedev/core";
import { dataProvider } from "@refinedev/supabase";
import { authProvider } from "./authProvider";
import { supabase } from "./supabase";
import App from "./App";
import "./styles.css";

ReactDOM.createRoot(document.getElementById("root")!).render(
  <React.StrictMode>
    <Refine
      dataProvider={dataProvider(supabase)}
      authProvider={authProvider}
      resources={[{ name: "erp_module_data", list: "/" }]}
      options={{ disableTelemetry: true }}
    >
      <App />
    </Refine>
  </React.StrictMode>,
);
