/* Familiar v0.10 — rappels d'événements, commandes perso et snippets dans la palette. Chargé après more.js. */
(() => {
"use strict";
const { dkey, calLocal, calFeeds } = window.FPXH, arr = (k) => { const v = rawGet(k, []); return Array.isArray(v) ? v : []; };

/* — Rappels : un événement du calendrier (créé ici ou venant d'un flux .ics) prévient N minutes avant ; les tâches du jour sont rappelées à 9 h */
const told = new Set();
function remindCheck() {
  const n = +rawGet("remind", 10); const now = new Date(), today = dkey(now), key = (s) => today + "|" + s;
  if (n) for (const x of [...calLocal(), ...calFeeds().flatMap((f) => f.items || [])]) { if (x.d !== today || !/^\d\d:\d\d$/.test(x.t || "")) continue; const [h, m] = x.t.split(":"), at = new Date(now.getFullYear(), now.getMonth(), now.getDate(), +h, +m), mins = (at - now) / 6e4, id = key(x.t + x.title);
    if (mins <= n && mins > -1 && !told.has(id)) { told.add(id); toast("⏰ " + x.t + " · " + x.title + (mins > 1 ? " (dans " + Math.round(mins) + " min)" : " (maintenant)"), 9000); try { beep(); } catch {} window.faceMood && window.faceMood("alert", 2500); } }
  if (n && now.getHours() >= 9 && !told.has(key("tasks")) && rawGet("remindDay", "") !== today) { told.add(key("tasks")); rawSet("remindDay", today); const t = arr("todos").filter((q) => !q.done && q.d && q.d <= today); if (t.length) toast("📝 " + t.length + " tâche(s) à faire aujourd'hui : " + t.slice(0, 3).map((q) => q.t).join(", "), 8000); }
}
window.remindCheck = remindCheck; setInterval(remindCheck, 30000); setTimeout(remindCheck, 3000);

/* — Commandes perso (URL ou appli) et snippets de texte */
const macros = () => arr("macros"), snips = () => arr("snips");
window.kpExtra.push((q, add) => {
  const c = /^(?:commande|cmd)\s+(.+?)\s*=\s*(.+)$/i.exec(q), s = /^snip\s+(.+?)\s*=\s*([\s\S]+)$/i.exec(q);
  if (c) add("Créer la commande « " + c[1] + " » → " + c[2].slice(0, 40), "perso", () => { const u = c[2].trim(); if (!/^(https?:\/\/|app:)/i.test(u)) { toast("Écrivez une adresse https://… ou app:NomDeL'appli", 3500, "warn"); return; } rawSet("macros", [...macros().filter((m) => m.n !== c[1]), { n: c[1].slice(0, 30), u }].slice(-40)); toast("Commande créée", 1800); }, 1);
  if (s) add("Créer le snippet « " + s[1] + " »", "snippet", () => { rawSet("snips", [...snips().filter((m) => m.n !== s[1]), { n: s[1].slice(0, 30), t: s[2].slice(0, 2000) }].slice(-40)); toast("Snippet enregistré", 1800); }, 1);
  macros().forEach((m) => add("▶ " + m.n, "commande perso", () => { if (/^app:/i.test(m.u)) { const a = (typeof apps !== "undefined" ? apps : []).find((x) => x.name.toLowerCase() === m.u.slice(4).trim().toLowerCase()); a ? launch(a) : toast("Appli introuvable : " + m.u.slice(4), 2500, "warn"); } else (tauri ? invoke("open_url", { url: m.u }).catch(() => {}) : window.open(m.u, "_blank", "noopener")); }));
  snips().forEach((m) => add("Snippet : " + m.n, "copier", () => navigator.clipboard.writeText(m.t).then(() => toast("Snippet copié", 1500)).catch(() => toast("Copie impossible", 2000, "warn"))));
  macros().forEach((m) => add("Supprimer la commande « " + m.n + " »", "perso", () => { rawSet("macros", macros().filter((x) => x !== m && x.n !== m.n)); toast("Commande supprimée", 1500); }));
  snips().forEach((m) => add("Supprimer le snippet « " + m.n + " »", "snippet", () => { rawSet("snips", snips().filter((x) => x.n !== m.n)); toast("Snippet supprimé", 1500); }));
  [5, 10, 30].forEach((v) => add("Rappels d'événements : " + v + " min avant", "rappel", () => { rawSet("remind", v); toast("Rappel " + v + " min avant", 1800); })); add("Rappels d'événements : désactiver", "rappel", () => { rawSet("remind", 0); toast("Rappels désactivés", 1800); });
  add("Aide : commandes perso, snippets", "aide", () => toast("Tapez : commande Mon site = https://… (ou app:Nom) · snip signature = Cordialement, … · puis Entrée.", 9000));
});
})();
