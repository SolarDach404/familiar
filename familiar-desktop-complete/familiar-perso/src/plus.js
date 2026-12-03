/* Familiar v0.8 — extras de la palette Ctrl+K : conversions, recherche web, ambiances sonores, rappels de pause, mode économie, export/import des réglages. Chargé après features.js. */
(() => {
"use strict";
const $$ = (id) => document.getElementById(id), mk = (t, c, x) => { const e = document.createElement(t); if (c) e.className = c; if (x != null) e.textContent = x; return e; };
const openUrl = (u) => (tauri ? invoke("open_url", { url: u }).catch(() => {}) : window.open(u, "_blank", "noopener"));

/* — Conversions d'unités : « 20 km en miles », « 70 f en c », « 5 lb en kg » */
const U = { km: ["l", 1000], m: ["l", 1], cm: ["l", .01], mm: ["l", .001], mi: ["l", 1609.344], miles: ["l", 1609.344], ft: ["l", .3048], in: ["l", .0254], po: ["l", .0254], yd: ["l", .9144], kg: ["w", 1], g: ["w", .001], lb: ["w", .45359237], lbs: ["w", .45359237], oz: ["w", .0283495], l: ["v", 1], ml: ["v", .001], gal: ["v", 3.785411784], c: ["t"], f: ["t"], k: ["t"] };
function convert(q) { const m = /^([-\d.,]+)\s*°?([a-z]+)\s+(?:en|in|to|vers|->)\s+°?([a-z]+)$/i.exec(q.trim()); if (!m) return null; const v = parseFloat(m[1].replace(",", ".")), a = U[m[2].toLowerCase()], b = U[m[3].toLowerCase()]; if (!isFinite(v) || !a || !b || a[0] !== b[0]) return null;
  let r; if (a[0] === "t") { const A = m[2].toLowerCase(), B = m[3].toLowerCase(), c = A === "c" ? v : A === "f" ? (v - 32) / 1.8 : v - 273.15; r = B === "c" ? c : B === "f" ? c * 1.8 + 32 : c + 273.15; } else r = (v * a[1]) / b[1]; return +r.toPrecision(7); }

/* — Ambiances sonores (bruit généré, aucune donnée envoyée) */
let amb = null; const ambStop = () => { if (!amb) return; const a = amb; amb = null; try { a.g.gain.setTargetAtTime(0, a.ac.currentTime, .3); } catch {} setTimeout(() => a.ac.close().catch(() => {}), 1200); };
function ambStart(kind, auto) { ambStop(); let ac; try { ac = new AudioContext(); } catch { return; } const len = ac.sampleRate * 4, buf = ac.createBuffer(1, len, ac.sampleRate), d = buf.getChannelData(0); let last = 0;
  for (let i = 0; i < len; i++) { const w = Math.random() * 2 - 1; if (kind === "brun" || kind === "vagues") { last = (last + .02 * w) / 1.02; d[i] = last * 3.5; } else d[i] = w; }
  const src = ac.createBufferSource(), f = ac.createBiquadFilter(), g = ac.createGain(); src.buffer = buf; src.loop = true; g.gain.value = 0; f.type = kind === "pluie" ? "highpass" : "lowpass"; f.frequency.value = kind === "pluie" ? 900 : kind === "blanc" ? 9000 : 700;
  src.connect(f); f.connect(g); g.connect(ac.destination); src.start(); ac.resume(); g.gain.setTargetAtTime(kind === "pluie" ? .12 : kind === "blanc" ? .08 : .3, ac.currentTime, .5);
  if (kind === "vagues") { const o = ac.createOscillator(), lg = ac.createGain(); o.frequency.value = .12; lg.gain.value = .18; o.connect(lg); lg.connect(g.gain); o.start(); } amb = { ac, g, kind, auto: !!auto }; rawSet("ambiance", kind); }
window.ambState = () => (amb ? amb.kind : "");
setInterval(() => { if (!rawGet("ambAuto", false) || !window.focusState) return; const F = window.focusState(), work = F.on && F.phase === "work"; if (work && !amb) ambStart(rawGet("ambiance", "pluie"), true); else if (!work && amb && amb.auto) ambStop(); }, 2000);

/* — Rappel de pause (eau, étirements) */
let lastBreak = Date.now(); setInterval(() => { const n = +rawGet("breakEvery", 0); if (!n || Date.now() - lastBreak < n * 6e4) return; lastBreak = Date.now(); toast("Petite pause : levez-vous, buvez un verre d'eau 💧", 6000); window.faceMood && window.faceMood("amused", 4000); }, 30000);

/* — Mode économie : coupe le flou (gourmand) ; automatique sous 20 % de batterie hors secteur */
let batt = null; navigator.getBattery && navigator.getBattery().then((b) => (batt = b)).catch(() => {});
const ecoApply = () => { const m = rawGet("eco", "auto"), on = m === "on" || (m === "auto" && batt && !batt.charging && batt.level < .2); document.body.classList.toggle("eco", on); }; setInterval(ecoApply, 15000); setTimeout(ecoApply, 2500);

/* — Export / import des réglages (sans clés API, historique IA ni presse-papiers) */
function exportAll() { const o = {}; for (let i = 0; i < localStorage.length; i++) { const k = localStorage.key(i); if (!["ai", "aiHist", "clip"].some((x) => k === x || k.endsWith(x))) o[k] = localStorage.getItem(k); } const s = JSON.stringify({ v: 1, data: o }); navigator.clipboard.writeText(s).catch(() => {});
  const a = mk("a"); a.href = URL.createObjectURL(new Blob([s], { type: "application/json" })); a.download = "familiar-reglages.json"; a.click(); setTimeout(() => URL.revokeObjectURL(a.href), 4000); toast("Réglages exportés (aussi copiés dans le presse-papiers). Clés API et historique exclus.", 4500); }
function importAll() { const i = mk("input"); i.type = "file"; i.accept = ".json,application/json"; i.onchange = async () => { try { const j = JSON.parse(await i.files[0].text()); if (!j || j.v !== 1 || typeof j.data !== "object") throw 0; if (!confirm("Remplacer vos réglages actuels par ceux du fichier ?")) return; for (const k in j.data) if (typeof j.data[k] === "string" && !/(^|\W)ai(Hist)?$/.test(k)) localStorage.setItem(k, j.data[k]); location.reload(); } catch { toast("Fichier invalide.", 2500, "warn"); } }; i.click(); }

/* — Entrées ajoutées à la palette */
window.kpExtra = [(q, add) => {
  const r = convert(q); if (r != null) add("= " + r + " " + q.trim().split(/\s+/).pop().replace(/^°/, ""), "conversion · Entrée = copier", () => navigator.clipboard.writeText(String(r)).then(() => toast("Résultat copié", 1500)).catch(() => {}), 1);
  const w = /^(?:g|web|\?)\s+(.+)/i.exec(q); if (w) add("Chercher sur le Web : " + w[1], "DuckDuckGo", () => openUrl("https://duckduckgo.com/?q=" + encodeURIComponent(w[1])), 1);
  const c = /^clip(?:board)?\s*(.*)/i.exec(q); if (c) (rawGet("clip", []) || []).filter((t) => !c[1] || t.toLowerCase().includes(c[1].toLowerCase())).slice(0, 5).forEach((t) => add("Recopier : " + t.replace(/\s+/g, " ").slice(0, 60), "presse-papiers", () => navigator.clipboard.writeText(t).then(() => toast("Copié", 1200)).catch(() => {}), 1));
  [["pluie", "Pluie"], ["vagues", "Vagues"], ["brun", "Bruit brun"], ["blanc", "Bruit blanc"]].forEach(([k, l]) => add("Ambiance : " + l, "son", () => ambStart(k)));
  if (amb) add("Ambiance : arrêter", "son", ambStop); add("Ambiance automatique pendant le Focus : " + (rawGet("ambAuto", false) ? "désactiver" : "activer"), "son", () => { rawSet("ambAuto", !rawGet("ambAuto", false)); toast("Ambiance auto " + (rawGet("ambAuto", false) ? "activée (" + rawGet("ambiance", "pluie") + ")" : "désactivée"), 2500); });
  [30, 45, 60].forEach((n) => add("Rappel de pause toutes les " + n + " min", "bien-être", () => { rawSet("breakEvery", n); lastBreak = Date.now(); toast("Rappel toutes les " + n + " min", 2000); })); add("Désactiver le rappel de pause", "bien-être", () => { rawSet("breakEvery", 0); toast("Rappel désactivé", 1500); });
  ["auto", "on", "off"].forEach((m) => add("Mode économie : " + m, "énergie", () => { rawSet("eco", m); ecoApply(); toast("Mode économie : " + m, 1500); }));
  add("Exporter mes réglages", "sauvegarde", exportAll); add("Importer des réglages", "sauvegarde", importAll);
}];
})();
