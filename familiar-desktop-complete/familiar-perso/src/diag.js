/* Familiar v0.12 — diagnostic, notifications récentes, réparation du bureau, notes de version, thème contraste, astuces de bienvenue, palette « récents ». Chargé en dernier. */
(() => {
"use strict";
const $$ = (id) => document.getElementById(id), mk = (t, c, x) => { const e = document.createElement(t); if (c) e.className = c; if (x != null) e.textContent = x; return e; };
if (!THEMES.includes("contraste")) THEMES.push("contraste");

/* — Fenêtre d'information */
const info = mk("div"); info.id = "info"; info.hidden = true; const ib = mk("div", "kp-box"), it = mk("h3"), il = mk("div", "info-l"), ia = mk("div", "cal-f"); ib.append(it, il, ia); info.append(ib); document.body.append(info);
const hide = () => (info.hidden = true); info.onclick = (e) => { if (e.target === info) hide(); }; addEventListener("keydown", (e) => { if (e.key === "Escape" && !info.hidden) hide(); }, true);
function showInfo(title, lines, actions) { it.textContent = title; il.replaceChildren(...lines.map((l) => mk("p", "", l))); ia.replaceChildren(); (actions || []).forEach(([t, f]) => { const b = mk("button", "", t); b.type = "button"; b.onclick = f; ia.append(b); }); const c = mk("button", "go", "Fermer"); c.type = "button"; c.onclick = hide; ia.append(c); info.hidden = false; }
window.showInfo = showInfo;

/* — Notifications récentes */
const hist = [], _toast = window.toast; window.toast = function (m, ms, c) { hist.push(new Date().toLocaleTimeString() + " · " + m); if (hist.length > 30) hist.shift(); return _toast.call(this, m, ms, c); };

/* — Rapport de diagnostic (aucune clé API, aucun contenu de conversation) */
const used = () => { let n = 0; for (let i = 0; i < localStorage.length; i++) { const k = localStorage.key(i); n += k.length + (localStorage.getItem(k) || "").length; } return Math.round(n / 1024); };
const report = () => ["Familiar Perso " + window.FP_VERSION, "Application Tauri : " + (tauri ? "oui" : "non (navigateur)"), "Navigateur : " + navigator.userAgent, "Écran : " + innerWidth + "×" + innerHeight + " @" + devicePixelRatio, "Thème : " + document.body.dataset.theme,
  "Widgets : " + widgets.map((w) => w.type).join(", "), "IA : " + ai.prov + " / " + (aiCur().model || "aucun modèle") + " / état « " + (aiSt || "—") + " »", "Moteur vocal : " + (window.SpeechRecognition || window.webkitSpeechRecognition ? "présent" : "absent") + (rawGet("srBad", false) ? " (en panne)" : ""),
  "Stockage local : " + used() + " Ko sur ~5000", "Erreurs récentes (" + window.fpErrors().length + ") :", ...window.fpErrors().slice(-8).map((e) => "  " + e.t.slice(11, 19) + " " + e.s + " : " + e.m)];
const copy = (s, m) => navigator.clipboard.writeText(s).then(() => toast(m, 2000)).catch(() => toast("Copie impossible.", 2000, "warn"));
const CHANGES = ["0.12 — Fiabilité : calculs sans eval (CSP), erreurs de widgets isolées, diagnostic, réparation, thème contraste, récents dans la palette", "0.11 — Anniversaires, Minuteurs, Kanban, Courses, Traducteur ; conversations IA multiples ; mode zen", "0.10 — Post-it, Carnet, Calculatrice, Jauges, Soleil & Lune, Cadre photo ; rappels ; commandes perso et snippets", "0.9 — 9 widgets (Chrono, Habitudes, Humeur…), thèmes Océan/Forêt/Rose, mémoire de l'IA", "0.8 — Conversions, ambiances sonores, rappel de pause, mode économie, export des réglages", "0.7 — Palette Ctrl+K, Focus, thème auto, voix, pouvoirs de l'IA", "0.6 — IA en flux avec Stop, calendrier .ics, visage"];

window.kpExtra.push((q, add) => {
  add("Diagnostic : afficher / copier le rapport", "aide", () => showInfo("Diagnostic", report(), [["Copier le rapport", () => copy(report().join("\n"), "Rapport copié : collez-le dans la discussion.")]]));
  add("Journal d'erreurs : voir (" + window.fpErrors().length + ")", "aide", () => showInfo("Journal d'erreurs", window.fpErrors().length ? window.fpErrors().slice().reverse().map((e) => e.t.slice(5, 19).replace("T", " ") + " · " + e.s + " · " + e.m) : ["Aucune erreur enregistrée."], [["Vider", () => { window.fpClearErrors(); hide(); toast("Journal vidé", 1500); }]]));
  add("Notifications récentes (" + hist.length + ")", "aide", () => showInfo("Notifications récentes", hist.length ? hist.slice().reverse() : ["Aucune notification."]));
  add("Nouveautés (notes de version)", "aide", () => showInfo("Nouveautés", CHANGES));
  add("Réparer le bureau (retirer les widgets inconnus)", "réparation", () => { const n = widgets.length; widgets = widgets.filter((w) => w && WIDGETS[w.type]); save(); if (widgets.length !== n) { toast("Réparé : " + (n - widgets.length) + " widget(s) retiré(s)", 2000); setTimeout(() => location.reload(), 600); } else toast("Rien à réparer.", 1800); });
  add("Vider le bureau (retirer tous les widgets)", "réparation", () => { if (confirm("Retirer tous les widgets de ce profil ?")) { widgets = []; save(); location.reload(); } });
  add("Espace de stockage utilisé : " + used() + " Ko", "aide", () => toast("Stockage local : " + used() + " Ko sur environ 5000 Ko (les photos du cadre et les fonds importés sont ailleurs).", 5000));
});

/* — Palette : les commandes récentes remontent en tête quand le champ est vide */
const kin = $$("kpIn"); if (kin) kin.addEventListener("keydown", (e) => { if (e.key === "Enter") { const on = document.querySelector("#kp li.on span"); if (on) { const L = (rawGet("kpRecent", []) || []).filter((x) => x !== on.textContent); rawSet("kpRecent", [on.textContent, ...L].slice(0, 6)); } } });
document.querySelector("#kp ul").addEventListener("click", (e) => { const s = e.target.closest("li") && e.target.closest("li").querySelector("span"); if (s) { const L = (rawGet("kpRecent", []) || []).filter((x) => x !== s.textContent); rawSet("kpRecent", [s.textContent, ...L].slice(0, 6)); } }, true);

/* — Astuces de bienvenue (une seule fois, sans bloquer) */
setTimeout(() => { if (!rawGet("tour", false)) { rawSet("tour", true); toast("Bienvenue ! Ctrl+K : tout faire au clavier · Alt+Espace : l'assistant IA · Ctrl+L : veille", 9000); } }, 3500);
})();
