/* Familiar — journal d'erreurs (chargé en premier) : les 30 dernières erreurs, lisibles via la palette « Diagnostic ». */
window.FP_VERSION = "0.12.0";
(() => { const K = "fpErrLog", get = () => { try { return JSON.parse(localStorage.getItem(K) || "[]"); } catch { return []; } };
  window.fpLog = (s, e) => { try { const L = get(); L.push({ t: new Date().toISOString(), s, m: String((e && e.message) || e).slice(0, 200), k: String((e && e.stack) || "").split("\n").slice(0, 3).join(" | ").slice(0, 300) }); localStorage.setItem(K, JSON.stringify(L.slice(-30))); } catch {} };
  addEventListener("error", (e) => window.fpLog("erreur", e.error || e.message)); addEventListener("unhandledrejection", (e) => window.fpLog("promesse", e.reason));
  window.fpErrors = get; window.fpClearErrors = () => localStorage.removeItem(K); })();
