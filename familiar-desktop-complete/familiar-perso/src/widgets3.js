/* Familiar v0.9 — widgets : Chrono, Compte à rebours, Habitudes, Humeur, Citation, Fuseaux, Respiration, Mots de passe, Snake. Chargé avant app.js. */
(() => {
"use strict";
const { surface, dkey } = window.FPXH, A = (t, c, x) => el(t, c, x), mono = "ui-monospace, Consolas, monospace";
const head = (box, title) => { box.classList.add("calw"); const h = A("div", "cal-h"), b = A("div", "cal-b"); h.append(A("b", "", title)); box.append(h, b); return [h, b]; };
const btn = (t, f, label, cls) => { const b = A("button", cls || "", t); b.type = "button"; b.setAttribute("aria-label", label || t); b.onclick = f; return b; };
const form = (ph, fn, type) => { const f = A("div", "cal-f"), i = A("input"); i.placeholder = ph; i.maxLength = 60; const d = type ? A("input") : null; if (d) { d.type = type; d.style.maxWidth = "42%"; } const go = () => { const t = i.value.trim(); if (!t) { i.focus(); return; } if (fn(t, d && d.value) !== false) { i.value = ""; if (d) d.value = ""; } };
  i.onkeydown = (e) => e.key === "Enter" && go(); f.append(i); if (d) f.append(d); f.append(btn("+", go, "Ajouter", "go")); return f; };
const dayAgo = (n) => { const d = new Date(); d.setDate(d.getDate() - n); return dkey(d); };

/* — Chronomètre à tours */
const CHRONO = { name: "Chrono", w: 2, h: 2, mount(box) {
  const [, body] = head(box, "Chronomètre"), big = A("div", "chrono-t", "00:00.00"), ul = A("ul", "cal-l"), row = A("div", "cal-f"); let run = false, t0 = 0, acc = 0, laps = [];
  const cur = () => acc + (run ? performance.now() - t0 : 0), fmt = (ms) => pad(Math.floor(ms / 6e4)) + ":" + pad(Math.floor(ms / 1e3) % 60) + "." + pad(Math.floor(ms / 10) % 100);
  const go = btn("▶", () => { if (run) { acc += performance.now() - t0; run = false; } else { t0 = performance.now(); run = true; } go.textContent = run ? "❚❚" : "▶"; }, "Démarrer / pause", "go");
  const lap = btn("Tour", () => { if (cur() > 0) { laps.unshift(fmt(cur())); laps = laps.slice(0, 20); paintL(); } }, "Enregistrer un tour"), rs = btn("Zéro", () => { run = false; acc = 0; laps = []; go.textContent = "▶"; paintL(); }, "Remettre à zéro");
  const paintL = () => { ul.replaceChildren(...laps.map((l, i) => { const li = A("li"); li.append(A("span", "t", "#" + (laps.length - i)), A("span", "n", l)); return li; })); };
  row.append(go, lap, rs); body.append(big, row, ul); return () => { big.textContent = fmt(cur()); };
} };

/* — Comptes à rebours */
const REBOURS = { name: "Rebours", w: 2, h: 2, mount(box, wd) {
  const [, body] = head(box, "Compte à rebours"); if (!Array.isArray(wd.items)) wd.items = []; const ul = A("ul", "cal-l"); let seen = "";
  const paint = () => { ul.replaceChildren(); if (!wd.items.length) ul.append(A("li", "none", "Ajoutez une date à attendre."));
    wd.items.slice().sort((a, b) => a.d.localeCompare(b.d)).forEach((x) => { const n = Math.round((new Date(x.d + "T00:00") - new Date(dkey(new Date()) + "T00:00")) / 864e5), li = A("li"); li.append(A("span", "t", n === 0 ? "Aujourd'hui" : n > 0 ? "J-" + n : "J+" + -n), A("span", "n", x.t), btn("✕", () => { wd.items = wd.items.filter((q) => q !== x); save(); seen = ""; }, "Supprimer", "xb")); ul.append(li); }); };
  body.append(ul, form("Événement", (t, d) => { if (!d) return false; wd.items.push({ t: t.slice(0, 40), d }); save(); seen = ""; }, "date"));
  return () => { const k = dkey(new Date()) + wd.items.length; if (k !== seen) { seen = k; paint(); } };
} };

/* — Habitudes : 7 derniers jours + série */
const HABIT = { name: "Habitudes", w: 2, h: 2, mount(box, wd) {
  const [, body] = head(box, "Habitudes"); if (!Array.isArray(wd.hs)) wd.hs = [{ n: "Boire de l'eau", log: [] }, { n: "Marcher", log: [] }]; const ul = A("ul", "cal-l"); let seen = "";
  const paint = () => { ul.replaceChildren(); const today = dkey(new Date());
    wd.hs.forEach((h) => { const li = A("li"), dots = A("span", "dots"); let s = 0; for (let i = 0; i < 60; i++) { if (h.log.includes(dayAgo(i))) s++; else if (i > 0) break; }
      for (let i = 6; i >= 0; i--) { const d = dayAgo(i), b = A("button", "dot" + (h.log.includes(d) ? " on" : "")); b.type = "button"; b.title = d; b.setAttribute("aria-label", h.n + " " + d); b.onclick = () => { h.log = h.log.includes(d) ? h.log.filter((x) => x !== d) : [...h.log, d].slice(-90); save(); seen = ""; }; dots.append(b); }
      li.append(A("span", "n", h.n), dots, A("span", "t", s + "🔥"), btn("✕", () => { wd.hs = wd.hs.filter((q) => q !== h); save(); seen = ""; }, "Supprimer " + h.n, "xb")); ul.append(li); }); };
  body.append(ul, form("Nouvelle habitude", (t) => { if (wd.hs.length < 8) { wd.hs.push({ n: t.slice(0, 30), log: [] }); save(); seen = ""; } }));
  return () => { const k = dkey(new Date()) + JSON.stringify(wd.hs.map((h) => h.log.length)) + wd.hs.length; if (k !== seen) { seen = k; paint(); } };
} };

/* — Humeur du jour (14 jours) */
const MOODS = ["😞", "😕", "😐", "🙂", "😄"];
const HUMEUR = { name: "Humeur", w: 2, h: 2, mount(box) {
  const [, body] = head(box, "Humeur du jour"), row = A("div", "moods"), bars = A("div", "mbars"), hint = A("p", "hint"); let seen = "";
  const all = () => rawGet("moods", {}) || {}; MOODS.forEach((m, i) => { const b = btn(m, () => { const o = all(); o[dkey(new Date())] = i + 1; rawSet("moods", o); seen = ""; }, "Humeur " + (i + 1) + " sur 5"); row.append(b); });
  body.append(row, bars, hint);
  return () => { const o = all(), k = dkey(new Date()) + JSON.stringify(o); if (k === seen) return; seen = k; bars.replaceChildren(); let sum = 0, n = 0;
    for (let i = 13; i >= 0; i--) { const v = o[dayAgo(i)] || 0, c = A("i"); c.style.height = v ? v * 20 + "%" : "4%"; c.style.opacity = v ? 1 : .25; c.title = dayAgo(i) + (v ? " : " + MOODS[v - 1] : ""); bars.append(c); if (v) { sum += v; n++; } }
    hint.textContent = o[dkey(new Date())] ? "Aujourd'hui : " + MOODS[o[dkey(new Date())] - 1] + (n ? " · moyenne 14 j : " + (sum / n).toFixed(1) + "/5" : "") : "Comment vous sentez-vous ?"; };
} };

/* — Pensée du jour (dictons anciens, domaine public ; vos propres citations en plus) */
const QUOTES = ["Ce n'est pas parce que les choses sont difficiles que nous n'osons pas, c'est parce que nous n'osons pas qu'elles sont difficiles. — Sénèque", "Tu as pouvoir sur ton esprit, pas sur les événements. — Marc Aurèle", "Un voyage de mille lieues commence par un pas. — Lao Tseu", "Pendant que nous hésitons, la vie passe. — Sénèque", "Connais-toi toi-même. — Inscription de Delphes", "Rien n'est permanent, sauf le changement. — Héraclite", "La patience est amère, mais son fruit est doux. — Proverbe", "À cœur vaillant rien d'impossible. — Proverbe", "Mieux vaut tard que jamais. — Proverbe", "Ce qui ne me tue pas me rend plus fort. — Nietzsche", "L'obstacle devient le chemin. — Marc Aurèle", "On ne voit bien qu'avec le cœur. — Saint-Exupéry", "Petit à petit, l'oiseau fait son nid. — Proverbe", "Qui va doucement va sûrement. — Proverbe", "Le meilleur moment pour planter un arbre était il y a vingt ans ; le deuxième meilleur est maintenant. — Proverbe", "Commence là où tu es. — Épictète"];
const CITE = { name: "Pensée", w: 2, h: 2, mount(box, wd) {
  const [h, body] = head(box, "Pensée du jour"), q = A("blockquote", "quote"); let seed = Math.floor(new Date() / 864e5), seen = "";
  const list = () => [...QUOTES, ...(rawGet("quotes", []) || [])]; h.append(A("span", "sp"), btn("↻", () => { seed = Math.floor(Math.random() * 1e6); seen = ""; }, "Autre pensée"));
  body.append(q, form("Ma citation", (t) => { rawSet("quotes", [...(rawGet("quotes", []) || []), t.slice(0, 160)].slice(-30)); seed = list().length - 1; seen = ""; }));
  return () => { const k = seed + "|" + list().length; if (k !== seen) { seen = k; q.textContent = list()[((seed % list().length) + list().length) % list().length]; } };
} };

/* — Fuseaux horaires */
const FUSEAUX = { name: "Fuseaux", w: 2, h: 2, mount(box, wd) {
  const [, body] = head(box, "Heures du monde"); if (!Array.isArray(wd.z)) wd.z = ["Europe/Paris", "America/New_York", "Asia/Tokyo"]; const ul = A("ul", "cal-l"); let n = -1;
  const fmt = (z) => new Intl.DateTimeFormat(undefined, { timeZone: z, hour: "2-digit", minute: "2-digit", weekday: "short" }).format(new Date());
  const paint = () => { ul.replaceChildren(); wd.z.forEach((z) => { const li = A("li"); li.append(A("span", "n", z.split("/").pop().replace(/_/g, " ")), A("span", "t", ""), btn("✕", () => { wd.z = wd.z.filter((q) => q !== z); save(); n = -1; }, "Retirer " + z, "xb")); li.dataset.z = z; ul.append(li); }); n = wd.z.length; };
  body.append(ul, form("Ville (ex. Asia/Dubai)", (t) => { const z = t.trim().replace(/ /g, "_"); try { fmt(z); } catch { toast("Fuseau inconnu : utilisez le format Continent/Ville.", 2800, "warn"); return false; } if (wd.z.length < 6) { wd.z.push(z); save(); n = -1; } }));
  return () => { if (n !== wd.z.length) paint(); ul.querySelectorAll("li[data-z]").forEach((li) => { const t = li.querySelector(".t"), s = fmt(li.dataset.z); if (t.textContent !== s) t.textContent = s; }); };
} };

/* — Respiration guidée : carrée 4-4-4-4 ou 4-7-8 */
const RESP = { name: "Respiration", w: 2, h: 2, mount(box, wd) {
  const S = surface(box), ctx = S.ctx; wd.m = wd.m | 0; const MODES = [["Carrée 4-4-4-4", [["Inspirez", 4, 1], ["Retenez", 4, 1], ["Expirez", 4, 0], ["Retenez", 4, 0]]], ["Apaisante 4-7-8", [["Inspirez", 4, 1], ["Retenez", 7, 1], ["Expirez", 8, 0]]]]; let t0 = performance.now();
  return () => { if (!S.fit()) return; const { W, H } = S, ph = MODES[wd.m][1], tot = ph.reduce((a, p) => a + p[1], 0), t = ((performance.now() - t0) / 1e3) % tot; let acc = 0, i = 0; while (acc + ph[i][1] <= t) acc += ph[i++][1]; const [lab, dur, up] = ph[i], f = (t - acc) / dur, e = f * f * (3 - 2 * f), k = up ? e : 1 - e, r = (Math.min(W, H) / 2 - 30) * (.45 + .55 * k);
    ctx.clearRect(0, 0, W, H); ctx.beginPath(); ctx.arc(W / 2, H / 2 - 6, r, 0, 6.283); ctx.fillStyle = pal.acc; ctx.globalAlpha = .18 + .35 * k; ctx.fill(); ctx.globalAlpha = 1; ctx.lineWidth = 2; ctx.strokeStyle = pal.acc; ctx.stroke();
    ctx.fillStyle = css("--ink"); ctx.font = "15px system-ui"; ctx.textAlign = "center"; ctx.textBaseline = "middle"; ctx.fillText(lab + " · " + Math.ceil(dur - (t - acc)), W / 2, H / 2 - 6); ctx.font = "10px " + mono; ctx.fillStyle = css("--mute"); ctx.fillText(MODES[wd.m][0] + " (clic : changer)", W / 2, H - 12);
    S.hit(0, 0, W, H, () => { wd.m = (wd.m + 1) % MODES.length; save(); t0 = performance.now(); }, "Changer de rythme"); };
} };

/* — Générateur de mots de passe (crypto.getRandomValues) */
const MDP = { name: "Mot de passe", w: 2, h: 2, mount(box, wd) {
  const [, body] = head(box, "Mots de passe"), out = A("input", "pw"), len = A("input"), opt = A("div", "cal-f"), row = A("div", "cal-f"); wd.len = wd.len || 18; wd.sym = wd.sym !== false; wd.num = wd.num !== false; out.readOnly = true; out.setAttribute("aria-label", "Mot de passe généré");
  len.type = "range"; len.min = 8; len.max = 40; len.value = wd.len; len.setAttribute("aria-label", "Longueur");
  const gen = () => { const set = "abcdefghijkmnopqrstuvwxyzABCDEFGHJKLMNPQRSTUVWXYZ" + (wd.num ? "23456789" : "") + (wd.sym ? "!@#$%&*?-_=+" : ""), r = new Uint32Array(wd.len), lim = Math.floor(4294967296 / set.length) * set.length; let s = ""; while (s.length < wd.len) { crypto.getRandomValues(r); for (const x of r) if (x < lim && s.length < wd.len) s += set[x % set.length]; } out.value = s; };
  const chk = (t, k) => { const l = A("label", "", " " + t), c = A("input"); c.type = "checkbox"; c.checked = wd[k]; c.onchange = () => { wd[k] = c.checked; save(); gen(); }; l.prepend(c); return l; };
  len.oninput = () => { wd.len = +len.value; save(); gen(); }; opt.append(chk("chiffres", "num"), chk("symboles", "sym"));
  row.append(btn("↻ Autre", gen, "Générer un autre mot de passe"), btn("Copier", async () => { try { await navigator.clipboard.writeText(out.value); toast("Copié (effacé du presse-papiers dans 30 s)", 2500); setTimeout(async () => { try { if ((await navigator.clipboard.readText()) === out.value) navigator.clipboard.writeText(""); } catch {} }, 30000); } catch {} }, "Copier", "go"));
  body.append(out, len, opt, row, A("p", "hint", "Généré ici, jamais envoyé ni enregistré.")); gen();
} };

/* — Snake (flèches, pointeur sur le widget ; clic : démarrer / pause) */
const SNAKE = { name: "Snake", w: 2, h: 2, mount(box, wd) {
  const S = surface(box), ctx = S.ctx, N = 16; let s, dir, nd, food, dead, paused = true, acc = 0, last = performance.now(), over = false;
  const reset = () => { s = [[8, 8], [7, 8], [6, 8]]; dir = nd = [1, 0]; dead = false; put(); }, put = () => { do food = [Math.random() * N | 0, Math.random() * N | 0]; while (s.some((c) => c[0] === food[0] && c[1] === food[1])); };
  S.cv.addEventListener("pointerenter", () => (over = true)); S.cv.addEventListener("pointerleave", () => (over = false)); reset();
  addEventListener("keydown", (e) => { if (!over || !box.isConnected) return; const m = { ArrowUp: [0, -1], ArrowDown: [0, 1], ArrowLeft: [-1, 0], ArrowRight: [1, 0], w: [0, -1], s: [0, 1], a: [-1, 0], d: [1, 0] }[e.key]; if (!m) return; e.preventDefault(); if (m[0] + dir[0] || m[1] + dir[1]) nd = m; if (paused && !dead) paused = false; });
  return () => { const now = performance.now(), dt = now - last; last = now; if (!S.fit()) return; const { W, H } = S;
    if (!paused && !dead) { acc += dt; while (acc > 120) { acc -= 120; dir = nd; const h = [(s[0][0] + dir[0] + N) % N, (s[0][1] + dir[1] + N) % N]; if (s.some((c) => c[0] === h[0] && c[1] === h[1])) { dead = true; break; } s.unshift(h); if (h[0] === food[0] && h[1] === food[1]) { put(); const sc = s.length - 3; if (sc > (wd.best | 0)) { wd.best = sc; save(); } } else s.pop(); } }
    ctx.clearRect(0, 0, W, H); const side = Math.min(W - 16, H - 28), ox = (W - side) / 2, oy = 6, c = side / N; ctx.strokeStyle = "rgba(255,255,255,.12)"; ctx.strokeRect(ox, oy, side, side);
    ctx.fillStyle = "#d83c30"; ctx.fillRect(ox + food[0] * c + 2, oy + food[1] * c + 2, c - 4, c - 4); ctx.fillStyle = pal.acc; s.forEach((p, i) => { ctx.globalAlpha = i ? .75 : 1; ctx.fillRect(ox + p[0] * c + 1, oy + p[1] * c + 1, c - 2, c - 2); }); ctx.globalAlpha = 1;
    ctx.fillStyle = css("--mute"); ctx.font = "10px " + mono; ctx.textAlign = "center"; ctx.textBaseline = "middle"; ctx.fillText((dead ? "Perdu · clic : rejouer" : paused ? "Clic ou flèche : jouer" : "Score " + (s.length - 3)) + " · record " + (wd.best | 0), W / 2, H - 10);
    S.hit(0, 0, W, H, () => { if (dead) { reset(); paused = false; } else paused = !paused; }, "Jouer / pause"); };
} };

Object.assign((window.FPX = window.FPX || {}), { chrono: CHRONO, rebours: REBOURS, habitudes: HABIT, humeur: HUMEUR, pensee: CITE, fuseaux: FUSEAUX, respiration: RESP, mdp: MDP, snake: SNAKE });
})();
