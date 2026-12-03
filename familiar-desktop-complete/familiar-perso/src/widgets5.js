/* Familiar v0.11 — widgets : Anniversaires, Minuteurs, Kanban, Courses, Traducteur. Chargé avant app.js. */
(() => {
"use strict";
const { dkey } = window.FPXH, A = (t, c, x) => el(t, c, x);
const head = (box, title) => { box.classList.add("calw"); const h = A("div", "cal-h"), b = A("div", "cal-b"); h.append(A("b", "", title)); box.append(h, b); return [h, b]; };
const btn = (t, f, label, cls) => { const b = A("button", cls || "", t); b.type = "button"; b.setAttribute("aria-label", label || t); b.onclick = f; return b; };
const form = (ph, fn, type, ph2) => { const f = A("div", "cal-f"), i = A("input"); i.placeholder = ph; i.maxLength = 60; const d = type ? A("input") : null; if (d) { d.type = type; d.style.maxWidth = "40%"; if (ph2) d.placeholder = ph2; } const go = () => { const t = i.value.trim(); if (!t) { i.focus(); return; } if (fn(t, d && d.value) !== false) { i.value = ""; if (d) d.value = ""; } };
  i.onkeydown = (e) => e.key === "Enter" && go(); f.append(i); if (d) f.append(d); f.append(btn("+", go, "Ajouter", "go")); return f; };
const days0 = (d) => new Date(d.getFullYear(), d.getMonth(), d.getDate());

/* — Anniversaires : prochain en tête, âge qui arrive, rappel le jour J */
const ANNIV = { name: "Anniversaires", w: 2, h: 2, mount(box, wd) {
  const [, body] = head(box, "Anniversaires"); if (!Array.isArray(wd.b)) wd.b = []; const ul = A("ul", "cal-l"); let seen = "";
  const next = (b) => { const [y, m, d] = b.d.split("-").map(Number), t = days0(new Date()); let n = new Date(t.getFullYear(), m - 1, d); if (n < t) n = new Date(t.getFullYear() + 1, m - 1, d); return { n: Math.round((n - t) / 864e5), age: n.getFullYear() - y }; };
  const paint = () => { ul.replaceChildren(); if (!wd.b.length) ul.append(A("li", "none", "Ajoutez une date de naissance."));
    wd.b.map((b) => ({ b, ...next(b) })).sort((a, c) => a.n - c.n).forEach(({ b, n, age }) => { const li = A("li"); li.append(A("span", "t", n === 0 ? "🎂 !" : "J-" + n), A("span", "n", b.n + (age > 0 && age < 130 ? " · " + age + " ans" : "")), btn("✕", () => { wd.b = wd.b.filter((q) => q !== b); save(); seen = ""; }, "Supprimer", "xb")); ul.append(li); }); };
  body.append(ul, form("Prénom", (t, d) => { if (!d) return false; wd.b.push({ n: t.slice(0, 30), d }); save(); seen = ""; }, "date"));
  return () => { const k = dkey(new Date()) + wd.b.length; if (k === seen) return; seen = k; paint(); const td = dkey(new Date()); if (wd.b.some((b) => next(b).n === 0) && rawGet("bdayToast", "") !== td) { rawSet("bdayToast", td); toast("🎂 Anniversaire aujourd'hui : " + wd.b.filter((b) => next(b).n === 0).map((b) => b.n).join(", "), 7000); window.faceMood && window.faceMood("amused", 4000); } };
} };

/* — Minuteurs multiples (cuisine, lessive…) */
const MINUT = { name: "Minuteurs", w: 2, h: 2, mount(box, wd) {
  const [, body] = head(box, "Minuteurs"); if (!Array.isArray(wd.t)) wd.t = [{ n: "Thé", s: 180 }, { n: "Pâtes", s: 600 }]; const run = {}, ul = A("ul", "cal-l"), fmt = (s) => pad(Math.floor(s / 60)) + ":" + pad(s % 60); let seen = ""; const rem = (x) => (run[x.n] && run[x.n].end ? Math.max(0, Math.round((run[x.n].end - Date.now()) / 1000)) : run[x.n] && run[x.n].left != null ? run[x.n].left : x.s);
  const paint = () => { ul.replaceChildren(); wd.t.forEach((x) => { const li = A("li"), tt = A("span", "t", fmt(rem(x))); tt.dataset.n = x.n; const go = btn(run[x.n] && run[x.n].end ? "❚❚" : "▶", () => { const r = run[x.n]; if (r && r.end) { run[x.n] = { left: rem(x) }; } else { run[x.n] = { end: Date.now() + (rem(x) || x.s) * 1000 }; } seen = ""; }, "Démarrer ou mettre en pause " + x.n, "xb");
      li.append(A("span", "n", x.n), tt, go, btn("↺", () => { delete run[x.n]; seen = ""; }, "Remettre à zéro", "xb"), btn("✕", () => { wd.t = wd.t.filter((q) => q !== x); save(); seen = ""; }, "Supprimer " + x.n, "xb")); ul.append(li); }); };
  body.append(ul, form("Nom", (t, d) => { const m = parseFloat(String(d).replace(",", ".")); if (!(m > 0 && m <= 600) || wd.t.length >= 6) return false; wd.t.push({ n: t.slice(0, 20), s: Math.round(m * 60) }); save(); seen = ""; }, "number", "min"));
  return () => { const k = wd.t.length + "|" + Object.keys(run).map((n) => n + (run[n].end ? 1 : 0)).join(); if (k !== seen) { seen = k; paint(); } wd.t.forEach((x) => { const r = run[x.n]; if (r && r.end) { const s = rem(x), e = ul.querySelector('[data-n="' + CSS.escape(x.n) + '"]'); if (e) e.textContent = fmt(s); if (s === 0) { delete run[x.n]; seen = ""; toast("⏲️ " + x.n + " : terminé !", 8000); try { beep(); } catch {} window.faceMood && window.faceMood("alert", 3000); } } }); };
} };

/* — Kanban : À faire / En cours / Fait (clic = avancer, clic droit = supprimer) */
const KB = ["À faire", "En cours", "Fait"];
const KANBAN = { name: "Kanban", w: 3, h: 2, mount(box, wd) {
  const [, body] = head(box, "Kanban"); if (!Array.isArray(wd.c) || wd.c.length !== 3) wd.c = [[], [], []]; const g = A("div", "kanban"); let seen = "";
  const paint = () => { g.replaceChildren(); wd.c.forEach((col, ci) => { const c = A("div", "kb-col"); c.append(A("h4", "", KB[ci] + " · " + col.length));
    col.forEach((t) => { const b = A("button", "kb-card", t); b.type = "button"; b.title = ci < 2 ? "Clic : avancer · clic droit : supprimer" : "Clic : recommencer · clic droit : supprimer";
      b.onclick = () => { col.splice(col.indexOf(t), 1); wd.c[(ci + 1) % 3].push(t); save(); seen = ""; }; b.oncontextmenu = (e) => { e.preventDefault(); col.splice(col.indexOf(t), 1); save(); seen = ""; }; c.append(b); }); g.append(c); }); };
  body.append(g, form("Nouvelle carte", (t) => { if (wd.c[0].length < 30) { wd.c[0].push(t.slice(0, 60)); save(); seen = ""; } })); return () => { const k = JSON.stringify(wd.c); if (k !== seen) { seen = k; paint(); } };
} };

/* — Liste de courses */
const COURSES = { name: "Courses", w: 2, h: 2, mount(box, wd) {
  const [h, body] = head(box, "Courses"); if (!Array.isArray(wd.i)) wd.i = []; const ul = A("ul", "cal-l"); let seen = ""; h.append(A("span", "sp"), btn("Vider cochés", () => { wd.i = wd.i.filter((x) => !x.d); save(); seen = ""; }, "Retirer les articles cochés"));
  const paint = () => { ul.replaceChildren(); if (!wd.i.length) ul.append(A("li", "none", "Liste vide.")); wd.i.forEach((x) => { const li = A("li"), c = A("input"); c.type = "checkbox"; c.checked = !!x.d; c.setAttribute("aria-label", x.t); c.onchange = () => { x.d = c.checked; save(); seen = ""; }; const n = A("span", "n", x.t); if (x.d) n.style.cssText = "text-decoration:line-through;opacity:.5"; li.append(c, n, btn("✕", () => { wd.i = wd.i.filter((q) => q !== x); save(); seen = ""; }, "Supprimer " + x.t, "xb")); ul.append(li); }); };
  body.append(ul, form("Article", (t) => { if (wd.i.length < 80) { wd.i.push({ t: t.slice(0, 50), d: false }); save(); seen = ""; } })); return () => { const k = JSON.stringify(wd.i); if (k !== seen) { seen = k; paint(); } };
} };

/* — Traducteur : envoie le texte à votre IA (réponse dans la fenêtre IA) */
const LANGS = [["EN", "anglais"], ["ES", "espagnol"], ["DE", "allemand"], ["IT", "italien"], ["FR", "français"], ["JA", "japonais"]];
const TRAD = { name: "Traducteur", w: 2, h: 2, mount(box) {
  const [, body] = head(box, "Traducteur"), ta = A("textarea", "carnet-t"), row = A("div", "cal-f"); ta.placeholder = "Texte à traduire…"; ta.setAttribute("aria-label", "Texte à traduire"); ta.maxLength = 3000; row.style.flexWrap = "wrap";
  LANGS.forEach(([c, l]) => row.append(btn(c, () => { const t = ta.value.trim(); if (!t) { ta.focus(); return; } openAI(); aiSend("Traduis en " + l + ". Réponds uniquement avec la traduction :\n\n" + t); }, "Traduire en " + l)));
  body.append(ta, row, A("p", "hint", "Utilise votre IA (voir ⚙ de l'assistant)."));
} };

Object.assign((window.FPX = window.FPX || {}), { anniversaires: ANNIV, minuteurs: MINUT, kanban: KANBAN, courses: COURSES, traducteur: TRAD });
})();
