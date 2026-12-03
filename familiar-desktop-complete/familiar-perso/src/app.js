"use strict";
const $ = (id) => document.getElementById(id);
const tauri = window.__TAURI__;
// Aperçu navigateur : fausses apps si Tauri est absent.
const invoke = tauri ? tauri.core.invoke
  : async (c) => (c === "list_apps" ? ["Navigateur", "Musique", "Notes", "Terminal", "Photos", "Jeux"].map((n) => ({ name: n, path: n })) : ["running_windows", "app_icons", "list_monitors"].includes(c) ? [] : null);
const THEMES = ["nuit", "papier", "braise", "tty"];
// Profils : chaque profil a ses propres réglages (thème, fond, ambiance, widgets, Dock).
// Le profil « Principal » (p1) garde les clés d'origine : rien à migrer, vos réglages actuels sont conservés.
const rawGet = (k, d) => { try { return JSON.parse(localStorage.getItem(k)) ?? d; } catch { return d; } };
const rawSet = (k, v) => { try { localStorage.setItem(k, JSON.stringify(v)); } catch {} };
const PKEYS = ["theme", "custom", "vizScene", "signalMode", "notes", "layoutV", "widgets", "pins", "wallpaper", "veil"];
let profiles = rawGet("profiles", null);
profiles = Array.isArray(profiles) ? profiles.filter((p) => p && typeof p.id === "string" && typeof p.name === "string") : [];
if (!profiles.some((p) => p.id === "p1")) profiles.unshift({ id: "p1", name: "Principal" });
let curId = rawGet("profile", "p1");
if (!profiles.some((p) => p.id === curId)) curId = "p1";
const pk = (k, id = curId) => (id !== "p1" && PKEYS.includes(k) ? id + ":" + k : k);
const store = {
  get(k, d) { return rawGet(pk(k), d); },
  set(k, v) { rawSet(pk(k), v); },
};
function toast(msg, ms = 2500, cls = "") { // message temporaire : disparaît tout seul (2 à 3 s), ne bloque rien
  let box = $("toasts"); if (!box) { box = el("div"); box.id = "toasts"; box.setAttribute("role", "status"); document.body.append(box); }
  const t = el("div", "toast " + cls, msg); box.append(t); requestAnimationFrame(() => t.classList.add("in"));
  setTimeout(() => { t.classList.remove("in"); setTimeout(() => t.remove(), 300); }, ms);
}
const pad = (n) => String(n).padStart(2, "0");
const el = (tag, cls, txt) => Object.assign(document.createElement(tag), { className: cls || "", textContent: txt ?? "" });

/* ---------- Boucle d'animation unique (30 i/s, en pause si la fenêtre est masquée) ---------- */
const tickers = new Set();
let last = 0;
requestAnimationFrame(function frame(ts) {
  requestAnimationFrame(frame);
  if (document.hidden || ts - last < (batt && !batt.charging ? 66 : 33)) return;
  last = ts;
  tickers.forEach((f) => { try { f(ts / 1000); } catch (e) { f._e = (f._e | 0) + 1; if (f._e === 1) window.fpLog && window.fpLog("widget", e); if (f._e > 30) tickers.delete(f); } }); // un widget qui plante ne bloque pas les autres
});

/* ---------- Thèmes + fond d'écran génératif ---------- */
const css = (v) => getComputedStyle(document.body).getPropertyValue(v).trim();
let pal = { bg: "#000", acc: "#fff", w: ["#000", "#000", "#000"] };
const TOKENS = ["--bg", "--bg2", "--ink", "--mute", "--acc", "--w1", "--w2", "--w3"];
const lum = (h) => (parseInt(h.slice(1, 3), 16) * .299 + parseInt(h.slice(3, 5), 16) * .587 + parseInt(h.slice(5, 7), 16) * .114) / 255;
function setTheme(t) {
  document.body.dataset.theme = t; store.set("theme", t);
  const cu = t === "perso" ? store.get("custom", null) : null;
  [...TOKENS, "--glass"].forEach((k) => (cu ? document.body.style.setProperty(k, cu[k]) : document.body.style.removeProperty(k)));
  document.body.style.colorScheme = cu ? (lum(cu["--bg"]) > .5 ? "light" : "dark") : "";
  pal = { bg: css("--bg"), acc: css("--acc"), w: [css("--w1"), css("--w2"), css("--w3")] };
}
const bg = $("bg"), bx = bg.getContext("2d");
function sizeBg() { bg.width = Math.ceil(innerWidth / 4); bg.height = Math.ceil(innerHeight / 4); }
sizeBg(); addEventListener("resize", sizeBg);
tickers.add((t) => {
  if (document.body.classList.contains("haswp")) return;
  const W = bg.width, H = bg.height;
  bx.globalAlpha = 1; bx.fillStyle = pal.bg; bx.fillRect(0, 0, W, H);
  pal.w.forEach((c, i) => {
    const x = W * (.5 + .4 * Math.sin(t * .07 + i * 2.1)), y = H * (.5 + .4 * Math.cos(t * .05 + i * 1.7)), r = Math.max(W, H) * .6;
    const g = bx.createRadialGradient(x, y, 0, x, y, r);
    g.addColorStop(0, c); g.addColorStop(1, c + "00");
    bx.globalAlpha = .6; bx.fillStyle = g; bx.fillRect(0, 0, W, H);
  });
});

/* ---------- Batterie ---------- */
let batt = null;
(async () => {
  try {
    batt = await navigator.getBattery();
    const up = () => ($("battery").textContent = `${Math.round(batt.level * 100)} %${batt.charging ? " ⚡" : ""}`);
    up(); batt.onlevelchange = up; batt.onchargingchange = up;
  } catch {}
})();

/* ---------- Thème « Surprise me » + code de partage ---------- */
const hsl = (h, s, l) => {
  h = ((h % 360) + 360) % 360; s /= 100; l /= 100;
  const q = s * Math.min(l, 1 - l), f = (n) => { const k = (n + h / 30) % 12; return l - q * Math.max(-1, Math.min(k - 3, 9 - k, 1)); };
  return "#" + [f(0), f(8), f(4)].map((x) => Math.round(x * 255).toString(16).padStart(2, "0")).join("");
};
function applyCustom(vals) {
  const c = {}; TOKENS.forEach((k, i) => (c[k] = vals[i]));
  c["--glass"] = `color-mix(in srgb, ${c["--bg2"]} 60%, transparent)`;
  store.set("custom", c); setTheme("perso");
}
const surprise = () => {
  const h = Math.random() * 360, d = h + 40 + Math.random() * 120;
  applyCustom([hsl(h, 40, 7), hsl(h, 35, 13), hsl(h, 30, 93), hsl(h, 15, 62), hsl(d, 85, 62), hsl(h, 60, 25), hsl(d, 55, 22), hsl(h + 80, 50, 20)]);
};
function shareTheme() {
  const c = store.get("custom", null); if (!c) return;
  const code = "FD-" + btoa(JSON.stringify(TOKENS.map((k) => c[k])));
  Promise.resolve().then(() => navigator.clipboard.writeText(code)).catch(() => prompt("Code du thème", code));
}
function importTheme() {
  const raw = prompt("Collez un code de thème"); if (!raw) return;
  try {
    const v = JSON.parse(atob(raw.trim().replace(/^FD-/, "")));
    if (Array.isArray(v) && v.length === 8 && v.every((x) => /^#[0-9a-f]{6}$/i.test(x))) applyCustom(v); else alert("Code invalide");
  } catch { alert("Code invalide"); }
}

/* ---------- Musique : session multimédia du système (Windows / Linux) + spectre audio local ---------- */
let media = { active: false, title: "", artist: "", app: "", playing: false, position: 0, duration: 0 };
let mediaAt = 0, cover = "";
const spec = new Float32Array(32); let specAt = -1e9;
const specLive = () => performance.now() - specAt < 1500;
const musicOn = () => specLive() || media.playing;
function level(i, n, t) {
  if (specLive()) return spec[Math.min(31, Math.floor((i * 32) / n))];
  if (media.playing) return Math.max(0, .35 + .3 * Math.sin(i * .5 + t * 3) + .25 * Math.sin(i * .21 - t * 2.1) * Math.sin(t * 1.3));
  return .03;
}
function mediaCtl(a) {
  if (tauri) invoke("media_control", { action: a }).catch(() => {});
  else if (a === "toggle") { media.playing = !media.playing; mediaAt = performance.now(); }
}
if (tauri) {
  tauri.event.listen("media", (e) => {
    const m = e.payload;
    if (m.cover !== null && m.cover !== undefined) cover = m.cover;
    if (!m.active) cover = "";
    media = m; mediaAt = performance.now(); paintIsland();
  });
  tauri.event.listen("spectrum", (e) => { for (let i = 0; i < 32; i++) spec[i] = (e.payload[i] || 0) / 255; specAt = performance.now(); });
} else { // aperçu navigateur
  media = { active: true, title: "Morceau d’exemple", artist: "Aperçu navigateur", app: "demo", playing: true, position: 42, duration: 215 }; mediaAt = performance.now();
}

/* ---------- Catalogue de widgets ---------- */
const DIGITS = ["111101101101111", "010110010010111", "111001111100111", "111001111001111", "101101111001001",
  "111100111001111", "111100111101111", "111001001001001", "111101111101111", "111101111001111"];
const MODES = ["Onde", "Pouls", "Écho", "Horloge", "Visage", "Torus", "Ticker"];
const P = 10; // pas de la matrice de points (px)

function clockCells(cols, rows) {
  const d = new Date(), s = pad(d.getHours()) + ":" + pad(d.getMinutes()), S = cols >= 34 ? 2 : 1;
  const x0 = Math.floor((cols - 17 * S) / 2), y0 = Math.floor((rows - 5 * S) / 2), on = new Set();
  let x = x0;
  for (const ch of s) {
    if (ch === ":") {
      if (d.getSeconds() % 2 === 0) for (const r of [1, 3]) for (let a = 0; a < S; a++) for (let b = 0; b < S; b++) on.add((y0 + r * S + b) * cols + x + a);
      x += 2 * S; continue;
    }
    const g = DIGITS[+ch];
    for (let i = 0; i < 15; i++) if (g[i] === "1")
      for (let a = 0; a < S; a++) for (let b = 0; b < S; b++) on.add((y0 + Math.floor(i / 3) * S + b) * cols + x + (i % 3) * S + a);
    x += 4 * S;
  }
  return on;
}

const LET = ["010101111101101", "110101110101110", "011100100100011", "110101101101110", "111100110100111", "111100110100100",
  "011100101101011", "101101111101101", "111010010010111", "001001001101010", "101101110101101", "100100100100111", "101111111101101",
  "110101101101101", "010101101101010", "110101110100100", "010101101111011", "110101110101101", "011100010001110", "111010010010010",
  "101101101101111", "101101101101010", "101101111111101", "101101010101101", "101101010010010", "111001010100111"];
const FONT = Object.fromEntries([..."ABCDEFGHIJKLMNOPQRSTUVWXYZ"].map((c, i) => [c, LET[i]]));
FONT["-"] = "000000111000000"; FONT["."] = "000000000000010";
const glyph = (ch) => (/\d/.test(ch) ? DIGITS[+ch] : FONT[ch] || "000000000000000");

function faceCells(cols, rows, t, bass) {
  const on = new Set(), cx = Math.floor(cols / 2), cy = Math.floor(rows / 2);
  const ew = Math.max(3, Math.round(cols * .11)), eh = t % 4 > 3.85 ? 1 : Math.max(4, Math.round(rows * .32));
  const gx = Math.round(Math.sin(t * .6) * 2), gy = Math.round(Math.sin(t * .43));
  const dx = Math.round(cols * .2), ey = cy - Math.round(rows * .1) + gy;
  for (const s of [-1, 1]) for (let a = 0; a < ew; a++) for (let b = 0; b < eh; b++) on.add((ey - (eh >> 1) + b) * cols + cx + s * dx + gx - (ew >> 1) + a);
  const my = cy + Math.round(rows * .28), mw = Math.round(cols * .16), mh = 1 + Math.round(bass * 3);
  for (let a = 0; a < mw; a++) for (let b = 0; b < mh; b++) on.add((my + b) * cols + cx - (mw >> 1) + a);
  return on;
}

function torusCells(cols, rows, t, bass) {
  const out = new Float32Array(cols * rows), zb = new Float32Array(cols * rows);
  const A = t * .8, B = t * .5, cA = Math.cos(A), sA = Math.sin(A), cB = Math.cos(B), sB = Math.sin(B);
  const K2 = 5, K1 = (rows * .46 * K2 / 3) * (1 + bass * .25), cx = cols / 2, cy = rows / 2;
  for (let th = 0; th < 6.283; th += .2) {
    const ct = Math.cos(th), st = Math.sin(th), r = 2 + ct;
    for (let ph = 0; ph < 6.283; ph += .08) {
      const cp = Math.cos(ph), sp = Math.sin(ph), x = r * cp, y = r * sp, z = st;
      const y2 = y * cA - z * sA, z2 = y * sA + z * cA, x3 = x * cB - y2 * sB, y3 = x * sB + y2 * cB;
      const ny = ct * sp, nz = st, ny2 = ny * cA - nz * sA, nz2 = ny * sA + nz * cA, ny3 = ct * cp * sB + ny2 * cB;
      const ooz = 1 / (K2 + z2), xp = Math.round(cx + K1 * x3 * ooz), yp = Math.round(cy + K1 * y3 * ooz);
      if (xp < 0 || xp >= cols || yp < 0 || yp >= rows) continue;
      const i = yp * cols + xp;
      if (ooz > zb[i]) { zb[i] = ooz; out[i] = Math.max(.15, Math.min(1, .55 + .45 * (ny3 * .7 - nz2 * .7))); }
    }
  }
  return out;
}

function tickerCells(cols, rows, t) {
  const raw = media.active ? media.title + " - " + media.artist : "FAMILIAR PERSO";
  const text = raw.normalize("NFD").replace(/[\u0300-\u036f]/g, "").toUpperCase();
  const S = rows >= 10 ? 2 : 1, step = 4 * S, total = text.length * step, on = new Set();
  const x0 = Math.floor(cols - ((t * 9) % (total + cols))), y0 = Math.floor((rows - 5 * S) / 2);
  for (let k = 0; k < text.length; k++) {
    const g = glyph(text[k]), gx = x0 + k * step;
    if (gx > cols || gx + step < 0) continue;
    for (let i = 0; i < 15; i++) if (g[i] === "1")
      for (let p = 0; p < S; p++) for (let q = 0; q < S; q++) { const x = gx + (i % 3) * S + p; if (x >= 0 && x < cols) on.add((y0 + Math.floor(i / 3) * S + q) * cols + x); }
  }
  return on;
}

/* Lien collé -> adresse à afficher dans le cadre (https uniquement). */
function embedUrl(raw) {
  let u;
  try { u = new URL(/^[a-z][a-z0-9+.-]*:\/\//i.test(raw) ? raw : "https://" + raw); } catch { return null; }
  if (u.protocol !== "https:" || u.username || u.password) return null;
  const h = u.hostname.replace(/^www\./, ""), id = /^[\w-]{11}$/, yt = (p) => `https://www.youtube-nocookie.com/embed/${p}`;
  let src = u.href;
  if (h === "youtu.be") { const v = u.pathname.slice(1); if (!id.test(v)) return null; src = yt(v); }
  else if (["youtube.com", "m.youtube.com", "music.youtube.com"].includes(h)) {
    const v = u.searchParams.get("v"), list = u.searchParams.get("list"), sh = u.pathname.match(/^\/(?:shorts|embed)\/([\w-]{11})$/);
    if (v && id.test(v)) src = yt(v);
    else if (sh) src = yt(sh[1]);
    else if (list && /^[\w-]+$/.test(list)) src = yt("videoseries?list=" + list);
    else return null;
  } else if (h === "open.spotify.com") {
    const p = u.pathname.replace(/^\/intl-[\w-]+/, "").replace(/^\/embed/, "");
    if (!/^\/(track|album|playlist|episode|show|artist)\/[A-Za-z0-9]+$/.test(p)) return null;
    src = "https://open.spotify.com/embed" + p;
  }
  return { src, href: u.href };
}
const openExternal = (url) => (tauri ? invoke("open_url", { url }).catch(() => {}) : window.open(url, "_blank", "noopener"));

/* ---------- Marché : cours Binance (données publiques, sans clé) ---------- */
const MK = {
  d: {}, t: {}, ver: 0, err: false,
  load(s, i, n) {
    const k = s + i + n, now = Date.now();
    if (now - (this.t[k] || 0) < 25000) return;
    this.t[k] = now;
    fetch("https://data-api.binance.vision/api/v3/klines?symbol=" + s + "&interval=" + i + "&limit=" + n)
      .then((r) => { if (!r.ok) throw 0; return r.json(); })
      .then((d) => { this.d[k] = d.map((x) => ({ o: +x[1], h: +x[2], l: +x[3], c: +x[4], v: +x[5] })); this.err = false; this.ver++; })
      .catch(() => { this.err = true; this.ver++; this.t[k] = now - 15000; });
  },
};
const MK_FAV = ["BTCUSDT", "ETHUSDT", "SOLUSDT", "BNBUSDT", "XRPUSDT"], MK_OK = /^[A-Z0-9]{5,12}$/;
const mkFp = (v) => (v >= 100 ? v.toFixed(2) : v >= 1 ? v.toFixed(3) : v.toPrecision(4));
const mkPct = (a, b) => (b / a - 1) * 100;
function mkSpark(ctx, d, x, y, w, h, col) {
  const c = d.map((k) => k.c), mn = Math.min(...c), mx = Math.max(...c);
  ctx.strokeStyle = col; ctx.lineWidth = 1.6; ctx.lineJoin = "round"; ctx.beginPath();
  c.forEach((v, i) => { const px = x + (i * w) / (c.length - 1), py = y + h - ((v - mn) / (mx - mn || 1)) * h; i ? ctx.lineTo(px, py) : ctx.moveTo(px, py); });
  ctx.stroke();
}

const WIDGETS = {
  screen: { name: "Écran", w: 3, h: 2, mount(box, wd) {
    box.classList.add("screen");
    const bar = el("div", "scr-bar"), inp = el("input", "scr-in"), go = el("button", "", "Ouvrir"), ext = el("button", "", "↗"), clr = el("button", "", "✕"), view = el("div", "scr-view");
    inp.type = "text"; inp.placeholder = "Collez un lien (YouTube, Spotify, site…)"; inp.setAttribute("aria-label", "Lien à afficher");
    ext.title = "Ouvrir dans le navigateur"; clr.title = "Retirer le lien";
    bar.append(inp, go, ext, clr); box.append(bar, view);
    const msg = (t) => { view.replaceChildren(el("div", "scr-empty", t)); };
    function show() {
      box.classList.toggle("has", !!wd.url);
      const r = wd.url && embedUrl(wd.url);
      if (!r) { inp.value = ""; msg("YouTube, Spotify et la plupart des pages fonctionnent. Si une page reste vide, elle refuse l’affichage dans un cadre : utilisez ↗."); return; }
      inp.value = wd.url;
      const f = document.createElement("iframe");
      f.src = r.src; f.title = "Écran"; f.loading = "lazy"; f.allowFullscreen = true;
      f.setAttribute("sandbox", "allow-scripts allow-same-origin allow-popups allow-forms");
      f.allow = "autoplay; encrypted-media; picture-in-picture; fullscreen";
      view.replaceChildren(f);
    }
    go.onclick = () => {
      const r = embedUrl(inp.value.trim());
      if (!r) { msg("Lien non valide : il doit commencer par https:// (vidéo YouTube ou titre Spotify pour ces services)."); return; }
      wd.url = r.href; save(); show();
    };
    inp.onkeydown = (e) => { if (e.key === "Enter") go.click(); };
    clr.onclick = () => { wd.url = ""; save(); show(); };
    ext.onclick = () => { const r = embedUrl(inp.value.trim() || wd.url || ""); if (r) openExternal(r.href); };
    show();
  } },
  music: { name: "Musique", w: 4, h: 2, mount(box) {
    box.classList.add("music");
    box.insertAdjacentHTML("beforeend", '<div class="cover">♪</div><div class="mi"><div class="mt"></div><div class="ma"></div><canvas class="mbars"></canvas><div class="prog"><i></i></div><div class="ctl"><button data-a="prev" aria-label="Précédent">⏮</button><button data-a="toggle" class="pp" aria-label="Lecture / pause">▶</button><button data-a="next" aria-label="Suivant">⏭</button></div></div>');
    const q = (s) => box.querySelector(s), cv = q(".mbars"), ctx = cv.getContext("2d"), dpr = devicePixelRatio || 1;
    box.querySelectorAll("[data-a]").forEach((b) => (b.onclick = () => mediaCtl(b.dataset.a)));
    const mn = el("button", "mmin", "–"); mn.type = "button"; mn.setAttribute("aria-label", "Réduire / agrandir le lecteur");
    const setMini = (v) => { box.classList.toggle("mini", v); mn.textContent = v ? "▢" : "–"; store.set("musicMini", v); };
    mn.onclick = (e) => { e.stopPropagation(); setMini(!box.classList.contains("mini")); }; box.append(mn); setMini(!!store.get("musicMini", false));
    const r = cv.getBoundingClientRect(); cv.width = r.width * dpr; cv.height = r.height * dpr;
    let shown = "", shownCover = null;
    return (t) => {
      const key = media.title + "|" + media.artist + "|" + media.active;
      if (key !== shown) {
        shown = key;
        q(".mt").textContent = media.active ? media.title || "Sans titre" : "Aucune musique";
        q(".ma").textContent = media.active ? media.artist : "Lancez Spotify ou YouTube Music";
      }
      if (cover !== shownCover) {
        shownCover = cover; q(".cover").style.backgroundImage = cover ? `url("${cover}")` : ""; q(".cover").textContent = cover ? "" : "♪";
      }
      q(".pp").textContent = media.playing ? "⏸" : "▶";
      const pos = media.position + (media.playing ? (performance.now() - mediaAt) / 1000 : 0);
      q(".prog i").style.width = (media.duration > 0 ? Math.min(100, (pos / media.duration) * 100) : 0) + "%";
      const w = cv.width / dpr, h = cv.height / dpr, n = 28, bw = w / n;
      ctx.setTransform(dpr, 0, 0, dpr, 0, 0); ctx.clearRect(0, 0, w, h); ctx.fillStyle = pal.acc;
      for (let i = 0; i < n; i++) { const v = level(i, n, t), bh = Math.max(2, v * h); ctx.globalAlpha = .4 + .6 * v; ctx.fillRect(i * bw + 1.5, h - bh, bw - 3, bh); }
    };
  } },
  viz: { name: "Visualiseur", w: 4, h: 2, mount(box) {
    const cv = el("canvas"), tag = el("span", "tag"); box.append(cv, tag);
    const ctx = cv.getContext("2d"), dpr = devicePixelRatio || 1, SC = ["Barres", "Orbite", "Aura"];
    const r = box.getBoundingClientRect(); cv.width = (r.width - 24) * dpr; cv.height = (r.height - 24) * dpr;
    let sc = store.get("vizScene", 0); tag.textContent = SC[sc];
    box.addEventListener("click", () => { if (document.body.classList.contains("editing")) return; sc = (sc + 1) % 3; store.set("vizScene", sc); tag.textContent = SC[sc]; });
    return (t) => {
      const w = cv.width / dpr, h = cv.height / dpr, cx = w / 2, cy = h / 2, r0 = Math.min(w, h) * .26;
      ctx.setTransform(dpr, 0, 0, dpr, 0, 0); ctx.clearRect(0, 0, w, h); ctx.globalAlpha = 1; ctx.fillStyle = ctx.strokeStyle = pal.acc;
      if (sc === 0) {
        const n = 32, bw = w / n;
        for (let i = 0; i < n; i++) { const v = level(i, n, t), bh = Math.max(3, v * h * .9); ctx.globalAlpha = .45 + .55 * v; ctx.beginPath(); ctx.roundRect(i * bw + 2, h - bh, bw - 4, bh, 3); ctx.fill(); }
        return;
      }
      const n = 64; ctx.lineWidth = 2.5; ctx.lineCap = "round"; ctx.beginPath();
      for (let i = 0; i < n; i++) {
        const v = level(i < 32 ? i : 63 - i, 32, t), a = (i / n) * 6.283 + t * .25;
        if (sc === 1) { ctx.moveTo(cx + Math.cos(a) * r0, cy + Math.sin(a) * r0); ctx.lineTo(cx + Math.cos(a) * (r0 + 6 + v * r0 * 1.3), cy + Math.sin(a) * (r0 + 6 + v * r0 * 1.3)); }
        else { const rr = r0 * (1 + v * .9), x = cx + Math.cos(a) * rr, y = cy + Math.sin(a) * rr; i ? ctx.lineTo(x, y) : ctx.moveTo(x, y); }
      }
      if (sc === 2) { ctx.closePath(); ctx.globalAlpha = .25; ctx.fill(); ctx.globalAlpha = 1; }
      ctx.stroke();
    };
  } },
  signal: { name: "Signal", w: 4, h: 2, mount(box) {
    const cv = el("canvas"), tag = el("span", "tag"); box.append(cv, tag);
    const ctx = cv.getContext("2d"), dpr = devicePixelRatio || 1;
    const r = box.getBoundingClientRect(); cv.width = (r.width - 24) * dpr; cv.height = (r.height - 24) * dpr;
    let mode = store.get("signalMode", 0);
    const paintTag = () => { tag.textContent = MODES[mode] + (mode === 4 ? " · clic = IA (ici : changer)" : ""); tag.style.pointerEvents = mode === 4 ? "auto" : "none"; };
    paintTag();
    // Programme « Visage » : un clic sur le visage ouvre l'assistant ; un clic sur le nom du programme passe au suivant.
    box.addEventListener("click", (e) => {
      if (document.body.classList.contains("editing")) return;
      if (mode === 4 && !e.target.closest(".tag")) { openAI(); return; }
      mode = (mode + 1) % MODES.length; store.set("signalMode", mode); paintTag();
    });
    return (t) => {
      const w = cv.width / dpr, h = cv.height / dpr, cols = Math.floor(w / P), rows = Math.floor(h / P);
      ctx.setTransform(dpr, 0, 0, dpr, 0, 0); ctx.clearRect(0, 0, w, h);
      const ox = (w - cols * P) / 2 + P / 2, oy = (h - rows * P) / 2 + P / 2, cx = cols / 2, cy = rows / 2;
      const on = musicOn(), bass = on ? (level(0, 32, t) + level(1, 32, t) + level(2, 32, t)) / 3 : 0;
      const clk = mode === 3 ? clockCells(cols, rows) : mode === 4 ? faceCells(cols, rows, t, bass) : mode === 6 ? tickerCells(cols, rows, t) : null;
      const tor = mode === 5 ? torusCells(cols, rows, t, bass) : null;
      ctx.fillStyle = pal.acc;
      for (let c = 0; c < cols; c++) {
        const hg = on ? Math.max(1, level(c, cols, t) * rows) : (Math.sin(c * .45 + t * 2.2) + Math.sin(c * .19 - t * 1.4) + Math.sin(c * .9 + t * .7) * .5 + 2.5) / 5 * rows;
        for (let rr = 0; rr < rows; rr++) {
          const d = Math.hypot(c - cx, rr - cy); let v = 0;
          if (mode === 0) v = rows - rr <= hg ? .4 + .6 * ((rows - rr) / Math.max(hg, 1)) : 0;
          else if (mode === 1) v = Math.max(0, Math.sin(d * .7 - t * 4)) * Math.exp(-d / 16) * (on ? .35 + bass * 1.2 : .65 + .35 * Math.sin(t * 1.6));
          else if (mode === 2) { const ring = (t * 7) % (cols * .55); v = Math.max(0, 1 - Math.abs(d - ring) / 2.2) * (1 - ring / (cols * .55)); }
          else if (mode === 5) v = tor[rr * cols + c];
          else v = clk.has(rr * cols + c) ? 1 : 0;
          ctx.globalAlpha = .12 + .88 * Math.min(1, v);
          ctx.beginPath(); ctx.arc(ox + c * P, oy + rr * P, 1.6 + 1.8 * Math.min(1, v), 0, 6.283); ctx.fill();
        }
      }
    };
  } },
  market: { name: "Marché", w: 5, h: 3, mount(box, wd) {
    box.classList.add("mkt");
    wd.sym = MK_OK.test(wd.sym) ? wd.sym : "BTCUSDT"; wd.int = wd.int || "1h"; wd.view = wd.view | 0;
    const bar = el("div", "mkt-bar"), inp = el("input", "mkt-in"), sel = el("select", "mkt-sel"), wrap = el("div", "mkt-cv"), cv = el("canvas"), tag = el("span", "tag");
    inp.type = "text"; inp.value = wd.sym; inp.spellcheck = false; inp.setAttribute("aria-label", "Paire Binance (ex : BTCUSDT)");
    ["1m", "5m", "15m", "1h", "4h", "1d"].forEach((x) => sel.append(el("option", "", x)));
    sel.value = wd.int; sel.setAttribute("aria-label", "Intervalle");
    const mark = () => vb.forEach((b, i) => b.classList.toggle("on", i === wd.view));
    const vb = ["Courbe", "Bougies", "Liste", "Zen"].map((n, i) => { const b = el("button", "", n); b.onclick = () => { wd.view = i; save(); mark(); }; return b; });
    inp.onchange = () => { const s = inp.value.trim().toUpperCase(); if (MK_OK.test(s)) { wd.sym = s; save(); } inp.value = wd.sym; };
    sel.onchange = () => { wd.int = sel.value; save(); };
    bar.append(inp, sel, ...vb); wrap.append(cv); box.append(bar, wrap, tag); mark();
    const rowsOf = () => (MK_FAV.includes(wd.sym) ? MK_FAV : [...MK_FAV.slice(0, 4), wd.sym]);
    cv.onclick = (e) => {
      if (wd.view !== 2 || document.body.classList.contains("editing")) return;
      const r = cv.getBoundingClientRect(), n = rowsOf(), s = n[Math.floor((e.clientY - r.top) / (r.height / n.length))];
      if (s) { wd.sym = s; inp.value = s; save(); }
    };
    const dpr = devicePixelRatio || 1, ctx = cv.getContext("2d"); let key = "";
    // Ne redessine que si quelque chose a changé (données, vue, taille, thème) : coût quasi nul au repos.
    return () => {
      const s = wd.sym, iv = wd.int, v = wd.view, rows = v === 2 ? rowsOf() : [s], N = v === 2 ? 48 : 60;
      rows.forEach((x) => MK.load(x, iv, N));
      const W = cv.clientWidth, H = cv.clientHeight; if (!W || !H) return;
      const k = [v, s, iv, W, H, MK.ver, pal.acc, pal.bg].join("|"); if (k === key) return; key = k;
      if (cv.width !== Math.round(W * dpr) || cv.height !== Math.round(H * dpr)) { cv.width = Math.round(W * dpr); cv.height = Math.round(H * dpr); }
      ctx.setTransform(dpr, 0, 0, dpr, 0, 0); ctx.clearRect(0, 0, W, H); ctx.globalAlpha = 1;
      const ink = css("--ink"), mute = css("--mute"), ff = getComputedStyle(box).fontFamily, UP = "#34d399", DN = "#f87171";
      tag.textContent = MK.err ? "○ hors ligne : nouvel essai…" : "● Binance · direct";
      if (v === 2) {
        const rh = H / rows.length; ctx.font = "600 13px " + ff; ctx.textBaseline = "middle";
        rows.forEach((x, i) => {
          const dd = MK.d[x + iv + N], y = i * rh, m = y + rh / 2;
          if (x === s) { ctx.fillStyle = ink; ctx.globalAlpha = .08; ctx.beginPath(); ctx.roundRect(0, y + 2, W, rh - 4, 10); ctx.fill(); ctx.globalAlpha = 1; }
          ctx.textAlign = "left"; ctx.fillStyle = ink; ctx.fillText(x.replace("USDT", ""), 10, m);
          if (!dd) return;
          const l = dd[dd.length - 1].c, c = mkPct(dd[0].o, l), col = c >= 0 ? UP : DN;
          mkSpark(ctx, dd, 70, y + 10, Math.max(40, W - 230), rh - 20, col);
          ctx.textAlign = "right"; ctx.fillStyle = ink; ctx.fillText(mkFp(l), W - 76, m); ctx.fillStyle = col; ctx.fillText((c >= 0 ? "+" : "") + c.toFixed(1) + "%", W - 10, m);
        });
        return;
      }
      const d = MK.d[s + iv + N];
      if (!d) { ctx.fillStyle = mute; ctx.font = "13px " + ff; ctx.textBaseline = "top"; ctx.textAlign = "left"; ctx.fillText(MK.err ? "Pas de connexion" : "Chargement…", 4, 4); return; }
      const n = d.length, lc = d[n - 1], ch = mkPct(d[0].o, lc.c), col = ch >= 0 ? UP : DN, name = s.replace("USDT", " / USDT") + " · " + iv;
      if (v === 3) {
        ctx.textAlign = "center"; ctx.textBaseline = "middle"; ctx.fillStyle = mute; ctx.font = "13px " + ff; ctx.fillText(name, W / 2, H * .14);
        ctx.fillStyle = ink; ctx.font = "700 " + Math.round(Math.min(W / 6, H / 4, 72)) + "px " + ff; ctx.fillText(mkFp(lc.c), W / 2, H * .38);
        ctx.fillStyle = col; ctx.font = "600 18px " + ff; ctx.fillText((ch >= 0 ? "▲ +" : "▼ ") + ch.toFixed(2) + "%", W / 2, H * .55);
        mkSpark(ctx, d, W * .1, H * .66, W * .8, H * .28, col);
        return;
      }
      ctx.textBaseline = "top"; ctx.textAlign = "left"; ctx.fillStyle = mute; ctx.font = "13px " + ff; ctx.fillText(name, 4, 4);
      ctx.textAlign = "right"; ctx.fillStyle = col; ctx.font = "700 17px " + ff; ctx.fillText(mkFp(lc.c) + "  " + (ch >= 0 ? "+" : "") + ch.toFixed(2) + "%", W - 4, 2);
      const cy = 34, ph = v ? (H - cy) * .8 : H - cy - 2, lo = Math.min(...d.map((q) => (v ? q.l : q.c))), hi = Math.max(...d.map((q) => (v ? q.h : q.c)));
      const Y = (p) => cy + ph - ((p - lo) / (hi - lo || 1)) * ph, X = (i) => ((i + .5) * W) / n;
      ctx.lineWidth = 1; ctx.font = "10px " + ff; ctx.textAlign = "left";
      for (let g = 0; g < 3; g++) {
        const y = cy + (g * ph) / 2; ctx.globalAlpha = .18; ctx.strokeStyle = ink; ctx.beginPath(); ctx.moveTo(0, y); ctx.lineTo(W, y); ctx.stroke();
        ctx.globalAlpha = .55; ctx.fillStyle = mute; ctx.textBaseline = g === 2 ? "bottom" : "top"; ctx.fillText(mkFp(hi - (g * (hi - lo)) / 2), 2, y + (g === 2 ? -2 : 2));
      }
      ctx.globalAlpha = 1;
      if (v === 0) {
        const gr = ctx.createLinearGradient(0, cy, 0, cy + ph); gr.addColorStop(0, col + "55"); gr.addColorStop(1, col + "00");
        ctx.beginPath(); d.forEach((q, i) => (i ? ctx.lineTo(X(i), Y(q.c)) : ctx.moveTo(X(i), Y(q.c))));
        ctx.strokeStyle = col; ctx.lineWidth = 2; ctx.lineJoin = "round"; ctx.stroke();
        ctx.lineTo(X(n - 1), cy + ph); ctx.lineTo(X(0), cy + ph); ctx.fillStyle = gr; ctx.fill();
      } else {
        const bw = Math.max(2, (W / n) * .66), vm = Math.max(...d.map((q) => q.v)) || 1;
        d.forEach((q, i) => {
          const c = q.c >= q.o ? UP : DN, x = X(i); ctx.strokeStyle = ctx.fillStyle = c; ctx.lineWidth = 1;
          ctx.beginPath(); ctx.moveTo(x, Y(q.h)); ctx.lineTo(x, Y(q.l)); ctx.stroke();
          ctx.fillRect(x - bw / 2, Math.min(Y(q.o), Y(q.c)), bw, Math.max(1, Math.abs(Y(q.o) - Y(q.c))));
          const vh = (q.v / vm) * (H - cy) * .16; ctx.globalAlpha = .35; ctx.fillRect(x - bw / 2, H - vh, bw, vh); ctx.globalAlpha = 1;
        });
      }
    };
  } },
  clock: { name: "Horloge", w: 2, h: 2, mount(box) {
    const f = el("div", "face"); box.append(f);
    for (let i = 0; i < 12; i++) { const t = el("div", "tick"); t.style.transform = `rotate(${i * 30}deg)`; f.append(t); }
    const hh = el("div", "hand h"), mm = el("div", "hand m"), ss = el("div", "hand s");
    f.append(hh, mm, ss, el("div", "pin"));
    return () => {
      const d = new Date(), s = d.getSeconds() + d.getMilliseconds() / 1000, m = d.getMinutes() + s / 60, h = (d.getHours() % 12) + m / 60;
      ss.style.transform = `rotate(${s * 6}deg)`; mm.style.transform = `rotate(${m * 6}deg)`; hh.style.transform = `rotate(${h * 30}deg)`;
    };
  } },
  calendar: { name: "Calendrier", w: 2, h: 2, mount(box) {
    const g = el("div", "cal"); box.append(g); let day = -1;
    return () => {
      const d = new Date(); if (d.getDate() === day) return; day = d.getDate();
      const y = d.getFullYear(), m = d.getMonth(), first = (new Date(y, m, 1).getDay() + 6) % 7, n = new Date(y, m + 1, 0).getDate();
      g.replaceChildren(el("b", "", d.toLocaleDateString("fr-FR", { month: "long", year: "numeric" })));
      for (const l of "LMMJVSD") g.append(el("i", "", l));
      for (let i = 0; i < first; i++) g.append(el("span"));
      for (let i = 1; i <= n; i++) g.append(el("span", i === day ? "today" : "", i));
    };
  } },
  terminal: { name: "Terminal", w: 4, h: 2, mount(box) {
    const pre = el("pre", "term"); box.append(pre); const t0 = Date.now(); let sec = -1;
    return () => {
      const d = new Date(); if (d.getSeconds() === sec) return; sec = d.getSeconds();
      const up = Math.floor((Date.now() - t0) / 1000), k = (s) => `<span class="k">${s.padEnd(9)}</span>`;
      pre.innerHTML = `<span class="p">familiar@pc ~ $</span> status\n` +
        `${k("heure")}${pad(d.getHours())}:${pad(d.getMinutes())}:${pad(sec)}\n` +
        `${k("batterie")}${batt ? Math.round(batt.level * 100) + " %" : "n/a"}\n` +
        `${k("cœurs")}${navigator.hardwareConcurrency || "?"}\n` +
        `${k("session")}${pad(Math.floor(up / 3600))}:${pad(Math.floor(up / 60) % 60)}:${pad(up % 60)}\n` +
        `${k("thème")}${document.body.dataset.theme}\n<span class="p">▌</span>`;
    };
  } },
  notes: { name: "Notes", w: 2, h: 2, mount(box) {
    const ta = el("textarea", "note"); ta.placeholder = "Écrivez ici…"; ta.value = store.get("notes", "");
    ta.oninput = () => store.set("notes", ta.value); box.append(ta);
  } },
};
Object.assign(WIDGETS, window.FPX || {}); // modules.js : Signal/01, F. Reserve, familiar-tty

/* ---------- Grille : placement, glisser-déposer avec aimantation ---------- */
const CELL = 96, GAP = 12, STEP = CELL + GAP;
let cols = 8, rows = 4, editing = false;
let widgets = store.get("layoutV", 1) === 2 ? store.get("widgets", []) : [
  { id: "s1", type: "signal", x: 0, y: 0, w: 4, h: 2 }, { id: "m1", type: "music", x: 4, y: 0, w: 4, h: 2 },
  { id: "c1", type: "clock", x: 0, y: 2, w: 2, h: 2 }, { id: "k1", type: "calendar", x: 2, y: 2, w: 2, h: 2 },
  { id: "v1", type: "viz", x: 4, y: 2, w: 4, h: 2 },
];
widgets = widgets.filter((w) => w && WIDGETS[w.type]); // un widget supprimé dans une version précédente disparaît des bureaux déjà enregistrés
const save = () => { store.set("widgets", widgets); store.set("layoutV", 2); };
const hit = (a, b) => a.x < b.x + b.w && b.x < a.x + a.w && a.y < b.y + b.h && b.y < a.y + a.h;
const fits = (r, id) => r.x >= 0 && r.y >= 0 && r.x + r.w <= cols && r.y + r.h <= rows && !widgets.some((o) => o.id !== id && hit(r, o));
function spot(w, h) { for (let y = 0; y + h <= rows; y++) for (let x = 0; x + w <= cols; x++) if (fits({ x, y, w, h })) return { x, y }; return null; }
function dims() {
  cols = Math.max(4, Math.floor((innerWidth - 48 + GAP) / STEP)); rows = Math.max(3, Math.floor((innerHeight - 34 - 110 - 40 + GAP) / STEP));
  $("grid").style.width = cols * STEP - GAP + "px"; $("grid").style.height = rows * STEP - GAP + "px";
}
function place(box, wd) {
  Object.assign(box.style, { left: wd.x * STEP + "px", top: wd.y * STEP + "px", width: wd.w * STEP - GAP + "px", height: wd.h * STEP - GAP + "px" });
}
const live = new Map();
function addBox(wd) {
  const box = el("section", "w"), del = el("button", "del", "×");
  del.setAttribute("aria-label", "Supprimer le widget");
  del.onclick = () => { widgets = widgets.filter((o) => o.id !== wd.id); tickers.delete(live.get(wd.id)); live.delete(wd.id); box.remove(); save(); };
  const rs = el("div", "rs"); rs.setAttribute("aria-hidden", "true");
  place(box, wd); box.append(del, rs); $("grid").append(box);
  rs.addEventListener("pointerdown", (e) => {
    e.stopPropagation(); rs.setPointerCapture(e.pointerId);
    const sx = e.clientX, sy = e.clientY; let nw = wd.w, nh = wd.h;
    const mv = (m) => {
      const w = Math.max(1, Math.round((wd.w * STEP + m.clientX - sx) / STEP)), h = Math.max(1, Math.round((wd.h * STEP + m.clientY - sy) / STEP));
      if (fits({ ...wd, w, h }, wd.id)) { nw = w; nh = h; box.style.width = w * STEP - GAP + "px"; box.style.height = h * STEP - GAP + "px"; }
    };
    const up = () => {
      rs.removeEventListener("pointermove", mv); rs.removeEventListener("pointerup", up);
      if (nw !== wd.w || nh !== wd.h) { wd.w = nw; wd.h = nh; save(); tickers.delete(live.get(wd.id)); live.delete(wd.id); box.remove(); addBox(wd); }
    };
    rs.addEventListener("pointermove", mv); rs.addEventListener("pointerup", up);
  });
  let tick; try { tick = WIDGETS[wd.type].mount(box, wd); } catch (e) { window.fpLog && window.fpLog("mount " + wd.type, e); box.append(el("div", "calw", "⚠️ Ce widget a rencontré une erreur. Palette Ctrl+K → Diagnostic.")); }
  if (tick) { live.set(wd.id, tick); tickers.add(tick); }
  box.addEventListener("pointerdown", (e) => {
    if (!editing || e.target.closest(".del, .rs")) return;
    box.setPointerCapture(e.pointerId); box.classList.add("drag");
    const sx = e.clientX, sy = e.clientY;
    const mv = (m) => { box.style.translate = `${m.clientX - sx}px ${m.clientY - sy}px`; };
    const up = (u) => {
      box.removeEventListener("pointermove", mv); box.removeEventListener("pointerup", up);
      box.classList.remove("drag"); box.style.translate = "";
      const r = { ...wd, x: Math.round((wd.x * STEP + u.clientX - sx) / STEP), y: Math.round((wd.y * STEP + u.clientY - sy) / STEP) };
      if (fits(r, wd.id)) { wd.x = r.x; wd.y = r.y; save(); }
      place(box, wd);
    };
    box.addEventListener("pointermove", mv); box.addEventListener("pointerup", up);
  });
}
function renderPalette() {
  const p = $("palette"); p.replaceChildren();
  for (const [k, d] of Object.entries(WIDGETS)) {
    const b = el("button", "", "+ " + d.name);
    b.onclick = () => {
      const s = spot(d.w, d.h);
      if (!s) { toast("Pas de place sur le bureau : supprimez ou réduisez un widget.", 2500, "warn"); return; }
      const wd = { id: k + Date.now(), type: k, ...s, w: d.w, h: d.h }; widgets.push(wd); save(); addBox(wd);
    };
    p.append(b);
  }
  const x = (label, fn) => { const b = el("button", "", label); b.onclick = fn; p.append(b); };
  x("Surprise me", surprise); x("Copier le code", shareTheme); x("Coller un code", importTheme);
}
$("editBtn").onclick = () => {
  editing = !editing; document.body.classList.toggle("editing", editing);
  $("palette").hidden = !editing; $("editBtn").textContent = editing ? "Terminé" : "Modifier";
};

/* ---------- Île dynamique : minuteur ---------- */
const tm = { len: 1500, rem: 1500, run: false, end: 0 };
const fmt = (s) => pad(Math.floor(s / 60)) + ":" + pad(s % 60);
function beep() {
  try { const a = new AudioContext(), o = a.createOscillator(); o.frequency.value = 880; o.connect(a.destination); o.start(); o.stop(a.currentTime + .4); } catch {}
}
function paintIsland() {
  const d = new Date(), tt = media.title.length > 20 ? media.title.slice(0, 19) + "…" : media.title;
  $("islTime").textContent = tm.run || tm.rem < tm.len ? fmt(tm.rem) : media.active && media.playing ? "♪ " + tt : pad(d.getHours()) + ":" + pad(d.getMinutes());
  $("islTrack").textContent = media.active ? (media.artist ? media.title + " — " + media.artist : media.title) : "";
  $("islMusic").hidden = !media.active;
  $("islTimer").textContent = fmt(tm.rem); $("islGo").textContent = tm.run ? "Pause" : "Démarrer";
}
setInterval(() => {
  if (tm.run) { tm.rem = Math.max(0, Math.round((tm.end - Date.now()) / 1000)); if (!tm.rem) { tm.run = false; beep(); window.faceMood && window.faceMood("alert", 4000); $("island").classList.add("done"); setTimeout(() => $("island").classList.remove("done"), 2600); } }
  paintIsland();
}, 500);
document.querySelectorAll(".isl-btns [data-m]").forEach((b) => (b.onclick = () => { tm.len = tm.rem = +b.dataset.m * 60; tm.run = false; paintIsland(); }));
$("islGo").onclick = () => {
  if (tm.run) tm.run = false; else { if (!tm.rem) tm.rem = tm.len; tm.run = true; tm.end = Date.now() + tm.rem * 1000; }
  paintIsland();
};

/* ---------- Dock + menu Démarrer ---------- */
let apps = [], pins = store.get("pins", []);
const color = (s) => `hsl(${[...s].reduce((h, c) => (h * 31 + c.charCodeAt(0)) % 360, 7)} 55% 45%)`;
async function launch(a) { store.set("recent", [a.path, ...store.get("recent", []).filter((p) => p !== a.path)].slice(0, 8)); try { await invoke("launch_app", { path: a.path }); } catch (e) { alert(e); } closeStart(); }
function togglePin(a) { pins = pins.includes(a.path) ? pins.filter((p) => p !== a.path) : [...pins, a.path]; store.set("pins", pins); renderDock(); }
let running = [];
const norm = (s) => s.toLowerCase().replace(/\.exe$/, "").replace(/[^a-z0-9]/g, "");
const winsOf = (a) => { const n = norm(a.name); if (n.length < 3) return []; return running.filter((w) => { const e = norm(w.exe); return e.length >= 3 && (n.includes(e) || (e.includes(n) && n.length >= 4)); }); };
function renderDock() {
  const dock = $("dock"); dock.replaceChildren();
  const pinned = pins.map((p) => apps.find((a) => a.path === p)).filter(Boolean), seen = new Set(), live = [];
  for (const a of apps) { if (pins.includes(a.path) || live.length >= 6) continue; const w = winsOf(a); if (w.length && !seen.has(w[0].exe)) { seen.add(w[0].exe); live.push(a); } }
  const list = [...pinned, ...live];
  if (!list.length) { dock.append(el("span", "empty", "Clic droit sur une app pour l’épingler")); return; }
  for (const a of list) {
    const w = winsOf(a), b = el("button", w.length ? "run" : ""); b.setAttribute("aria-label", a.name); paintIcon(b, a);
    b.title = a.name + (w.length ? "\n" + w.slice(0, 6).map((x) => "• " + x.title.slice(0, 60)).join("\n") : "");
    b.onclick = () => launch(a); b.oncontextmenu = (e) => { e.preventDefault(); togglePin(a); }; dock.append(b);
  }
}
async function pollRunning() {
  try { const r = await invoke("running_windows"), k = JSON.stringify(r); if (k !== pollRunning.k) { pollRunning.k = k; running = r; renderDock(); } } catch {}
}
function renderResults() {
  const q = $("search").value.trim().toLowerCase(), ul = $("results"); ul.replaceChildren();
  const item = (a) => {
    const ico = el("span", "ico"); paintIcon(ico, a);
    const b = el("button"); b.append(ico, a.name + (pins.includes(a.path) ? "  ·  épinglée" : ""));
    b.onclick = () => launch(a); b.oncontextmenu = (e) => { e.preventDefault(); togglePin(a); renderResults(); };
    const li = el("li"); li.append(b); return li;
  };
  const sec = (t) => ul.append(el("li", "sec", t));
  if (q) { for (const a of apps.filter((x) => x.name.toLowerCase().includes(q)).slice(0, 60)) ul.append(item(a)); return; }
  const pinned = pins.map((p) => apps.find((a) => a.path === p)).filter(Boolean);
  if (pinned.length) { sec("Épinglées"); pinned.forEach((a) => ul.append(item(a))); }
  const rec = store.get("recent", []).map((p) => apps.find((a) => a.path === p)).filter((a) => a && !pins.includes(a.path)).slice(0, 5);
  if (rec.length) { sec("Récentes"); rec.forEach((a) => ul.append(item(a))); }
  let cur = "";
  for (const a of [...apps].sort((x, y) => x.name.localeCompare(y.name, "fr"))) {
    const L = a.name[0].toUpperCase(), k = /[A-Z]/.test(L) ? L : "#"; if (k !== cur) { cur = k; sec(k); } ul.append(item(a));
  }
}
const openStart = () => { $("start").hidden = false; $("search").value = ""; renderResults(); $("search").focus(); };
const closeStart = () => { $("start").hidden = true; };
$("menuBtn").onclick = () => ($("start").hidden ? openStart() : closeStart());
$("themeBtn").onclick = () => {
  const list = store.get("custom", null) ? [...THEMES, "perso"] : THEMES;
  setTheme(list[(list.indexOf(document.body.dataset.theme) + 1) % list.length]);
};
$("search").oninput = renderResults;
$("search").onkeydown = (e) => { if (e.key === "Enter") $("results").querySelector("button")?.click(); };
document.addEventListener("keydown", (e) => {
  if (e.key === "Escape") { closeStart(); toggleCC(false); toggleSty(false); togglePrf(false); }
  if (e.ctrlKey && !e.altKey && e.code === "Space") { e.preventDefault(); $("start").hidden ? openStart() : closeStart(); } // Alt + Espace = assistant IA
  if (e.ctrlKey && e.altKey && e.key.toLowerCase() === "q") invoke("quit");
});

/* ---------- Centre de contrôle ---------- */
let sys = { volume: .6, muted: false, wifi: true, bluetooth: false, ssid: "Aperçu navigateur" }; // valeurs d’aperçu hors app
let ccTimer = 0;
const sysCall = (cmd, args) => (tauri ? invoke(cmd, args) : Promise.resolve()).catch(() => {});
function paintCC() {
  const tile = (id, sub, v, onTxt) => {
    $(id).classList.toggle("on", v === true); $(id).setAttribute("aria-pressed", String(v === true));
    $(sub).textContent = v == null ? "Indisponible" : v ? onTxt : "Désactivé";
  };
  tile("tWifi", "wifiSub", sys.wifi, sys.ssid || "Activé"); tile("tBt", "btSub", sys.bluetooth, "Activé");
  const pct = Math.round(sys.volume * 100);
  if (document.activeElement !== $("vol")) $("vol").value = pct;
  $("volOut").textContent = pct; $("muteBtn").textContent = sys.muted || pct === 0 ? "🔇" : "🔊";
  document.querySelectorAll("[data-th]").forEach((b) => b.classList.toggle("on", b.dataset.th === document.body.dataset.theme));
}
async function refreshSys() {
  if (tauri) { try { sys = await invoke("sys_status"); } catch {} }
  paintCC();
}
function toggleCC(force) {
  const open = force ?? $("cc").hidden;
  $("cc").hidden = !open; $("ccBtn").setAttribute("aria-expanded", String(open));
  if (open) { toggleSty(false); togglePrf(false); }
  clearInterval(ccTimer);
  if (open) { refreshSys(); ccTimer = setInterval(refreshSys, 3000); }
}
$("ccBtn").onclick = () => toggleCC();
for (const [id, kind] of [["tWifi", "wifi"], ["tBt", "bluetooth"]]) {
  $(id).onclick = async () => {
    const key = kind === "wifi" ? "wifi" : "bluetooth"; if (sys[key] == null) return;
    sys[key] = !sys[key]; paintCC();
    await sysCall("set_radio", { kind, on: sys[key] }); setTimeout(refreshSys, 1500);
  };
}
$("vol").oninput = () => { sys.volume = $("vol").value / 100; sys.muted = false; paintCC(); sysCall("set_volume", { level: sys.volume }); };
$("muteBtn").onclick = () => { sys.muted = !sys.muted; paintCC(); sysCall("set_mute", { muted: sys.muted }); };
document.querySelectorAll("[data-th]").forEach((b) => (b.onclick = () => { setTheme(b.dataset.th); paintCC(); }));
$("thNext").onclick = () => { $("themeBtn").click(); paintCC(); };
document.addEventListener("pointerdown", (e) => { if (!$("cc").hidden && !$("cc").contains(e.target) && e.target !== $("ccBtn")) toggleCC(false); });

document.querySelectorAll("[data-s]").forEach((b) => (b.onclick = async () => {
  try { await invoke("open_service", { name: b.dataset.s }); } catch (e) { alert(e); }
  closeStart(); toggleCC(false);
}));
document.querySelectorAll(".isl-ctl [data-a]").forEach((b) => (b.onclick = () => mediaCtl(b.dataset.a)));
document.addEventListener("pointerdown", (e) => {
  if (matchMedia("(prefers-reduced-motion: reduce)").matches) return;
  const r = el("div", "ripple"); r.style.left = e.clientX + "px"; r.style.top = e.clientY + "px";
  document.body.append(r); setTimeout(() => r.remove(), 600);
});

/* ---------- IndexedDB : fonds d’écran + cache des icônes ---------- */
const idb = (() => {
  let db;
  const open = () => db ? Promise.resolve(db) : new Promise((res, rej) => {
    const r = indexedDB.open("familiar", 1);
    r.onupgradeneeded = () => { r.result.createObjectStore("wp"); r.result.createObjectStore("icons"); };
    r.onsuccess = () => res((db = r.result)); r.onerror = () => rej(r.error);
  });
  const run = async (s, mode, fn) => {
    const d = await open();
    return new Promise((res, rej) => { const t = d.transaction(s, mode), r = fn(t.objectStore(s)); t.oncomplete = () => res(r && r.result); t.onerror = () => rej(t.error); });
  };
  return {
    put: (s, k, v) => run(s, "readwrite", (o) => o.put(v, k)),
    del: (s, k) => run(s, "readwrite", (o) => o.delete(k)),
    all: async (s) => {
      const d = await open();
      return new Promise((res, rej) => {
        const out = [], c = d.transaction(s).objectStore(s).openCursor();
        c.onsuccess = () => { const cur = c.result; if (cur) { out.push([cur.key, cur.value]); cur.continue(); } else res(out); };
        c.onerror = () => rej(c.error);
      });
    },
  };
})();

/* ---------- Vraies icônes des applications (Dock + menu Démarrer) ---------- */
const icons = new Map(), noicon = new Set(store.get("noicon", []));
const SVGI = { // glyphes de secours (SVG) quand l'icône réelle de l'application n'est pas (encore) disponible
  web: "M12 3a9 9 0 100 18 9 9 0 000-18zm0 0c2.5 2.4 3.8 5.5 3.8 9s-1.3 6.6-3.8 9m0-18C9.500 5.400 8.200 8.500 8.200 12s1.300 6.600 3.800 9M3.500 9h17M3.500 15h17",
  folder: "M3 7a2 2 0 012-2h4l2 2h8a2 2 0 012 2v8a2 2 0 01-2 2H5a2 2 0 01-2-2z",
  term: "M4 5h16a1 1 0 011 1v12a1 1 0 01-1 1H4a1 1 0 01-1-1V6a1 1 0 011-1zm3 4l3 3-3 3m5 0h5",
  gear: "M12 8.500a3.500 3.500 0 100 7 3.500 3.500 0 000-7zM4 12l2-.6.6-1.500-1-1.800 1.600-1.600 1.800 1 1.500-.6L11 3h2l.6 2 1.500.6 1.800-1 1.600 1.600-1 1.800.6 1.500L21 11v2l-2 .6-.6 1.500 1 1.800-1.600 1.600-1.800-1-1.500.6L13 21h-2l-.6-2-1.500-.6-1.800 1-1.600-1.600 1-1.800-.6-1.500L3 13z",
  music: "M9 18V6l11-2v12M9 18a2.500 2.500 0 11-5 0 2.500 2.500 0 015 0zm11-2a2.500 2.500 0 11-5 0 2.500 2.500 0 015 0z",
  mail: "M3 6h18v12H3zM3 7l9 7 9-7",
  doc: "M7 3h7l4 4v14H7zM14 3v4h4M9.500 12h6M9.500 16h6",
  play: "M6 4l14 8-14 8z",
  chat: "M4 5h16v11H9l-5 4z",
  cam: "M3 7h12v10H3zM15 11l6-3v8l-6-3",
  app: "M5 5h6v6H5zM13 5h6v6h-6zM5 13h6v6H5zM13 13h6v6h-6z",
};
const SVGK = [[/chrome|firefox|edge|brave|opera|vivaldi|navigat|browser|safari/i, "web"], [/explor|fichier|files|nautilus|dolphin|thunar|dossier/i, "folder"], [/term|cmd|powershell|shell|console|konsole|tty|bash/i, "term"],
  [/param|settings|r[ée]glage|config|panneau|control/i, "gear"], [/spotify|music|musique|vlc|audio|player|lecteur|itunes|deezer|sound|son/i, "music"], [/mail|outlook|thunderbird|courrier/i, "mail"],
  [/word|writer|notes?|bloc|texte|edit|code|notepad|doc/i, "doc"], [/video|vid[ée]o|movie|film|netflix|youtube|obs/i, "play"], [/discord|slack|teams|telegram|signal|whatsapp|chat/i, "chat"], [/cam[ée]ra|photo|image|gimp|paint/i, "cam"]];
function fallbackIcon(name) { // vraie image SVG nette (pas un simple rond avec une lettre)
  const k = (SVGK.find(([re]) => re.test(name)) || [0, "app"])[1], c = color(name);
  return "data:image/svg+xml," + encodeURIComponent(`<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 48 48"><rect width="48" height="48" rx="11" fill="${c}"/><g transform="translate(12 12) scale(1)" fill="none" stroke="#fff" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round"><path d="${SVGI[k]}"/></g></svg>`);
}
function paintIcon(node, a) {
  const u = icons.get(a.path) || fallbackIcon(a.name), i = document.createElement("img"); i.src = u; i.alt = ""; i.draggable = false;
  i.onerror = () => { if (i.src !== fallbackIcon(a.name)) i.src = fallbackIcon(a.name); };
  node.replaceChildren(i); node.style.background = icons.has(a.path) ? "color-mix(in srgb, var(--ink) 10%, transparent)" : "transparent";
}
async function loadIcons() {
  if (!tauri) return;
  try { for (const [k, v] of await idb.all("icons")) icons.set(k, v); } catch {}
  renderDock();
  const missing = apps.filter((a) => !icons.has(a.path) && !noicon.has(a.path)).sort((x, y) => pins.includes(y.path) - pins.includes(x.path));
  for (let i = 0; i < missing.length; i += 40) {
    const chunk = missing.slice(i, i + 40);
    try {
      const res = await invoke("app_icons", { paths: chunk.map((a) => a.path) });
      res.forEach((b64, j) => {
        if (b64) { const u = b64.startsWith("data:") ? b64 : "data:image/png;base64," + b64; icons.set(chunk[j].path, u); idb.put("icons", chunk[j].path, u).catch(() => {}); }
        else noicon.add(chunk[j].path);
      });
      store.set("noicon", [...noicon]);
      renderDock(); if (!$("start").hidden) renderResults();
    } catch {}
  }
}

/* ---------- Style : couleurs du thème + fonds d’écran ---------- */
const mix = (a, b, t) => "#" + [1, 3, 5].map((i) => Math.round(parseInt(a.slice(i, i + 2), 16) * t + parseInt(b.slice(i, i + 2), 16) * (1 - t)).toString(16).padStart(2, "0")).join("");
const hexOf = (v) => (/^#[0-9a-f]{6}$/i.test(v) ? v : "#000000");
const curVals = () => TOKENS.map((k) => hexOf(css(k)));
const COLS = [["Fond", 0], ["Surface", 1], ["Texte", 2], ["Accent", 4], ["Lueur 1", 5], ["Lueur 2", 6], ["Lueur 3", 7]];
COLS.forEach(([label, i]) => {
  const l = el("label", "col"), inp = el("input"); inp.type = "color"; inp.dataset.i = i; inp.setAttribute("aria-label", label);
  inp.oninput = () => { const v = curVals(); v[i] = inp.value; v[3] = mix(v[2], v[0], .55); applyCustom(v); };
  l.append(inp, el("span", "", label)); $("colors").append(l);
});
function paintStyle() {
  const v = curVals();
  document.querySelectorAll("#colors input").forEach((inp) => { if (document.activeElement !== inp) inp.value = v[+inp.dataset.i]; });
  $("veil").value = store.get("veil", 25);
}
function toggleSty(force) {
  const open = force ?? $("sty").hidden;
  $("sty").hidden = !open; $("styBtn").setAttribute("aria-expanded", String(open));
  if (open) { toggleCC(false); togglePrf(false); paintStyle(); }
}
$("styBtn").onclick = () => toggleSty();
document.addEventListener("pointerdown", (e) => { if (!$("sty").hidden && !$("sty").contains(e.target) && e.target !== $("styBtn")) toggleSty(false); });
$("surpriseBtn").onclick = () => { surprise(); paintStyle(); };
$("copyCode").onclick = shareTheme;
$("pasteCode").onclick = () => { importTheme(); paintStyle(); };

let wps = [];
// Fonds intégrés (dossier src/wallpapers/) : toujours présents, non supprimables.
const BUILTIN = [{ id: "b1", url: "wallpapers/vagues-noires.jpg", builtin: true }, { id: "b2", url: "wallpapers/topographie.jpg", builtin: true }];
const allWps = () => [...BUILTIN, ...wps];
const curWp = () => allWps().find((x) => x.id === store.get("wallpaper", ""));
function applyWallpaper() {
  const w = curWp();
  $("wp").style.backgroundImage = w ? `url("${w.url}")` : "";
  $("wp").style.setProperty("--veil", store.get("veil", 25) / 100);
  document.body.classList.toggle("haswp", !!w);
}
function renderWps() {
  const box = $("wps"), cur = store.get("wallpaper", ""); box.replaceChildren();
  for (const w of allWps()) {
    const b = el("button", "wth" + (w.id === cur ? " on" : "")); b.style.backgroundImage = `url("${w.url}")`; b.setAttribute("aria-label", "Fond d’écran");
    b.onclick = () => { store.set("wallpaper", w.id); applyWallpaper(); renderWps(); };
    box.append(b);
  }
  $("wpDel").disabled = !wps.some((x) => x.id === cur);
}
async function loadWallpapers() {
  try { wps = (await idb.all("wp")).map(([id, blob]) => ({ id, blob, url: URL.createObjectURL(blob) })); } catch {}
  if (!store.get("wpInit", false)) { store.set("wpInit", true); if (!store.get("wallpaper", "")) store.set("wallpaper", BUILTIN[0].id); } // 1er lancement : fond intégré par défaut
  applyWallpaper(); renderWps();
}
async function addWallpaper(file) {
  if (!file || !/^image\/(png|jpeg|webp|svg\+xml)$/.test(file.type)) { alert("Format non pris en charge (PNG, JPEG, WebP ou SVG)."); return; }
  if (wps.length >= 8) { alert("8 fonds importés maximum : supprimez-en un d’abord."); return; }
  let blob;
  if (file.type === "image/svg+xml") blob = file; // vectoriel : gardé tel quel
  else {
    const bmp = await createImageBitmap(file), k = Math.min(1, 2560 / bmp.width), cv = document.createElement("canvas");
    cv.width = Math.round(bmp.width * k); cv.height = Math.round(bmp.height * k);
    cv.getContext("2d").drawImage(bmp, 0, 0, cv.width, cv.height);
    blob = await new Promise((r) => cv.toBlob(r, "image/jpeg", .88));
  }
  const id = "w" + Date.now();
  await idb.put("wp", id, blob);
  wps.push({ id, blob, url: URL.createObjectURL(blob) }); store.set("wallpaper", id); applyWallpaper(); renderWps();
}
// Glisser-déposer : une image lâchée sur le bureau devient le fond.
let dragDepth = 0;
const hasFiles = (e) => e.dataTransfer && [...e.dataTransfer.types].includes("Files");
addEventListener("dragenter", (e) => { if (hasFiles(e)) { dragDepth++; document.body.classList.add("dropping"); } });
addEventListener("dragleave", (e) => { if (hasFiles(e) && --dragDepth <= 0) { dragDepth = 0; document.body.classList.remove("dropping"); } });
addEventListener("dragover", (e) => { if (hasFiles(e)) e.preventDefault(); });
addEventListener("drop", async (e) => {
  if (!hasFiles(e)) return; e.preventDefault(); dragDepth = 0; document.body.classList.remove("dropping");
  const f = [...e.dataTransfer.files].find((x) => x.type.startsWith("image/")); if (!f) return;
  try { await addWallpaper(f); } catch { alert("Image illisible."); }
});
$("wpAdd").onclick = () => $("wpFile").click();
$("wpFile").onchange = async (e) => { try { await addWallpaper(e.target.files[0]); } catch { alert("Image illisible."); } e.target.value = ""; };
$("wpDel").onclick = async () => {
  const w = wps.find((x) => x.id === store.get("wallpaper", "")); if (!w) return;
  try { await idb.del("wp", w.id); } catch {}
  URL.revokeObjectURL(w.url); wps = wps.filter((x) => x !== w); store.set("wallpaper", ""); applyWallpaper(); renderWps();
};
$("wpNone").onclick = () => { store.set("wallpaper", ""); applyWallpaper(); renderWps(); };
$("veil").oninput = () => { store.set("veil", +$("veil").value); applyWallpaper(); };

// Thème tiré du fond d’écran : teintes dominantes de l’image.
async function themeFromWallpaper() {
  const w = curWp(); if (!w) return;
  const img = await new Promise((res, rej) => { const i = new Image(); i.onload = () => res(i); i.onerror = rej; i.src = w.url; }), cv = document.createElement("canvas"); cv.width = cv.height = 24;
  const x = cv.getContext("2d", { willReadFrequently: true }); x.drawImage(img, 0, 0, 24, 24);
  const d = x.getImageData(0, 0, 24, 24).data, bins = new Float32Array(12);
  for (let i = 0; i < d.length; i += 4) {
    const r = d[i] / 255, g = d[i + 1] / 255, b = d[i + 2] / 255, mx = Math.max(r, g, b), mn = Math.min(r, g, b), s = mx ? (mx - mn) / mx : 0;
    if (s < .25 || mx < .2) continue;
    let hu = mx === r ? ((g - b) / (mx - mn)) % 6 : mx === g ? (b - r) / (mx - mn) + 2 : (r - g) / (mx - mn) + 4;
    bins[Math.floor((((hu * 60) % 360) + 360) % 360 / 30)] += s * mx;
  }
  const order = [...bins.keys()].sort((p, q) => bins[q] - bins[p]);
  const h1 = bins[order[0]] > 0 ? order[0] * 30 + 15 : 220, h2 = bins[order[1]] > 0 ? order[1] * 30 + 15 : h1 + 40;
  applyCustom([hsl(h1, 40, 7), hsl(h1, 35, 13), hsl(h1, 25, 94), hsl(h1, 12, 62), hsl(h2, 80, 62), hsl(h1, 60, 25), hsl(h2, 55, 22), hsl(h1 + 70, 50, 20)]);
}
$("wpTheme").onclick = () => themeFromWallpaper().then(paintStyle).catch(() => {});

/* ---------- Profils + mode Bureau ---------- */
const saveProfiles = () => rawSet("profiles", profiles);
const curName = () => profiles.find((p) => p.id === curId).name;
function goProfile(id) { rawSet("profile", id); location.reload(); }
const askName = (def) => (prompt("Nom du profil", def) || "").trim().slice(0, 24);
function newProfile(copy) {
  const name = askName(copy ? curName() + " (copie)" : "Nouveau profil"); if (!name) return;
  const id = "p" + Date.now();
  if (copy) PKEYS.forEach((k) => { try { const v = localStorage.getItem(pk(k)); if (v !== null) localStorage.setItem(pk(k, id), v); } catch {} });
  profiles.push({ id, name }); saveProfiles(); goProfile(id);
}
function renameProfile() {
  const name = askName(curName()); if (!name) return;
  profiles.find((p) => p.id === curId).name = name; saveProfiles(); paintPrf();
}
function deleteProfile() {
  if (curId === "p1" || !confirm("Supprimer le profil « " + curName() + " » ? Ses réglages seront perdus.")) return;
  PKEYS.forEach((k) => { try { localStorage.removeItem(pk(k)); } catch {} });
  profiles = profiles.filter((p) => p.id !== curId); saveProfiles(); goProfile("p1");
}
let desk = rawGet("desk", true); // true = Bureau (derrière les fenêtres), false = plein écran devant
let screen = rawGet("screen", null); // {x, y} = coin de l'écran choisi (valable pour ce PC, commun à tous les profils)
const applyDesk = () => sysCall("set_desktop_mode", { on: desk, x: screen ? screen.x : null, y: screen ? screen.y : null });
async function paintScreens() {
  const box = $("scrList"); box.replaceChildren();
  let list = [];
  if (tauri) { try { list = (await invoke("list_monitors")) || []; } catch {} }
  if (!list.length) { box.append(el("span", "hint", tauri ? "Aucun écran détecté." : "Disponible dans l’application.")); return; }
  list.forEach((m, i) => {
    const mine = screen ? screen.x === m.x && screen.y === m.y : m.primary;
    const b = el("button", mine ? "on" : "", "Écran " + (i + 1) + (m.primary ? " (principal)" : "") + " · " + m.w + "×" + m.h);
    b.onclick = () => { screen = { x: m.x, y: m.y }; rawSet("screen", screen); applyDesk(); setTimeout(paintScreens, 600); };
    box.append(b);
  });
}
function paintPrf() {
  $("prfBtn").textContent = curName();
  const box = $("prfList"); box.replaceChildren();
  for (const p of profiles) {
    const b = el("button", p.id === curId ? "on" : "", p.name);
    b.onclick = () => { if (p.id !== curId) goProfile(p.id); };
    box.append(b);
  }
  $("prfDel").disabled = curId === "p1";
  $("deskOn").classList.toggle("on", desk); $("deskOff").classList.toggle("on", !desk);
}
function togglePrf(force) {
  const open = force ?? $("prf").hidden;
  $("prf").hidden = !open; $("prfBtn").setAttribute("aria-expanded", String(open));
  if (open) { toggleCC(false); toggleSty(false); paintPrf(); paintScreens(); }
}
$("prfBtn").onclick = () => togglePrf();
$("prfNew").onclick = () => newProfile(false);
$("prfDup").onclick = () => newProfile(true);
$("prfRen").onclick = renameProfile;
$("prfDel").onclick = deleteProfile;
$("deskOn").onclick = () => { desk = true; rawSet("desk", true); applyDesk(); paintPrf(); };
$("deskOff").onclick = () => { desk = false; rawSet("desk", false); applyDesk(); paintPrf(); };
$("quitBtn").onclick = () => invoke("quit");
document.addEventListener("pointerdown", (e) => { if (!$("prf").hidden && !$("prf").contains(e.target) && e.target !== $("prfBtn")) togglePrf(false); });

document.addEventListener("pointerdown", (e) => { // un panneau ouvert ne doit jamais empêcher d'atteindre un bouton en dessous
  for (const [p, b] of [["sty", "styBtn"], ["cc", "ccBtn"]]) { const P = $(p); if (!P.hidden && !P.contains(e.target) && !$(b).contains(e.target)) $(b).click(); }
}, true);

/* ---------- Assistant IA : détection automatique, streaming, bouton Stop, historique, Alt + Espace ---------- */
// Réglages communs à tous les profils, propres à ce PC (localStorage). Un jeu de réglages (adresse, clé, modèle) par service.
const AI_DEF = {
  ollama: { name: "Ollama", url: "http://localhost:11434", fam: "ollama", key: false, local: true },
  lmstudio: { name: "LM Studio", url: "http://localhost:1234/v1", fam: "openai", key: false, local: true },
  openai: { name: "OpenAI", url: "https://api.openai.com/v1", fam: "openai", key: true },
  anthropic: { name: "Claude", url: "https://api.anthropic.com", fam: "anthropic", key: true },
  gemini: { name: "Gemini", url: "https://generativelanguage.googleapis.com/v1beta", fam: "gemini", key: true },
  openrouter: { name: "OpenRouter", url: "https://openrouter.ai/api/v1", fam: "openai", key: true },
};
const AI_SYS = "Tu es Familiar, un petit assistant intégré au bureau de l’utilisateur. Réponds en français, simplement et brièvement, sauf si on te demande de développer.";
const aiSys = () => AI_SYS + (window.aiExtra ? window.aiExtra() : "");
const AI_QUICK = [["Résumer", "Résume en quelques lignes :\n\n", 1], ["Corriger", "Corrige l’orthographe et la grammaire sans changer le sens :\n\n", 1], ["Traduire", "Traduis en anglais (ou en français si le texte est déjà en anglais) :\n\n", 1], ["Expliquer", "Explique simplement :\n\n", 1], ["Idées", "Donne-moi 5 idées pour : ", 0]];
const aiSaved = rawGet("ai", {});
let ai = { prov: "ollama", speak: !!aiSaved.speak, cfg: {} };
for (const k in AI_DEF) ai.cfg[k] = { url: "", key: "", model: "", ...((aiSaved.cfg || {})[k] || {}) };
if (AI_DEF[aiSaved.prov]) ai.prov = aiSaved.prov;
if (aiSaved.prov === "openai" && /:1234/.test(ai.cfg.openai.url)) { ai.cfg.lmstudio = { ...ai.cfg.openai }; ai.cfg.openai = { url: "", key: "", model: "" }; ai.prov = "lmstudio"; } // ancienne config « LM Studio » (v0.5)
const aiCur = () => ai.cfg[ai.prov], aiDef = () => AI_DEF[ai.prov];
const aiBase = (p = ai.prov) => (ai.cfg[p].url || AI_DEF[p].url).trim().replace(/\/+$/, "");
const aiSave = () => rawSet("ai", { prov: ai.prov, speak: ai.speak, cfg: ai.cfg });
const rustProv = (p) => ({ ollama: "ollama", lmstudio: "openai", openai: "openai", openrouter: "openai", gemini: "gemini", anthropic: "anthropic" })[p];
const aiReady = (p = ai.prov) => !!ai.cfg[p].model.trim() && (!AI_DEF[p].key || !!ai.cfg[p].key.trim());
const aiModelsCache = {}; let aiBusy = false, aiSt = "", aiAbort = () => {}, aiHistLoaded = false;
const aiHist = (() => { const h = rawGet("aiHist", []); return Array.isArray(h) ? h.filter((m) => m && (m.role === "user" || m.role === "assistant") && typeof m.content === "string").slice(-40) : []; })();
const aiPersist = () => { while (aiHist.length > 2 && JSON.stringify(aiHist).length > 60000) aiHist.shift(); rawSet("aiHist", aiHist); };
class AiHttp extends Error {}

function aiState(s, note) { // voyant : fenêtre, bouton IA de la barre, et visage de Signal/01
  aiSt = s; const b = $("aiBtn"); b.classList.remove("ok", "busy", "off"); if (s) b.classList.add(s);
  const st = $("aiState"); st.dataset.s = s; st.textContent = note || ({ ok: "● connecté", busy: "● génération…", off: "● hors ligne" }[s] || "non configuré");
  window.faceAI && window.faceAI(s);
}
function aiPaint(d, text) { // texte + blocs ``` : tout passe par textContent / nœuds texte (aucun HTML injecté)
  text = text.replace(/<think>[\s\S]*?(<\/think>|$)/g, "").trim(); d.replaceChildren(); const parts = text.split("```");
  parts.forEach((p, i) => {
    if (i % 2 && parts.length > i + 1 + 0) { const nl = p.indexOf("\n"); d.append(el("pre", "", (nl >= 0 && /^[\w+#.-]*$/.test(p.slice(0, nl).trim()) ? p.slice(nl + 1) : p).replace(/\n$/, ""))); }
    else if (i % 2) d.append(el("pre", "", p.replace(/^[\w+#.-]*\n/, ""))); // bloc de code encore ouvert (streaming)
    else if (p.trim()) d.append(document.createTextNode(parts.length > 1 ? p.replace(/^\n+|\n+$/g, "") : p));
  });
}
function aiAdd(role, text) {
  const d = el("div", "ai-m " + role); role === "bot" ? aiPaint(d, text || "") : (d.textContent = text); $("aiLog").append(d); $("aiLog").scrollTop = 1e9; return d;
}
function aiCopyBtn(d, text) {
  const b = el("button", "cp", "⧉ copier"); b.type = "button"; b.onclick = async () => { try { await navigator.clipboard.writeText(text); b.textContent = "✓ copié"; } catch { b.textContent = "copie impossible"; } setTimeout(() => (b.textContent = "⧉ copier"), 1500); }; d.append(b);
}
function say(t) {
  try { speechSynthesis.cancel(); const u = new SpeechSynthesisUtterance(t); u.lang = "fr-FR"; const v = speechSynthesis.getVoices().find((x) => x.lang && x.lang.toLowerCase().startsWith("fr")); if (v) u.voice = v; speechSynthesis.speak(u); } catch {}
}

/* — réseau : en-têtes, erreurs lisibles, liste des modèles */
function aiHeaders(prov, key, json) {
  const f = AI_DEF[prov].fam, h = {}; if (json) h["Content-Type"] = "application/json";
  if (f === "openai" && key) h.Authorization = "Bearer " + key;
  if (f === "anthropic") { h["x-api-key"] = key; h["anthropic-version"] = "2023-06-01"; h["anthropic-dangerous-direct-browser-access"] = "true"; }
  if (f === "gemini") h["x-goog-api-key"] = key;
  return h;
}
async function aiHttp(r, prov) {
  let m = ""; try { const j = await r.clone().json(); m = (j && j.error && (j.error.message || (typeof j.error === "string" ? j.error : ""))) || (j && j.message) || ""; } catch {}
  const s = r.status, hint = s === 401 || s === 403 ? "Clé API refusée : vérifiez-la dans les réglages (⚙)." : s === 404 ? (prov === "ollama" ? "Modèle introuvable : lancez « ollama pull NOM »." : "Modèle ou adresse introuvable.") : s === 429 ? "Trop de requêtes ou quota épuisé : réessayez plus tard." : s >= 500 ? "Le service a un problème : réessayez dans un instant." : "";
  return new AiHttp((hint ? hint + " " : "") + "(" + s + (m ? " : " + String(m).slice(0, 160) : "") + ")");
}
const aiNetMsg = (p = ai.prov) => { const d = AI_DEF[p]; return d.local ? "Impossible de joindre " + d.name + " (" + aiBase(p) + "). " + (p === "ollama" ? "Est-il lancé ? (ouvrez l’application Ollama ou tapez « ollama serve »)" : "Est-il lancé, avec le serveur local activé ?") + (tauri ? "" : " Dans un navigateur, voir aussi le CORS dans le README.") : "Impossible de joindre le service (internet coupé, pare-feu ou CORS)."; };
const aiBad = /embed|tts|whisper|dall|image|audio|realtime|moderation|transcribe|rerank|guard/i;
function aiFilter(p, names) { const f = AI_DEF[p].fam; return [...new Set(names)].filter((n) => (p === "openai" ? /^(gpt|o\d|chatgpt)/.test(n) && !aiBad.test(n) : f === "gemini" ? /^gemini/i.test(n) && !aiBad.test(n) : !/embed|rerank/i.test(n))).sort(); }
async function aiList(prov = ai.prov, quick = false) {
  const d = AI_DEF[prov], key = ai.cfg[prov].key.trim(), base = aiBase(prov);
  if (d.key && !key) throw new AiHttp("Collez d’abord votre clé API.");
  if (tauri) { // via Rust : aucun blocage CORS ni CSP
    try { return aiFilter(prov, await Promise.race([invoke("ai_models", { provider: rustProv(prov), baseUrl: base, apiKey: key }), new Promise((_, no) => setTimeout(() => no("Délai dépassé."), quick ? 2500 : 12000))])); } catch (e) { throw new AiHttp(String(e)); }
  }
  const ctl = new AbortController(), t = setTimeout(() => ctl.abort(), quick ? 1500 : 8000);
  try {
    const url = d.fam === "ollama" ? base + "/api/tags" : d.fam === "gemini" ? base + "/models?pageSize=200" : d.fam === "anthropic" ? base + "/v1/models" : base + "/models";
    const r = await fetch(url, { headers: aiHeaders(prov, key), signal: ctl.signal }); if (!r.ok) throw await aiHttp(r, prov); const j = await r.json();
    const names = d.fam === "ollama" ? (j.models || []).map((m) => m.name) : d.fam === "gemini" ? (j.models || []).filter((m) => (m.supportedGenerationMethods || []).includes("generateContent")).map((m) => String(m.name).replace(/^models\//, "")) : (j.data || []).map((m) => m.id);
    return aiFilter(prov, names);
  } catch (e) { throw e instanceof AiHttp ? e : new AiHttp(aiNetMsg(prov)); } finally { clearTimeout(t); }
}

/* — conversation en flux (fetch + AbortController) */
function aiTok(fam, line) {
  if (!line) return ""; if (line.startsWith("data:")) line = line.slice(5).trim(); else if (fam !== "ollama" && (line.startsWith("event:") || line.startsWith(":"))) return "";
  if (!line || line === "[DONE]") return ""; let j; try { j = JSON.parse(line); } catch { return ""; }
  if (fam === "ollama") { if (j.error) throw new AiHttp(String(j.error)); return (j.message && j.message.content) || ""; }
  if (fam === "openai") { if (j.error) throw new AiHttp(String(j.error.message || "erreur du service")); return (j.choices && j.choices[0] && j.choices[0].delta && j.choices[0].delta.content) || ""; }
  if (fam === "anthropic") { if (j.type === "error") throw new AiHttp(String((j.error && j.error.message) || "erreur du service")); return j.type === "content_block_delta" && j.delta ? j.delta.text || "" : ""; }
  return ((j.candidates && j.candidates[0] && j.candidates[0].content && j.candidates[0].content.parts) || []).map((p) => p.text || "").join("");
}
async function aiStream(msgs, onTok) {
  const prov = ai.prov, d = aiDef(), c = aiCur(), base = aiBase(), key = c.key.trim(), model = c.model.trim(), ctl = new AbortController(); let timedOut = false, tm = 0, out = "";
  const arm = (ms) => { clearTimeout(tm); tm = setTimeout(() => { timedOut = true; ctl.abort(); }, ms); };
  aiAbort = () => ctl.abort(); arm(d.local ? 90000 : 30000); // 1er octet : un modèle local peut mettre du temps à se charger
  const chat = msgs.map((m) => ({ role: m.role, content: m.content })); let url, body;
  if (d.fam === "ollama") { url = base + "/api/chat"; body = { model, stream: true, messages: [{ role: "system", content: aiSys() }, ...chat] }; }
  else if (d.fam === "openai") { url = base + "/chat/completions"; body = { model, stream: true, messages: [{ role: "system", content: aiSys() }, ...chat] }; }
  else if (d.fam === "anthropic") { url = base + "/v1/messages"; body = { model, stream: true, max_tokens: 2048, system: aiSys(), messages: chat }; }
  else { url = base + "/models/" + encodeURIComponent(model) + ":streamGenerateContent?alt=sse"; body = { system_instruction: { parts: [{ text: aiSys() }] }, contents: chat.map((m) => ({ role: m.role === "assistant" ? "model" : "user", parts: [{ text: m.content }] })) }; }
  try {
    const r = await fetch(url, { method: "POST", headers: aiHeaders(prov, key, true), body: JSON.stringify(body), signal: ctl.signal });
    if (!r.ok) throw await aiHttp(r, prov);
    const rd = r.body.getReader(), dec = new TextDecoder(); let buf = "";
    for (;;) {
      const { value, done } = await rd.read(); if (done) break; arm(60000); buf += dec.decode(value, { stream: true }); let nl;
      while ((nl = buf.indexOf("\n")) >= 0) { const tok = aiTok(d.fam, buf.slice(0, nl).trim()); buf = buf.slice(nl + 1); if (tok) { out += tok; onTok(out); } }
    }
    const rest = aiTok(d.fam, buf.trim()); if (rest) { out += rest; onTok(out); } return out;
  } catch (e) {
    if (e instanceof AiHttp) { e.partial = out; throw e; }
    const err = new Error(); err.partial = out;
    if (timedOut) err.msg = out ? "Réponse interrompue : le serveur ne répond plus depuis 60 s." : "Délai dépassé : le serveur ne répond pas (30 s en ligne, 90 s en local)."; else if (ctl.signal.aborted) err.stopped = true; else err.net = true;
    throw err;
  } finally { clearTimeout(tm); aiAbort = () => {}; }
}
async function aiRust(msgs) { // secours (appli) : sans flux, mais sans CORS non plus
  let stopped = false; aiAbort = () => (stopped = true);
  const c = aiCur(), r = await invoke("ai_chat", { provider: rustProv(ai.prov), baseUrl: aiBase(), apiKey: c.key.trim(), model: c.model.trim(), system: aiSys(), messages: msgs.map((m) => ({ role: m.role, content: m.content })) });
  aiAbort = () => {}; if (stopped) { const e = new Error(); e.stopped = true; e.partial = ""; throw e; } return r;
}
function paintSend() { const b = $("aiSend"); b.textContent = aiBusy ? "Stop" : "Envoyer"; b.classList.toggle("stop", aiBusy); b.setAttribute("aria-label", aiBusy ? "Arrêter la génération" : "Envoyer"); }
function aiGrow() { const t = $("aiText"); t.style.height = "auto"; t.style.height = Math.min(t.scrollHeight, 120) + "px"; }
async function aiSend(prefill) {
  if (aiBusy) return; const t = (typeof prefill === "string" ? prefill : $("aiText").value).trim(); if (!t) return;
  if (!aiReady()) { toggleAiCfg(true); toast(aiDef().key && !aiCur().key.trim() ? "Collez d’abord votre clé API (réglages ⚙)." : "Choisissez d’abord un modèle (réglages ⚙).", 2500, "warn"); aiDetect(true); return; }
  if (typeof prefill !== "string") { $("aiText").value = ""; aiGrow(); }
  aiAdd("me", t); aiHist.push({ role: "user", content: t }); const msgs = aiHist.slice(-20), bot = aiAdd("bot", ""); bot.classList.add("typing");
  aiBusy = true; paintSend(); aiState("busy"); let out = "", raf = 0, done = "", err = null;
  const upd = (txt) => { out = txt; if (!raf) raf = requestAnimationFrame(() => { raf = 0; aiPaint(bot, out); $("aiLog").scrollTop = 1e9; }); };
  try {
    try { done = await aiStream(msgs, upd); }
    catch (e) { if (e.net && tauri && !e.partial) { upd(""); done = await aiRust(msgs); if (!aiSend.hinted) { aiSend.hinted = true; toast("Mode sans flux (CORS) : voir « Streaming » dans le README.", 3000); } } else throw e; }
  } catch (e) { err = e; done = e.partial || ""; }
  cancelAnimationFrame(raf); bot.classList.remove("typing"); const raw = done.replace(/<think>[\s\S]*?(<\/think>|$)/g, "").trim(), pw = window.aiPowers ? window.aiPowers.split(raw) : { text: raw, acts: [] }, clean = pw.text;
  if (err && err.stopped) { aiPaint(bot, clean ? clean + "\n\n(interrompu)" : "(interrompu)"); if (clean) aiHist.push({ role: "assistant", content: clean }); else aiHist.pop(); aiState("ok"); }
  else if (err) {
    const msg = err.msg || (err.net ? aiNetMsg() : err.message || String(err)); if (clean) { aiPaint(bot, clean); aiHist.push({ role: "assistant", content: clean }); } else { aiHist.pop(); bot.remove(); }
    const eb = aiAdd("bot", msg); eb.classList.add("err"); aiState("off", "● erreur"); window.faceMood && window.faceMood("alert", 1800);
  } else {
    if (!clean) { bot.classList.add("err"); aiPaint(bot, "Réponse vide : essayez un autre modèle."); aiHist.pop(); aiState("ok"); }
    else { aiPaint(bot, clean); aiCopyBtn(bot, clean); window.aiPowers && window.aiPowers.render(bot, pw.acts); aiHist.push({ role: "assistant", content: clean }); aiState("ok"); window.faceMood && window.faceMood("amused", 1600); if (ai.speak) say(clean); }
  }
  aiPersist(); aiBusy = false; paintSend(); $("aiLog").scrollTop = 1e9; if (!$("ai").hidden) $("aiText").focus();
}

/* — réglages : tout s'enregistre tout seul */
function paintModels() {
  const list = aiModelsCache[ai.prov] || [], cur = aiCur().model, sel = $("aiModelSel"), opts = (cur && !list.includes(cur) ? [cur] : []).concat(list);
  sel.replaceChildren(...opts.map((n) => Object.assign(document.createElement("option"), { value: n, textContent: n }))); sel.hidden = !opts.length; sel.value = cur || (opts[0] || "");
  $("aiModelTxt").hidden = !!opts.length; $("aiModelTxt").value = cur;
}
function paintAiCfg() {
  const c = aiCur(), d = aiDef(); $("aiProv").value = ai.prov; $("aiUrl").value = c.url; $("aiUrl").placeholder = d.url; $("aiKey").value = c.key;
  for (const id of ["aiKey", "aiKeyL"]) $(id).hidden = !d.key; $("aiKey").placeholder = ai.prov === "gemini" ? "Clé Google AI Studio (gratuite)" : "Collez votre clé API";
  paintModels(); $("aiSpeak").setAttribute("aria-pressed", String(ai.speak));
}
function toggleAiCfg(force) { const open = force ?? $("aiCfg").hidden; $("aiCfg").hidden = !open; if (open) { paintAiCfg(); } }
async function aiRefresh(quiet) {
  const m = $("aiMsg"); if (!quiet) m.textContent = "Recherche des modèles…";
  try {
    const list = await aiList(); aiModelsCache[ai.prov] = list; const c = aiCur(); if (list.length && !list.includes(c.model)) c.model = list[0]; aiSave(); paintModels();
    m.textContent = list.length ? list.length + " modèle(s) : choisissez-en un dans la liste." : ai.prov === "ollama" ? "Aucun modèle installé : dans un terminal, tapez « ollama pull llama3.2 » (voir README)." : "Aucun modèle trouvé.";
    aiState(aiReady() ? "ok" : "");
  } catch (e) { m.textContent = String(e.message || e); aiState(aiDef().local ? "off" : "", aiDef().local ? "● " + aiDef().name + " hors ligne" : ""); }
}
async function aiDetect(auto) { // cherche Ollama (11434) et LM Studio (1234) ; en mode auto, choisit tout seul si rien n'est configuré
  const m = $("aiMsg"), box = $("aiFound"); m.textContent = "Recherche d’Ollama et de LM Studio…"; box.replaceChildren();
  const found = (await Promise.all(["ollama", "lmstudio"].map(async (p) => { try { return { p, list: await aiList(p, true) }; } catch { return null; } }))).filter(Boolean);
  for (const f of found) aiModelsCache[f.p] = f.list;
  if (!found.length) { m.textContent = "Aucun serveur local trouvé. Lancez Ollama ou LM Studio (voir README), ou choisissez un service avec une clé API."; if (aiDef().local) aiState("off", "● " + aiDef().name + " hors ligne"); return; }
  for (const f of found) { const b = el("button", "", AI_DEF[f.p].name + " · " + f.list.length + " modèle" + (f.list.length > 1 ? "s" : "")); b.onclick = () => { ai.prov = f.p; const c = aiCur(); if (!f.list.includes(c.model)) c.model = f.list[0] || ""; aiSave(); paintAiCfg(); aiState(aiReady() ? "ok" : ""); m.textContent = "Prêt : " + AI_DEF[f.p].name + "."; }; box.append(b); }
  m.textContent = "Trouvé : " + found.map((f) => AI_DEF[f.p].name).join(" et ") + ".";
  if (auto && (!aiReady() || (aiDef().local && !found.some((f) => f.p === ai.prov)))) {
    const f = found.find((x) => x.list.length) || found[0]; if (f.list.length) { ai.prov = f.p; aiCur().model = aiCur().model && f.list.includes(aiCur().model) ? aiCur().model : f.list[0]; aiSave(); paintAiCfg(); toast(AI_DEF[f.p].name + " détecté : modèle " + aiCur().model + " prêt (Alt + Espace).", 3000); }
  }
  aiState(aiReady() ? "ok" : "");
}
async function aiPing() { // met le voyant à jour sans rien afficher
  if (aiBusy) return; if (!aiReady()) { aiState(""); return; }
  if (!aiDef().local) { aiState("ok"); return; }
  try { await aiList(ai.prov, true); aiState("ok"); } catch { aiState("off", "● " + aiDef().name + " hors ligne"); }
}
function openAI() {
  $("ai").hidden = false; $("aiText").focus();
  if (!aiHistLoaded) { aiHistLoaded = true; for (const m of aiHist) { const d = aiAdd(m.role === "user" ? "me" : "bot", m.content); if (m.role !== "user") aiCopyBtn(d, m.content); } }
  if (!aiReady()) { toggleAiCfg(true); aiDetect(true); } else aiPing();
}
const toggleAI = () => ($("ai").hidden ? openAI() : $("aiClose").click());
function aiBoot() { paintSend(); aiGrow(); if (aiReady()) aiPing(); else aiDetect(true).catch(() => {}); }
AI_QUICK.forEach(([n, pre, needs]) => {
  const b = el("button", "", n); b.type = "button"; b.onclick = async () => {
    let t = $("aiText").value.trim(); if (!t && needs) { try { t = ((await navigator.clipboard.readText()) || "").trim().slice(0, 8000); } catch {} }
    if (t && needs) { $("aiText").value = ""; aiGrow(); aiSend(pre + t); } else { $("aiText").value = pre + t; aiGrow(); $("aiText").focus(); }
  }; $("aiQuick").append(b);
});
$("aiBtn").onclick = toggleAI; $("islAi").onclick = (e) => { e.stopPropagation(); openAI(); };
$("aiClose").onclick = () => { $("ai").hidden = true; try { speechSynthesis.cancel(); } catch {} };
$("aiSet").onclick = () => toggleAiCfg();
$("aiSend").onclick = () => (aiBusy ? aiAbort() : aiSend());
$("aiText").oninput = aiGrow;
$("aiText").onkeydown = (e) => { if (e.key === "Enter" && !e.shiftKey && !e.isComposing) { e.preventDefault(); aiSend(); } };
$("aiClr").onclick = () => { if (aiBusy) aiAbort(); aiHist.length = 0; aiPersist(); $("aiLog").replaceChildren(); toast("Nouvelle conversation", 1500); };
$("aiSpeak").onclick = () => { ai.speak = !ai.speak; aiSave(); paintAiCfg(); if (!ai.speak) try { speechSynthesis.cancel(); } catch {} };
$("aiProv").onchange = () => { ai.prov = $("aiProv").value; aiSave(); paintAiCfg(); $("aiMsg").textContent = ""; if (!aiDef().key || aiCur().key.trim()) aiRefresh(); else aiState(""); };
$("aiKey").onchange = () => { aiCur().key = $("aiKey").value.trim(); aiSave(); if (aiCur().key) aiRefresh(); else aiState(""); };
$("aiUrl").onchange = () => { aiCur().url = $("aiUrl").value.trim(); aiSave(); aiRefresh(); };
$("aiModelSel").onchange = () => { aiCur().model = $("aiModelSel").value; aiSave(); aiState(aiReady() ? "ok" : ""); };
$("aiModelTxt").onchange = () => { aiCur().model = $("aiModelTxt").value.trim(); aiSave(); aiState(aiReady() ? "ok" : ""); };
$("aiRefresh").onclick = () => aiRefresh(); $("aiDetect").onclick = () => aiDetect(true);
document.addEventListener("keydown", (e) => {
  if ((e.altKey && e.code === "Space" && !e.ctrlKey && !e.metaKey) || (e.ctrlKey && e.altKey && e.code === "KeyA")) { e.preventDefault(); e.stopPropagation(); toggleAI(); }
  else if (e.key === "Escape" && !$("ai").hidden) $("aiClose").click();
}, true);

/* ---------- Démarrage ---------- */
(async () => {
  setTheme(store.get("theme", "nuit"));
  dims(); addEventListener("resize", dims);
  widgets.forEach(addBox); save(); renderPalette(); paintIsland();
  loadWallpapers(); paintStyle(); paintPrf(); paintAiCfg(); aiBoot(); applyDesk();
  apps = await invoke("list_apps"); renderDock(); loadIcons(); pollRunning(); setInterval(pollRunning, 6000);
})();
