import { StrictMode } from "react";
import { createRoot } from "react-dom/client";

import { MuesliDashboard } from "../app/components/dashboard/MuesliDashboard.tsx";

const container = document.getElementById("root");

if (container !== null) {
  createRoot(container).render(
    <StrictMode>
      <MuesliDashboard mode="local" />
    </StrictMode>,
  );
}
