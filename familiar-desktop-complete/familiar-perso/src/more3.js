/* Familiar v0.11 — conversations IA multiples, mode zen, calculs de dates, heure dans une ville, tirages au hasard. Chargé après more2.js. */
(() => {
"use strict";
const $$ = (id) => document.getElementById(id), mk = (t, c, x) => { const e = document.createElement(t); if (c) e.className = c; if (x != null) e.textContent = x; return e; };
const arr = (k) => { const v = rawGet(k, []); return Array.isArray(v) ? v : []; }, norm = (s) => String(s).toLowerCase().normalize("NFD").replace(/[\u0300-\u036f]/g, "");
const today = () => { const d = new Date(); return d.getFullYear() + "-" + pad(d.getMonth() + 1) + "-" + pad(d.getDate()); };
const copy = (s) => () => navigator.clipboard.writeText(String(s)).then(() => toast("Copié", 1200)).catch(() => toast("Copie impossible", 2000, "warn"));

/* — Conversations IA multiples : sélecteur dans l'en-tête de l'assistant (la conversation en cours reste dans « aiHist ») */
if (!arr("aiConvs").length) rawSet("aiConvs", [{ id: "c0", t: "Conversation 1" }]);
const cur = () => rawGet("aiConvCur", "c0"), convs = () => arr("aiConvs"), sel = mk("select"); sel.id = "aiConv"; sel.setAttribute("aria-label", "Conversation");
const fill = () => { sel.replaceChildren(...convs().map((c) => { const o = mk("option", "", c.t); o.value = c.id; return o; }), Object.assign(mk("option", "", "＋ Nouvelle conversation"), { value: "+" })); sel.value = cur(); };
const render = () => { $$("aiLog").replaceChildren(); aiHist.forEach((m) => { const d = aiAdd(m.role === "user" ? "me" : "bot", m.content); if (m.role !== "user") aiCopyBtn(d, m.content); }); aiHistLoaded = true; };
function switchTo(id) { if (aiBusy) { toast("Attendez la fin de la réponse.", 1800, "warn"); sel.value = cur(); return; } rawSet("aiConv_" + cur(), aiHist.slice());
  if (id === "+") { id = "c" + Date.now(); let L = [...convs(), { id, t: "Nouvelle conversation" }]; while (L.length > 12) { const k = L.findIndex((c) => c.id !== id); rawSet("aiConv_" + L[k].id, []); L.splice(k, 1); } rawSet("aiConvs", L); aiHist.length = 0; }
  else { aiHist.length = 0; aiHist.push(...arr("aiConv_" + id)); }
  rawSet("aiHist", aiHist); rawSet("aiConvCur", id); fill(); render(); }
sel.onchange = () => switchTo(sel.value); $$("aiState").after(sel); fill();
setInterval(() => { const f = aiHist.find((m) => m.role === "user"), L = convs(), c = L.find((x) => x.id === cur()); if (f && c && /^(Conversation|Nouvelle)/.test(c.t)) { c.t = f.content.replace(/\s+/g, " ").slice(0, 28); rawSet("aiConvs", L); fill(); } }, 2500);

/* — Mode zen : masque tous les widgets (Ctrl + Maj + Z ou palette) */
const zen = () => { document.body.classList.toggle("zen"); toast(document.body.classList.contains("zen") ? "Mode zen : Ctrl + Maj + Z pour revenir" : "Widgets de retour", 2200); };
addEventListener("keydown", (e) => { if (e.ctrlKey && e.shiftKey && e.code === "KeyZ") { e.preventDefault(); zen(); } }, true);

/* — Palette : dates, heure d'une ville, hasard */
const TZ = (() => { try { return Intl.supportedValuesOf("timeZone"); } catch { return []; } })();
window.kpExtra.push((q, add) => {
  const t = q.trim(); let m = /^(?:dans\s+)?(\d+)\s*(jours?|semaines?|mois)$/i.exec(t);
  if (m) { const d = new Date(), n = +m[1]; /mois/i.test(m[2]) ? d.setMonth(d.getMonth() + n) : d.setDate(d.getDate() + n * (/semaine/i.test(m[2]) ? 7 : 1)); const s = d.toLocaleDateString(undefined, { weekday: "long", day: "numeric", month: "long", year: "numeric" }); add("= " + s, "date · Entrée = copier", copy(s), 1); }
  m = /^(?:j-|jours?\s+(?:avant|jusqu'au)\s*)(\d{4}-\d\d-\d\d)$/i.exec(t); if (m) { const n = Math.round((new Date(m[1] + "T00:00") - new Date(today() + "T00:00")) / 864e5); add("= " + n + " jour" + (Math.abs(n) > 1 ? "s" : ""), "date · Entrée = copier", copy(n), 1); }
  m = /^heure\s+(?:à |a |au |en )?(.+)$/i.exec(t); if (m) { const c = norm(m[1]).trim().replace(/ /g, "_"), z = TZ.find((x) => norm(x.split("/").pop()) === c) || TZ.find((x) => norm(x.split("/").pop()).includes(c)); if (z) { const s = new Intl.DateTimeFormat(undefined, { timeZone: z, hour: "2-digit", minute: "2-digit", weekday: "long" }).format(new Date()); add("Il est " + s + " (" + z.split("/").pop().replace(/_/g, " ") + ")", "heure · Entrée = copier", copy(s), 1); } }
  m = /^(?:choisis|tirage|choix)\s+(.+)/i.exec(t); if (m) { const L = m[1].split(/[,;]|\sou\s/).map((x) => x.trim()).filter(Boolean); if (L.length > 1) add("Tirer au sort parmi " + L.length + " choix", "hasard", () => toast("🎲 " + L[Math.random() * L.length | 0], 5000), 1); }
  add("Pile ou face", "hasard", () => toast(Math.random() < .5 ? "🪙 Pile" : "🪙 Face", 3000)); add("Lancer un dé", "hasard", () => toast("🎲 " + (1 + (Math.random() * 6 | 0)), 3000)); add("Nombre au hasard (1 à 100)", "hasard", () => toast("🔢 " + (1 + (Math.random() * 100 | 0)), 3000));
  add("Mode zen : masquer / montrer les widgets", "Ctrl+Maj+Z", zen);
  add("Supprimer la conversation IA en cours", "IA", () => { if (aiBusy) return; aiHist.length = 0; aiPersist(); $$("aiLog").replaceChildren(); const L = convs(); const c = L.find((x) => x.id === cur()); if (c) { c.t = "Nouvelle conversation"; rawSet("aiConvs", L); fill(); } toast("Conversation vidée", 1500); });
});
})();
