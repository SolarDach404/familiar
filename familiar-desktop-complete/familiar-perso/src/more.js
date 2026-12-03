/* Familiar v0.9 — thèmes Océan/Forêt/Rose, aide des raccourcis, teinte chaude, zoom, veille automatique, confettis, mémoire de l'IA, export de conversation, sauvegarde quotidienne, ajout de widgets depuis la palette. Chargé après plus.js. */
(() => {
"use strict";
const $$ = (id) => document.getElementById(id), mk = (t, c, x) => { const e = document.createElement(t); if (c) e.className = c; if (x != null) e.textContent = x; return e; };
const today = () => { const d = new Date(); return d.getFullYear() + "-" + pad(d.getMonth() + 1) + "-" + pad(d.getDate()); };
["ocean", "foret", "rose"].forEach((t) => { if (!THEMES.includes(t)) THEMES.push(t); });

/* — Teinte chaude (anti-fatigue) : off / douce / forte / auto (dès 21 h) */
const warm = mk("div"); warm.id = "warm"; document.body.append(warm);
const warmApply = () => { const m = rawGet("warm", "off"), h = new Date().getHours(), lvl = m === "forte" ? .22 : m === "douce" ? .1 : m === "auto" ? (h >= 21 || h < 6 ? .14 : 0) : 0; warm.style.opacity = lvl ? "1" : "0"; warm.style.background = "rgba(255,140,40," + lvl + ")"; }; warmApply(); setInterval(warmApply, 60000);

/* — Zoom de l'interface et animations réduites */
const zoomApply = () => { document.documentElement.style.zoom = String(rawGet("zoom", 100) / 100); document.body.classList.toggle("still", !!rawGet("still", false)); }; zoomApply();

/* — Veille automatique après inactivité */
let lastAct = Date.now(); ["pointermove", "keydown", "pointerdown"].forEach((e) => addEventListener(e, () => (lastAct = Date.now()), { passive: true }));
setInterval(() => { const n = +rawGet("autoLock", 0); if (n && Date.now() - lastAct > n * 6e4 && !$$("lock").hidden === false) { lastAct = Date.now(); document.dispatchEvent(new KeyboardEvent("keydown", { key: "l", code: "KeyL", ctrlKey: true, bubbles: true })); } }, 10000);

/* — Confettis à la fin d'une séance de Focus */
function confetti() { const c = mk("canvas"); c.style.cssText = "position:fixed;inset:0;width:100%;height:100%;z-index:85;pointer-events:none"; c.width = innerWidth; c.height = innerHeight; document.body.append(c); const x = c.getContext("2d"), P = [...Array(90)].map(() => ({ x: innerWidth / 2, y: innerHeight * .35, vx: (Math.random() - .5) * 14, vy: -Math.random() * 12 - 3, c: ["#d83c30", "#ff8a3d", "#34d399", "#6ea8fe", "#f5f5f2"][Math.random() * 5 | 0], r: Math.random() * 360 })); let f = 0;
  (function t() { x.clearRect(0, 0, c.width, c.height); P.forEach((p) => { p.x += p.vx; p.y += p.vy; p.vy += .35; p.r += 8; x.save(); x.translate(p.x, p.y); x.rotate(p.r); x.fillStyle = p.c; x.fillRect(-4, -2, 8, 4); x.restore(); }); if (++f < 110) requestAnimationFrame(t); else c.remove(); })(); }
let lastCount = (rawGet("focusStats", {}) || {})[today()] || 0; setInterval(() => { const n = (rawGet("focusStats", {}) || {})[today()] || 0; if (n > lastCount) { confetti(); toast("Séance terminée 🎉 (" + n + " aujourd'hui)", 3500); window.faceMood && window.faceMood("amused", 3500); } lastCount = n; }, 2000);

/* — Double-clic sur le bureau : palette de commandes */
document.querySelector(".desk").addEventListener("dblclick", (e) => { if (e.target.classList.contains("desk") || e.target.id === "grid") document.dispatchEvent(new KeyboardEvent("keydown", { key: "k", code: "KeyK", ctrlKey: true, bubbles: true })); });

/* — Mémoire de l'IA : faits retenus, ajoutés au contexte de chaque conversation (stockés sur ce PC) */
const mem = () => (Array.isArray(rawGet("aiMem", [])) ? rawGet("aiMem", []) : []);
const baseExtra = window.aiExtra; window.aiExtra = () => (baseExtra ? baseExtra() : "") + (mem().length ? "\nCe que tu sais de l'utilisateur (à utiliser avec discrétion) : " + mem().join(" ; ") + "." : "");
function exportChat() { const h = rawGet("aiHist", []) || []; if (!h.length) { toast("Aucune conversation à exporter.", 2000); return; } const md = "# Conversation Familiar\n\n" + h.map((m) => (m.role === "user" ? "**Moi** : " : "**Familiar** : ") + m.content).join("\n\n"); navigator.clipboard.writeText(md).then(() => toast("Conversation copiée (Markdown)", 2500)).catch(() => toast("Copie impossible", 2000, "warn")); }
const chips = [["Plus court", "Reformule en plus court :\n\n", 1], ["Mail pro", "Rédige un e-mail professionnel, poli et clair à partir de ceci :\n\n", 1], ["Expliquer le code", "Explique ce code ligne par ligne, simplement :\n\n", 1], ["Pour/contre", "Donne les avantages et inconvénients de : ", 0]];
chips.forEach(([n, pre, needs]) => { const b = mk("button", "", n); b.type = "button"; b.onclick = async () => { let t = $$("aiText").value.trim(); if (!t && needs) { try { t = ((await navigator.clipboard.readText()) || "").trim().slice(0, 8000); } catch {} } if (t && needs) { $$("aiText").value = ""; aiGrow(); aiSend(pre + t); } else { $$("aiText").value = pre + t; aiGrow(); $$("aiText").focus(); } }; $$("aiQuick").append(b); });

/* — Sauvegarde automatique quotidienne des réglages (hors clés API, historique, presse-papiers) */
const snap = () => { const o = {}; for (let i = 0; i < localStorage.length; i++) { const k = localStorage.key(i); if (!/(^|\W)(ai|aiHist|aiMem|clip|autoBackup)$/.test(k)) o[k] = localStorage.getItem(k); } return o; };
setTimeout(() => { try { const b = rawGet("autoBackup", null); if (!b || b.d !== today()) rawSet("autoBackup", { d: today(), data: snap() }); } catch {} }, 4000);

/* — Aide des raccourcis */
const HELP = [["Alt + Espace", "Assistant IA"], ["Ctrl + K", "Palette de commandes (double-clic sur le bureau aussi)"], ["Ctrl + Espace", "Menu Démarrer"], ["Ctrl + L", "Écran de veille"], ["Win + D", "Afficher le bureau"], ["Ctrl + Alt + Q", "Quitter"], ["Échap", "Fermer le panneau ouvert"], ["1 … 6", "Programme du visage (Signal/01), espaces de familiar-tty"], ["1 … 3", "Programme de Signal/02"], ["Flèches", "Snake (pointeur sur le widget)"]];
const help = mk("div"); help.id = "help"; help.hidden = true; const hb = mk("div", "kp-box"); hb.append(mk("h3", "", "Raccourcis"), ...HELP.map(([k, v]) => { const r = mk("p"); r.append(mk("kbd", "", k), mk("span", "", v)); return r; })); help.append(hb); document.body.append(help);
help.onclick = () => (help.hidden = true); addEventListener("keydown", (e) => { if (e.key === "Escape" && !help.hidden) help.hidden = true; }, true);

/* — Entrées de palette */
const opt = (add, title, key, vals, labels, fn) => vals.forEach((v, i) => add(title + " : " + labels[i], "réglage", () => { rawSet(key, v); fn && fn(); toast(title + " : " + labels[i], 1800); }));
window.kpExtra.push((q, add) => {
  const r = /^(?:retiens|souviens-toi)\s+(.+)/i.exec(q); if (r) add("Retenir pour l'IA : " + r[1], "mémoire", () => { rawSet("aiMem", [...mem(), r[1].slice(0, 160)].slice(-20)); toast("Noté. L'IA s'en souviendra.", 2000); }, 1);
  add("Mémoire de l'IA : voir (" + mem().length + ")", "mémoire", () => toast(mem().length ? mem().join(" · ").slice(0, 300) : "Rien de retenu. Tapez « retiens … » dans la palette.", 5000)); if (mem().length) add("Mémoire de l'IA : tout oublier", "mémoire", () => { rawSet("aiMem", []); toast("Mémoire effacée", 1500); });
  add("Exporter la conversation IA (Markdown)", "IA", exportChat); add("Aide : raccourcis clavier", "aide", () => (help.hidden = false));
  opt(add, "Teinte chaude", "warm", ["off", "douce", "forte", "auto"], ["désactivée", "douce", "forte", "auto (dès 21 h)"], warmApply);
  opt(add, "Zoom de l'interface", "zoom", [90, 100, 110, 125], ["90 %", "100 %", "110 %", "125 %"], zoomApply);
  add("Animations réduites : " + (rawGet("still", false) ? "désactiver" : "activer"), "accessibilité", () => { rawSet("still", !rawGet("still", false)); zoomApply(); });
  opt(add, "Veille automatique", "autoLock", [0, 5, 10, 30], ["désactivée", "après 5 min", "après 10 min", "après 30 min"]);
  const b = rawGet("autoBackup", null); if (b) add("Restaurer la sauvegarde automatique du " + b.d, "sauvegarde", () => { if (confirm("Remplacer vos réglages par ceux du " + b.d + " ?")) { for (const k in b.data) localStorage.setItem(k, b.data[k]); location.reload(); } });
  for (const [k, d] of Object.entries(WIDGETS)) add("Ajouter le widget : " + d.name, "widget", () => { const bt = [...$$("palette").children].find((x) => x.textContent === "+ " + d.name); bt ? bt.click() : toast("Widget introuvable", 1500, "warn"); });
});
})();
