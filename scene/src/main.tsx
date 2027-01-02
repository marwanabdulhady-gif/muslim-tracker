import { StrictMode } from "react";
import { createRoot } from "react-dom/client";
import "./index.css";
import App from "./App";
import { prepare } from "./print";

createRoot(document.getElementById("root")!).render(
  <StrictMode>
    <App />
  </StrictMode>
);

// `?print` exposes the book's own drawings so a small headless browser can
// save them as PNGs for the Flutter app to bundle (see scene/src/print.ts).
// Nothing of it runs normally.
if (new URLSearchParams(location.search).has("print")) void prepare();
