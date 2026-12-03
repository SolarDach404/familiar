/* Familiar v0.7 — widgets : Tâches, Météo 7 jours, Moniteur, Actualités (RSS), Presse-papiers, Briefing, Studio, Signal/02. Chargé avant app.js. */
(() => {
"use strict";
const { surface, CALM, dkey, calLocal, calFeeds } = window.FPXH;
/* — Calcul sans eval (la CSP de l'appli interdit eval/Function) : + − × ÷ % et parenthèses */
window.safeCalc = (s) => {
  const t = String(s).replace(/,/g, ".").replace(/(\d)%/g, "($1/100)").match(/\d*\.?\d+|[-+*/()]/g); if (!t) throw new Error("vide"); let i = 0;
  const exp = () => { let v = term(); while (t[i] === "+" || t[i] === "-") { const o = t[i++], r = term(); v = o === "+" ? v + r : v - r; } return v; };
  const term = () => { let v = fac(); while (t[i] === "*" || t[i] === "/") { const o = t[i++], r = fac(); v = o === "*" ? v * r : v / r; } return v; };
  const fac = () => { if (t[i] === "-") { i++; return -fac(); } if (t[i] === "+") { i++; return fac(); } if (t[i] === "(") { i++; const v = exp(); if (t[i++] !== ")") throw new Error("parenthèse"); return v; } const n = parseFloat(t[i++]); if (isNaN(n)) throw new Error("nombre"); return n; };
  const v = exp(); if (i !== t.length) throw new Error("syntaxe"); return v;
};
const A = (t, c, x) => el(t, c, x), mono = "ui-monospace, Consolas, monospace";
const fetchTxt = async (u) => (tauri ? await invoke("fetch_text", { url: u }) : await (await fetch(u)).text());
const openLink = (u) => { if (!/^https?:\/\//.test(u)) return; tauri ? invoke("open_url", { url: u }).catch(() => {}) : window.open(u, "_blank", "noopener"); };
const head = (box, title) => { box.classList.add("calw"); const h = A("div", "cal-h"), b = A("div", "cal-b"); h.append(A("b", "", title)); box.append(h, b); return [h, b]; };
const btn = (t, f, label, cls) => { const b = A("button", cls || "", t); b.type = "button"; b.setAttribute("aria-label", label || t); b.onclick = f; return b; };
const arr = (k) => { const v = rawGet(k, []); return Array.isArray(v) ? v : []; };
const WXI = (c) => (c === 0 ? "☀️" : c < 3 ? "⛅" : c < 4 ? "☁️" : c < 50 ? "🌫️" : c < 70 ? "🌧️" : c < 80 ? "🌨️" : c < 90 ? "🌧️" : "⛈️");
const wxc = { at: 0, j: null, busy: false };
async function wxFetch() { // une seule requête partagée (Météo + Briefing), valable 10 min
  const c = rawGet("wxCity", null); if (!c) return null; if (wxc.j && Date.now() - wxc.at < 10 * 6e4) return wxc.j; if (wxc.busy) return wxc.j;
  wxc.busy = true; try { wxc.j = await (await fetch(`https://api.open-meteo.com/v1/forecast?latitude=${c.lat}&longitude=${c.lon}&current=temperature_2m,weather_code&hourly=precipitation&daily=weather_code,temperature_2m_max,temperature_2m_min&timezone=auto&forecast_days=7`)).json(); wxc.at = Date.now(); wxc.city = c.name; } catch {} wxc.busy = false; return wxc.j;
}
const rainLine = (j) => { const t = j.hourly.time, p = j.hourly.precipitation, now = Date.now(); let i = t.findIndex((x) => new Date(x).getTime() >= now - 36e5); if (i < 0) return ""; for (let k = i; k < i + 6 && k < p.length; k++) if (p[k] >= .2) return "🌧️ Pluie vers " + t[k].slice(11, 13) + " h"; return "Pas de pluie dans les 6 h"; };

/* — Tâches (échéances visibles dans le Calendrier) */
const TODO = { name: "Tâches", w: 2, h: 2, mount(box) {
  const [, body] = head(box, "Tâches"), ul = A("ul", "cal-l"), f = A("div", "cal-f"), ti = A("input"), di = A("input"); let seen = -1;
  ti.placeholder = "Nouvelle tâche"; ti.maxLength = 120; di.type = "date"; di.style.maxWidth = "40%"; di.setAttribute("aria-label", "Échéance");
  const put = (l) => { rawSet("todos", l.slice(0, 200)); CALM.ver++; };
  const add = () => { const t = ti.value.trim(); if (!t) { ti.focus(); return; } put([...arr("todos"), { id: "t" + Date.now(), t, d: di.value, done: false }]); ti.value = ""; di.value = ""; };
  ti.onkeydown = (e) => e.key === "Enter" && add(); f.append(ti, di, btn("+", add, "Ajouter la tâche", "go")); body.append(ul, f);
  const paint = () => { ul.replaceChildren(); const today = dkey(new Date()), L = arr("todos").sort((a, b) => a.done - b.done || (a.d || "9").localeCompare(b.d || "9"));
    if (!L.length) ul.append(A("li", "none", "Rien à faire. Profitez-en."));
    for (const x of L) { const li = A("li"), c = A("input"); c.type = "checkbox"; c.checked = x.done; c.setAttribute("aria-label", x.t); c.onchange = () => put(arr("todos").map((q) => (q.id === x.id ? { ...q, done: c.checked } : q)));
      const n = A("span", "n", x.t); if (x.done) n.style.textDecoration = "line-through", n.style.opacity = ".5"; li.append(c, n);
      if (x.d) { const d = A("span", "t", x.d.slice(5).split("-").reverse().join("/")); if (x.d < today && !x.done) d.style.color = "#d83c30"; li.append(d); }
      li.append(btn("✕", () => put(arr("todos").filter((q) => q.id !== x.id)), "Supprimer " + x.t, "xb")); ul.append(li); } };
  return () => { if (seen === CALM.ver) return; seen = CALM.ver; paint(); };
} };

/* — Météo 7 jours + pluie dans les 6 h */
const WXW = { name: "Météo", w: 2, h: 2, mount(box) {
  const [h, body] = head(box, "Météo"); let at = 0; h.append(A("span", "sp"));
  const paint = (j) => { body.replaceChildren(); h.firstChild.textContent = (wxc.city || "Météo") + " · " + Math.round(j.current.temperature_2m) + "°"; body.append(A("p", "hint", rainLine(j)));
    const ul = A("ul", "cal-l"); j.daily.time.forEach((d, i) => { const li = A("li"); li.append(A("span", "t", new Date(d + "T12:00").toLocaleDateString(undefined, { weekday: "short" })), A("span", "n", WXI(j.daily.weather_code[i])), A("span", "t", Math.round(j.daily.temperature_2m_min[i]) + "° / " + Math.round(j.daily.temperature_2m_max[i]) + "°")); ul.append(li); }); body.append(ul); };
  return () => { if (Date.now() - at < 15 * 6e4) return; if (!rawGet("wxCity", null)) { body.textContent = "Choisissez une ville : cliquez sur la météo en haut."; return; } at = Date.now(); wxFetch().then((j) => (j ? paint(j) : (at = Date.now() - 14 * 6e4, body.textContent = "Météo indisponible (hors ligne)."))); };
} };

/* — Moniteur en points (mesures disponibles dans la page ; CPU/RAM système : voir README) */
const SYSM = { name: "Moniteur", w: 2, h: 2, mount(box) {
  const S = surface(box), ctx = S.ctx; let last = performance.now(), fps = 60, batt = null; navigator.getBattery && navigator.getBattery().then((b) => (batt = b)).catch(() => {});
  return () => { const now = performance.now(), dt = now - last; last = now; if (dt > 0) fps += (1000 / dt - fps) * .05; if (!S.fit()) return; const { W, H } = S; ctx.clearRect(0, 0, W, H);
    const mem = performance.memory, nc = navigator.connection, rows = [["FPS", Math.min(1, fps / 60), Math.round(fps) + ""], ["MÉMOIRE JS", mem ? mem.usedJSHeapSize / mem.jsHeapSizeLimit : 0, mem ? Math.round(mem.usedJSHeapSize / 1048576) + " Mo" : "—"],
      ["BATTERIE", batt ? batt.level : 0, batt ? Math.round(batt.level * 100) + " %" : "—"], ["RÉSEAU", Math.min(1, ((nc && nc.downlink) || 0) / 50), nc && nc.downlink ? nc.downlink + " Mb/s" : "—"]];
    const n = Math.max(8, Math.floor((W - 24) / 9)), sp = (W - 24) / n; ctx.font = "10px " + mono; ctx.textBaseline = "middle";
    rows.forEach(([l, v, txt], r) => { const y = 18 + (r * (H - 30)) / 4; ctx.fillStyle = css("--mute"); ctx.textAlign = "left"; ctx.fillText(l, 12, y); ctx.textAlign = "right"; ctx.fillStyle = css("--ink"); ctx.fillText(txt, W - 12, y);
      for (let i = 0; i < n; i++) { ctx.fillStyle = i < v * n ? pal.acc : "rgba(255,255,255,.12)"; ctx.beginPath(); ctx.arc(14 + i * sp, y + 14, 2.3, 0, 6.283); ctx.fill(); } }); };
} };

/* — Actualités (flux RSS / Atom ; dans l'appli, téléchargés par Rust : aucun blocage CORS) */
const RSSW = { name: "Actualités", w: 2, h: 2, mount(box, wd) {
  const [h, body] = head(box, "Actualités"); if (!Array.isArray(wd.feeds)) wd.feeds = ["https://hnrss.org/frontpage"]; let items = [], at = 0, view = "list", err = "";
  h.append(A("span", "sp"), btn("↻", () => { at = 0; }, "Actualiser"), btn("⚙", () => { view = view === "list" ? "set" : "list"; paint(); }, "Flux suivis"));
  async function load() { at = Date.now(); const out = []; err = ""; for (const u of wd.feeds.slice(0, 4)) { try { const x = new DOMParser().parseFromString(await fetchTxt(u), "text/xml"), host = new URL(u).hostname.replace(/^www\./, "");
      [...x.querySelectorAll("item, entry")].slice(0, 8).forEach((n) => { const q = (s) => n.querySelector(s), t = q("title") && q("title").textContent.trim(), l = q("link") && (q("link").textContent.trim() || q("link").getAttribute("href")); if (t && l) out.push({ t, l, s: host }); }); } catch { err = "Lecture impossible" + (tauri ? "." : " (dans un navigateur, le site peut refuser)."); } }
    items = out.slice(0, 30); paint(); }
  function paint() { body.replaceChildren(); const ul = A("ul", "cal-l");
    if (view === "set") { wd.feeds.forEach((u, i) => { const li = A("li"); li.append(A("span", "n", u), btn("✕", () => { wd.feeds.splice(i, 1); save(); at = 0; paint(); }, "Retirer", "xb")); ul.append(li); });
      const f = A("div", "cal-f"), inp = A("input"); inp.placeholder = "Adresse du flux (https://…)"; const ad = () => { const u = inp.value.trim(); if (/^https:\/\//.test(u) && wd.feeds.length < 4) { wd.feeds.push(u); save(); at = 0; view = "list"; paint(); } }; inp.onkeydown = (e) => e.key === "Enter" && ad(); f.append(inp, btn("Ajouter", ad, "Ajouter le flux", "go")); body.append(ul, f); return; }
    if (err) body.append(A("p", "hint", err)); if (!items.length && !err) ul.append(A("li", "none", "Chargement…"));
    for (const x of items) { const li = A("li"), b = A("button", "n", x.t); b.type = "button"; b.style.cssText = "text-align:left;flex:1;min-width:0;overflow:hidden;text-overflow:ellipsis;white-space:nowrap"; b.title = x.s; b.onclick = () => openLink(x.l); li.append(b); ul.append(li); } body.append(ul); }
  return () => { if (view === "list" && Date.now() - at > 20 * 6e4) load(); };
} };

/* — Presse-papiers : copies faites dans l'appli + presse-papiers lu quand la fenêtre reprend le focus */
let clipWanted = false;
const clipAdd = (t) => { t = String(t || "").trim(); if (!t || t.length > 5000) return; const l = arr("clip").filter((x) => x !== t); l.unshift(t); rawSet("clip", l.slice(0, 20)); CALM.ver++; };
document.addEventListener("copy", () => { try { clipAdd(getSelection().toString()); } catch {} });
const clipPoll = async () => { if (!clipWanted || !document.hasFocus()) return; try { clipAdd(await navigator.clipboard.readText()); } catch {} };
addEventListener("focus", clipPoll); setInterval(clipPoll, 4000);
const CLIP = { name: "Presse-papiers", w: 2, h: 2, mount(box) {
  clipWanted = true; const [h, body] = head(box, "Presse-papiers"), ul = A("ul", "cal-l"); let seen = -1; h.append(A("span", "sp"), btn("Vider", () => { rawSet("clip", []); CALM.ver++; }, "Vider l'historique")); body.append(ul);
  const ask = (i, t) => { openAI(); aiSend(AI_QUICK[i][1] + t); };
  const paint = () => { ul.replaceChildren(); const L = arr("clip"); if (!L.length) ul.append(A("li", "none", "Copiez du texte : il apparaît ici."));
    for (const t of L) { const li = A("li"), b = A("button", "n", t.replace(/\s+/g, " ").slice(0, 90)); b.type = "button"; b.style.cssText = "text-align:left;flex:1;min-width:0;overflow:hidden;text-overflow:ellipsis;white-space:nowrap"; b.title = "Cliquer pour recopier";
      b.onclick = async () => { try { await navigator.clipboard.writeText(t); toast("Copié", 1200); } catch {} }; li.append(b, btn("R", () => ask(0, t), "Résumer avec l'IA", "xb"), btn("T", () => ask(2, t), "Traduire avec l'IA", "xb")); ul.append(li); } };
  return () => { if (seen === CALM.ver) return; seen = CALM.ver; paint(); };
} };

/* — Briefing : météo, agenda, tâches, notes ; bouton pour en demander un résumé à l'IA */
const BRIEF = { name: "Briefing", w: 2, h: 2, mount(box) {
  const [h, body] = head(box, "Briefing"); let seen = "", lines = []; h.append(A("span", "sp"), btn("✦ IA", () => { openAI(); aiSend("Fais mon briefing du jour en 5 lignes maximum, avec un conseil pratique. Mes données :\n" + lines.join("\n")); }, "Résumer avec l'IA"));
  const build = async () => { const today = dkey(new Date()), L = [new Date().toLocaleDateString(undefined, { weekday: "long", day: "numeric", month: "long" })], j = await wxFetch();
    if (j) L.push("Météo " + (wxc.city || "") + " : " + Math.round(j.current.temperature_2m) + "°, max " + Math.round(j.daily.temperature_2m_max[0]) + "°, min " + Math.round(j.daily.temperature_2m_min[0]) + "°. " + rainLine(j));
    const ev = [...calLocal(), ...calFeeds().flatMap((f) => f.items || [])].filter((x) => x.d === today).sort((a, b) => (a.t || "").localeCompare(b.t || "")); L.push(ev.length ? "Agenda : " + ev.map((x) => (x.t ? x.t + " " : "") + x.title).join(" ; ") : "Agenda : rien aujourd'hui.");
    const td = arr("todos").filter((x) => !x.done && (!x.d || x.d <= today)); L.push(td.length ? "Tâches : " + td.slice(0, 6).map((x) => x.t + (x.d && x.d < today ? " (en retard)" : "")).join(" ; ") : "Tâches : tout est fait.");
    const nt = String(store.get("notes", "")).trim().split("\n")[0]; if (nt) L.push("Notes : " + nt.slice(0, 100)); lines = L; body.replaceChildren(); const ul = A("ul", "cal-l"); L.forEach((x) => ul.append(A("li", "", x))); body.append(ul); };
  return () => { const k = dkey(new Date()) + CALM.ver + Math.floor(Date.now() / 6e5); if (k !== seen) { seen = k; build(); } };
} };

/* — Studio : tuiles perso (compteurs du jour, liens rapides) */
const STUDIO = { name: "Studio", w: 2, h: 2, mount(box, wd) {
  const [h, body] = head(box, "Studio"); let edit = false; if (!Array.isArray(wd.tiles)) wd.tiles = [{ l: "Eau (verres)", v: 0, r: 1 }, { l: "Pages lues", v: 0, r: 1 }, { l: "Doc", v: 0, k: "" }];
  h.append(A("span", "sp"), btn("⚙", () => { edit = !edit; paint(); }, "Modifier les tuiles")); const today = dkey(new Date());
  const paint = () => { body.replaceChildren(); for (const x of wd.tiles) if (x.r && x.dd !== today) { x.v = 0; x.dd = today; }
    if (!edit) { const g = A("div", "studio"); for (const x of wd.tiles) { const b = A("button", "tile"); b.type = "button"; b.append(A("b", "", x.k ? "↗" : String(x.v | 0)), A("span", "", x.l)); b.title = x.k ? "Ouvrir le lien" : "Clic : +1 · clic droit : −1";
        b.onclick = () => { if (x.k) openLink(x.k); else { x.v = (x.v | 0) + 1; save(); paint(); } }; b.oncontextmenu = (e) => { e.preventDefault(); if (!x.k) { x.v = Math.max(0, (x.v | 0) - 1); save(); paint(); } }; g.append(b); } body.append(g); return; }
    const ul = A("ul", "cal-l"); wd.tiles.forEach((x, i) => { const li = A("li"), a = A("input"), k = A("input"), r = A("input"); a.value = x.l; a.maxLength = 24; a.setAttribute("aria-label", "Nom"); a.onchange = () => { x.l = a.value.trim() || "Tuile"; save(); };
      k.value = x.k || ""; k.placeholder = "lien (facultatif)"; k.style.maxWidth = "40%"; k.onchange = () => { x.k = /^https?:\/\//.test(k.value.trim()) ? k.value.trim() : ""; save(); }; r.type = "checkbox"; r.checked = !!x.r; r.title = "Remise à zéro chaque jour"; r.onchange = () => { x.r = r.checked ? 1 : 0; save(); };
      li.append(a, k, r, btn("✕", () => { wd.tiles.splice(i, 1); save(); paint(); }, "Supprimer", "xb")); ul.append(li); }); body.append(ul, btn("+ tuile", () => { if (wd.tiles.length < 9) { wd.tiles.push({ l: "Nouvelle", v: 0, r: 1 }); save(); paint(); } }, "Ajouter une tuile", "go")); };
  paint();
} };

/* — Signal/02 : spectre, horloge binaire, jeu de la vie (touches 1 à 3, pointeur sur le widget) */
const S2N = ["SPECTRE", "BINAIRE", "VIE"];
const SIG2 = { name: "Signal/02", w: 2, h: 2, mount(box, wd) {
  const S = surface(box), ctx = S.ctx, N = 24; wd.p = wd.p | 0; let g = new Uint8Array(N * N), nx = 0, over = false, still = 0;
  const seed = () => { g = g.map(() => (Math.random() < .3 ? 1 : 0)); still = 0; };
  S.cv.addEventListener("pointerenter", () => (over = true)); S.cv.addEventListener("pointerleave", () => (over = false));
  addEventListener("keydown", (e) => { if (!over || !box.isConnected || e.ctrlKey || e.altKey || e.metaKey) return; const n = +e.key; if (n >= 1 && n <= 3) { wd.p = n - 1; save(); } });
  seed();
  return (t) => { if (!S.fit()) return; const { W, H } = S, now = performance.now(), v = new Float32Array(N * N), p = wd.p | 0;
    if (p === 0) for (let x = 0; x < N; x++) { const l = Math.min(1, level(x, N, t) * 1.1) * N; for (let y = 0; y < N; y++) v[(N - 1 - y) * N + x] = y < l ? 1 : 0; }
    else if (p === 1) { const d = new Date(), digs = [d.getHours() / 10 | 0, d.getHours() % 10, d.getMinutes() / 10 | 0, d.getMinutes() % 10, d.getSeconds() / 10 | 0, d.getSeconds() % 10], bits = [2, 4, 3, 4, 3, 4];
      digs.forEach((n, c) => { for (let b = 0; b < bits[c]; b++) { const on = (n >> b) & 1; for (let dx = 0; dx < 3; dx++) for (let dy = 0; dy < 3; dy++) v[(N - 3 - b * 4 - dy) * N + (1 + c * 4 + dx)] = on ? 1 : .12; } }); }
    else { if (now > nx) { nx = now + 140; const o = g.slice(); let ch = 0; for (let y = 0; y < N; y++) for (let x = 0; x < N; x++) { let c = 0; for (let dy = -1; dy <= 1; dy++) for (let dx = -1; dx <= 1; dx++) if (dx || dy) c += o[((y + dy + N) % N) * N + ((x + dx + N) % N)]; const a = o[y * N + x] ? (c === 2 || c === 3 ? 1 : 0) : c === 3 ? 1 : 0; if (a !== o[y * N + x]) ch++; g[y * N + x] = a; } still = ch < 3 ? still + 1 : 0; if (still > 12) seed(); }
      for (let i = 0; i < N * N; i++) v[i] = g[i]; }
    ctx.clearRect(0, 0, W, H); const side = Math.min(W - 16, H - 30), ox = (W - side) / 2, oy = 8, c = side / N; ctx.fillStyle = pal.acc;
    for (let y = 0; y < N; y++) for (let x = 0; x < N; x++) { const a = v[y * N + x]; ctx.globalAlpha = .1 + .9 * a; ctx.beginPath(); ctx.arc(ox + (x + .5) * c, oy + (y + .5) * c, c * .34, 0, 6.283); ctx.fill(); }
    ctx.globalAlpha = 1; ctx.fillStyle = css("--mute"); ctx.font = "10px " + mono; ctx.textAlign = "center"; ctx.textBaseline = "middle"; ctx.fillText(S2N[p] + "  ·  1-3", W / 2, H - 11); S.hit(0, H - 22, W, 22, () => { wd.p = (p + 1) % 3; save(); }, "Programme suivant"); };
} };

/* — Séances Focus des 7 derniers jours */
const FSTAT = { name: "Séances", w: 2, h: 2, mount(box) {
  const [, body] = head(box, "Séances Focus"); let seen = "";
  return () => { const s = rawGet("focusStats", {}) || {}, k = dkey(new Date()) + JSON.stringify(s); if (k === seen) return; seen = k; body.replaceChildren();
    const days = [...Array(7)].map((_, i) => { const d = new Date(); d.setDate(d.getDate() - 6 + i); return [d, s[dkey(d)] || 0]; }), mx = Math.max(4, ...days.map((x) => x[1])), g = A("div", "fbars");
    days.forEach(([d, n]) => { const c = A("div", "fb"), bar = A("i"); bar.style.height = (n / mx) * 100 + "%"; c.append(A("b", "", String(n)), bar, A("span", "", d.toLocaleDateString(undefined, { weekday: "narrow" }))); g.append(c); });
    let streak = 0; for (let i = 0; i < 60; i++) { const d = new Date(); d.setDate(d.getDate() - i); if ((s[dkey(d)] || 0) > 0) streak++; else if (i > 0) break; }
    body.append(g, A("p", "hint", days.reduce((a, x) => a + x[1], 0) + " séance(s) sur 7 jours · série : " + streak + " jour(s) · 1 séance = 25 min")); };
} };

Object.assign((window.FPX = window.FPX || {}), { todo: TODO, meteo7: WXW, sysmon: SYSM, rss: RSSW, clipboard: CLIP, briefing: BRIEF, studio: STUDIO, signal02: SIG2, seances: FSTAT });
})();
